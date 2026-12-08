"""Trusted private PDF worker and Supabase transport."""
import hashlib
import json
import os
from pathlib import Path
import subprocess
import sys
from urllib.error import HTTPError
from urllib.parse import urlsplit
from urllib.request import HTTPRedirectHandler, ProxyHandler, Request, build_opener
from uuid import UUID

from parse_pdf import INVALID_PDF, MAX_BYTES, MAX_PAGES

BUCKET = "jobtrail-private-pdf"
PDF_TYPE = "application/pdf"


class InvalidPdf(ValueError):
    """Confirmed invalid content or metadata."""


class WorkerFailure(RuntimeError):
    """Infrastructure, parser process, or uncertain transport failure."""


class TransportStatus(WorkerFailure):
    def __init__(self, status):
        super().__init__(f"Supabase request failed (HTTP {status})")
        self.status = status


class UserAccessDenied(WorkerFailure):
    """User JWT rejected or the requested reservation is unavailable."""
    def __init__(self, status):
        super().__init__("User access to PDF operation denied")
        self.status = status


def object_key(value):
    generation = UUID(value.removesuffix(".pdf"))
    if value != f"{generation}.pdf":
        raise WorkerFailure("Invalid generated object key")
    return value


def validate_pdf(data, content_type, *, sandbox_command=None):
    if content_type != PDF_TYPE or not 1 <= len(data) <= MAX_BYTES or not data.startswith(b"%PDF-"):
        raise InvalidPdf("Expected a bounded application/pdf payload")

    # An isolated interpreter does not inherit service credentials, proxy
    # configuration or Python overrides. Linux also enforces CPU and memory caps.
    child_env = {key: os.environ[key] for key in ("SYSTEMROOT", "WINDIR") if key in os.environ}
    command = sandbox_command or [sys.executable, "-I", "-B",
                                  str(Path(__file__).with_name("parse_pdf.py"))]
    try:
        result = subprocess.run(
            command,
            input=data, stdout=subprocess.PIPE, stderr=subprocess.DEVNULL,
            timeout=5, env=child_env, check=False,
        )
    except (OSError, subprocess.TimeoutExpired) as error:
        raise WorkerFailure("PDF parser unavailable or timed out") from error

    if result.returncode == INVALID_PDF:
        raise InvalidPdf("PDF is malformed, encrypted, or exceeds the page limit")
    if result.returncode == 0 and result.stdout.strip().isdigit():
        pages = int(result.stdout)
        if 1 <= pages <= MAX_PAGES:
            return pages
    raise WorkerFailure("PDF parser did not return a trusted result")


class RejectRedirects(HTTPRedirectHandler):
    def redirect_request(self, req, fp, code, msg, headers, newurl):
        return None


class SupabaseTransport:
    """Service-role JWT transport. Never expose this object to Flutter."""

    def __init__(self, origin, service_role_jwt, public_api_key):
        url = urlsplit(origin)
        if url.path not in ("", "/") or url.query or url.fragment or url.username or url.password:
            raise ValueError("Expected a configured Supabase origin")
        if not url.hostname or (url.scheme != "https" and
                (url.scheme != "http" or url.hostname not in ("127.0.0.1", "::1"))):
            raise ValueError("Use HTTPS or an explicit loopback Supabase origin")
        if sys.platform != "linux":
            raise RuntimeError("The storage worker requires Linux parser resource limits")
        self.origin = origin.rstrip("/")
        self.headers = {"Authorization": f"Bearer {service_role_jwt}", "apikey": service_role_jwt}
        self.public_api_key = public_api_key
        self.http = build_opener(ProxyHandler({}), RejectRedirects())

    def _request(self, path, *, method="GET", body=None, headers=None, pdf=False):
        request = Request(self.origin + path, data=body, method=method,
                          headers={**self.headers, **(headers or {})})
        try:
            with self.http.open(request, timeout=10) as response:
                limit = MAX_BYTES if pdf else 65_536
                data = response.read(limit + 1)
                if len(data) > limit:
                    if pdf:
                        raise InvalidPdf("Stored PDF exceeds byte limit")
                    raise WorkerFailure("Unexpected Supabase response length")
                return data, response.headers.get("Content-Type")
        except HTTPError as error:
            raise TransportStatus(error.code) from None
        except OSError:
            raise WorkerFailure("Supabase transport outcome is unknown") from None

    def rpc(self, name, **params):
        data, _ = self._request("/rest/v1/rpc/jobtrail_pdf_" + name, method="POST",
                                body=json.dumps(params).encode(),
                                headers={"Content-Type": "application/json"})
        return json.loads(data) if data else None

    def _user_rpc(self, name, user_jwt, **params):
        if not user_jwt:
            raise WorkerFailure("A user session is required")
        try:
            data, _ = self._request("/rest/v1/rpc/jobtrail_pdf_" + name, method="POST",
                                    body=json.dumps(params).encode(),
                                    headers={"Content-Type": "application/json",
                                             "Authorization": f"Bearer {user_jwt}",
                                             "apikey": self.public_api_key})
        except TransportStatus as error:
            if error.status in (401, 403):
                raise UserAccessDenied(error.status) from None
            raise
        return json.loads(data) if data else None

    def upload_owner(self, user_jwt, operation):
        return self._user_rpc("upload_owner", user_jwt, p_operation=str(UUID(operation)))

    def current_for_user(self, user_jwt, document):
        return self._user_rpc("current", user_jwt, p_document=str(UUID(document)))

    def upload(self, key, data):
        self._request(f"/storage/v1/object/{BUCKET}/{object_key(key)}", method="POST", body=data,
                      headers={"Content-Type": PDF_TYPE, "x-upsert": "false"})

    def download(self, key):
        return self._request(f"/storage/v1/object/authenticated/{BUCKET}/{object_key(key)}", pdf=True)

    def delete(self, key):
        self._request(f"/storage/v1/object/{BUCKET}", method="DELETE",
                      body=json.dumps({"prefixes": [object_key(key)]}).encode(),
                      headers={"Content-Type": "application/json"})


