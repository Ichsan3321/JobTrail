"""Loopback HTTPS-proxy upstream for the bounded private PDF worker."""
import argparse
from functools import partial
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
import logging
import os
from pathlib import Path
import re
import sys
from threading import BoundedSemaphore
from time import monotonic
from urllib.parse import parse_qs, urlsplit

from worker import (InvalidPdf, MAX_BYTES, PDF_TYPE, PdfWorker, SupabaseTransport,
                    UserAccessDenied, WorkerFailure, validate_pdf)

PRODUCTION_REF = "ehzdmsdhdlqmicmwbnwh"
UUID = r"[0-9a-f]{8}(?:-[0-9a-f]{4}){3}-[0-9a-f]{12}"
READ_PATH = re.compile(rf"/v1/documents/({UUID})/pdf")
STAGE_PATH = "/v1/documents/pdf/candidate"
LOG = logging.getLogger("jobtrail.private_pdf")


class HttpProblem(Exception):
    def __init__(self, status):
        self.status = status


class BoundedServer(ThreadingHTTPServer):
    daemon_threads = True
    request_queue_size = 8

    def __init__(self, address, handler, maximum=2):
        self.slots = BoundedSemaphore(maximum)
        super().__init__(address, handler)

    def process_request(self, request, address):
        if not self.slots.acquire(blocking=False):
            # Never start an extra worker, including for sending a rejection.
            self.shutdown_request(request)
            return
        try:
            super().process_request(request, address)
        except BaseException:
            self.slots.release()
            raise

    def process_request_thread(self, request, address):
        try:
            super().process_request_thread(request, address)
        finally:
            self.slots.release()

    def handle_error(self, request, address):
        LOG.warning("private PDF connection failed")


class PdfHandler(BaseHTTPRequestHandler):
    protocol_version = "HTTP/1.0"
    server_version = "JobTrailPdf"
    sys_version = ""

    def __init__(self, *args, worker, allowed_origin=None, **kwargs):
        self.worker = worker
        self.allowed_origin = allowed_origin
        super().__init__(*args, **kwargs)

    def setup(self):
        self.request.settimeout(8)
        super().setup()

    def log_message(self, *_args):
        pass

    def send_error(self, code, *_args, **_kwargs):
        self.respond(code)

    def respond(self, status, data=b"", content_type=None):
        self.send_response(status)
        self.send_header("Cache-Control", "private, no-store, max-age=0")
        self.send_header("X-Content-Type-Options", "nosniff")
        self.send_header("Vary", "Origin")
        headers = getattr(self, "headers", {})
        if self.allowed_origin and headers.get("Origin") == self.allowed_origin:
            self.send_header("Access-Control-Allow-Origin", self.allowed_origin)
            self.send_header("Access-Control-Allow-Methods", "GET, POST, OPTIONS")
            self.send_header("Access-Control-Allow-Headers", "Authorization, Content-Type")
        if content_type:
            self.send_header("Content-Type", content_type)
            self.send_header("Content-Disposition", 'attachment; filename="document.pdf"')
        self.send_header("Content-Length", str(len(data)))
        self.end_headers()
        if data:
            self.wfile.write(data)

    def token(self):
        authorization = self.headers.get_all("Authorization", [])
        if len(authorization) != 1 or not re.fullmatch(r"Bearer [A-Za-z0-9_.-]{1,8192}", authorization[0]):
            raise HttpProblem(401)
        return authorization[0][7:]

    def content(self):
        if self.headers.get("Transfer-Encoding") is not None:
            raise HttpProblem(400)
        lengths = self.headers.get_all("Content-Length", [])
        if len(lengths) != 1 or not re.fullmatch(r"[0-9]{1,10}", lengths[0]):
            raise HttpProblem(411)
        length = int(lengths[0])
        if not 1 <= length <= MAX_BYTES:
            raise HttpProblem(413)
        if self.headers.get_all("Content-Type", []) != [PDF_TYPE]:
            raise HttpProblem(415)
        end = monotonic() + 20
        data = bytearray()
        while len(data) < length:
            remaining = end - monotonic()
            if remaining <= 0:
                raise HttpProblem(408)
            self.request.settimeout(min(remaining, 8))
            try:
                part = self.rfile.read1(min(65_536, length - len(data)))
            except TimeoutError:
                raise HttpProblem(408) from None
            if not part:
                raise HttpProblem(400)
            data.extend(part)
        self.request.settimeout(8)
        return bytes(data)

    def dispatch(self, method):
        if self.headers.get("Origin") and self.headers.get("Origin") != self.allowed_origin:
            raise HttpProblem(403)
        url = urlsplit(self.path)
        if url.netloc or url.fragment:
            raise HttpProblem(400)
        if method == "OPTIONS" and (url.path == STAGE_PATH or READ_PATH.fullmatch(url.path)):
            return 204, b"", None
        if method == "POST" and url.path == STAGE_PATH:
            try:
                query = parse_qs(url.query, max_num_fields=1, strict_parsing=True)
            except ValueError:
                raise HttpProblem(400) from None
            operation = query.get("operation", [""])[0]
            if not re.fullmatch(UUID, operation):
                raise HttpProblem(400)
            accepted = self.worker.stage_candidate(self.token(), operation, self.content(), PDF_TYPE)
            return (204 if accepted else 422), b"", None
        match = READ_PATH.fullmatch(url.path)
        if method == "GET" and match and not url.query:
            data = self.worker.read_current(self.token(), match[1])
            return (404, b"", None) if data is None else (200, data, PDF_TYPE)
        return 404, b"", None

    def handle_method(self, method):
        try:
            response = self.dispatch(method)
        except HttpProblem as error:
            response = (error.status, b"", None)
        except InvalidPdf:
            response = (422, b"", None)
        except UserAccessDenied as error:
            response = (error.status, b"", None)
        except (WorkerFailure, ValueError, OSError):
            response = (503, b"", None)
        self.respond(*response)

    def do_GET(self):
        self.handle_method("GET")

    def do_POST(self):
        self.handle_method("POST")

    def do_OPTIONS(self):
        self.handle_method("OPTIONS")