class PdfWorker:
    def __init__(self, transport, validator=validate_pdf):
        self.transport = transport
        self.validator = validator

    def _candidate(self, verified_owner, operation):
        # The trusted caller supplies verified_owner from a JWT subject or
        # a protected job. This module is never an unauthenticated HTTP handler.
        candidate = self.transport.rpc("candidate", p_owner=str(UUID(verified_owner)),
                                       p_operation=str(UUID(operation)))
        if candidate is None:
            raise WorkerFailure("PDF reservation unavailable")
        object_key(candidate["key"])
        return candidate

    def transfer(self, user_jwt, operation, body, content_type):
        owner = self.transport.upload_owner(user_jwt, operation)
        if owner is None:
            raise UserAccessDenied(404)
        candidate = self._candidate(owner, operation)
        if (content_type != PDF_TYPE or not 1 <= len(body) <= MAX_BYTES
                or len(body) != candidate["bytes"]
                or hashlib.sha256(body).hexdigest() != candidate["sha256"]):
            raise InvalidPdf("Transfer does not match the reserved PDF")
        if candidate["object_id"] is None:
            self.transport.upload(candidate["key"], body)
        # An ambiguous upload is checked by rereading the same intent. Do not
        # upsert, change keys, or conclude an upload failed from transport error.
        return owner

    def stage_candidate(self, user_jwt, operation, body, content_type):
        owner = self.transfer(user_jwt, operation, body, content_type)
        return self.validate(owner, operation)

    def validate(self, verified_owner, operation):
        candidate = self._candidate(verified_owner, operation)
        if not candidate["object_id"] or not candidate["object_version"]:
            raise WorkerFailure("Storage object has no completed upload identity")
        identity = dict(p_owner=verified_owner, p_operation=operation,
                        p_object=candidate["object_id"], p_object_version=candidate["object_version"])
        try:
            data, content_type = self.transport.download(candidate["key"])
            digest = hashlib.sha256(data).hexdigest()
            if len(data) != candidate["bytes"] or digest != candidate["sha256"]:
                raise InvalidPdf("Stored bytes do not match reservation")
            pages = self.validator(data, content_type)
        except InvalidPdf:
            self.transport.rpc("attest", **identity, p_bytes=None, p_sha256=None,
                               p_pages=None, p_rejected=True)
            return False
        self.transport.rpc("attest", **identity, p_bytes=len(data), p_sha256=digest,
                           p_pages=pages, p_rejected=False)
        return True

    def read_current(self, user_jwt, document):
        pointer = self.transport.current_for_user(user_jwt, document)
        if pointer is None:
            return None
        data, content_type = self.transport.download(pointer["key"])
        if (content_type != PDF_TYPE or len(data) != pointer["bytes"]
                or hashlib.sha256(data).hexdigest() != pointer["sha256"]):
            raise WorkerFailure("Committed PDF differs from its validated generation")
        latest = self.transport.current_for_user(user_jwt, document)
        if latest != pointer:
            raise WorkerFailure("Committed PDF changed or is no longer authorized")
        return data

    def cleanup(self):
        completed = 0
        for candidate in self.transport.rpc("claim_cleanup"):
            try:
                self.transport.delete(candidate["object_key"])
            except TransportStatus as error:
                if error.status != 404:
                    continue
            except WorkerFailure:
                # The lease expires for safe retry. Do not acknowledge an
                # uncertain or partial Storage delete.
                continue
            if self.transport.rpc("finish_cleanup", p_generation=candidate["generation"]):
                completed += 1
        return completed