def confined_parser_command():
    return [
        "/usr/bin/bwrap", "--unshare-all", "--die-with-parent", "--new-session", "--cap-drop", "ALL",
        "--ro-bind", "/usr", "/usr", "--symlink", "usr/lib", "/lib",
        "--symlink", "usr/lib64", "/lib64", "--dev", "/dev", "--tmpfs", "/tmp",
        "--ro-bind", "/opt/jobtrail-parser", "/opt/jobtrail-parser",
        "--ro-bind", str(Path(__file__).with_name("parse_pdf.py")), "/parse_pdf.py",
        "--chdir", "/", "/opt/jobtrail-parser/bin/python", "-I", "-B", "/parse_pdf.py",
    ]


def verified_sandbox_origin(ref, origin):
    if (not re.fullmatch(r"[a-z0-9]{20}", ref) or ref == PRODUCTION_REF
            or origin != f"https://{ref}.supabase.co"):
        raise ValueError("Worker requires the explicitly configured nonproduction Supabase project")
    return origin


def build_worker(env):
    if sys.platform != "linux":
        raise RuntimeError("Deploy this worker on Linux")
    origin = verified_sandbox_origin(env["JOBTRAIL_WORKER_APPROVED_PROJECT_REF"],
                                     env["JOBTRAIL_WORKER_SUPABASE_ORIGIN"])
    transport = SupabaseTransport(origin, env["JOBTRAIL_WORKER_SERVICE_ROLE_JWT"],
                                  env["JOBTRAIL_WORKER_PUBLIC_API_KEY"])
    return PdfWorker(transport, validator=partial(validate_pdf, sandbox_command=confined_parser_command()))


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("mode", choices=("serve", "cleanup", "check-parser"))
    parser.add_argument("--port", type=int, default=8097)
    parser.add_argument("--fixture", type=Path)
    args = parser.parse_args()
    if args.mode == "check-parser":
        if args.fixture is None:
            parser.error("--fixture is required for check-parser")
        with args.fixture.open("rb") as fixture:
            pages = validate_pdf(fixture.read(MAX_BYTES + 1), PDF_TYPE,
                                 sandbox_command=confined_parser_command())
        print(f"Confined parser validated {pages} page(s)")
        return
    worker = build_worker(os.environ)
    if args.mode == "cleanup":
        print(f"Completed cleanup leases: {worker.cleanup()}")
        return
    allowed_origin = os.environ.get("JOBTRAIL_WORKER_WEB_ORIGIN")
    if allowed_origin and not re.fullmatch(r"https://[a-zA-Z0-9.-]+(?::[0-9]+)?", allowed_origin):
        raise ValueError("Expected a single HTTPS Web origin")
    handler = partial(PdfHandler, worker=worker, allowed_origin=allowed_origin)
    with BoundedServer(("127.0.0.1", args.port), handler) as server:
        server.serve_forever()


if __name__ == "__main__":
    main()
