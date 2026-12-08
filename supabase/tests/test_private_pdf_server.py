"""Exercise the loopback HTTP worker boundary with a fake Storage worker."""
import http.client
from pathlib import Path
import sys
from functools import partial
from threading import Thread
import unittest
from unittest.mock import Mock

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "workers/private_pdf"))
from server import BoundedServer, MAX_BYTES, PdfHandler, verified_sandbox_origin
from worker import TransportStatus, UserAccessDenied

UUID = "83000000-0000-4000-8000-000000000001"
ORIGIN = "https://v2-qa.example"
POST = f"/v1/documents/pdf/candidate?operation={UUID}"
GET = f"/v1/documents/{UUID}/pdf"


class IngressTests(unittest.TestCase):
    def setUp(self):
        self.worker = Mock()
        handler = partial(PdfHandler, worker=self.worker, allowed_origin=ORIGIN)
        server = BoundedServer(("127.0.0.1", 0), handler)
        thread = Thread(target=server.serve_forever, kwargs={"poll_interval": 0.02}, daemon=True)
        thread.start()
        self.addCleanup(server.server_close)
        self.addCleanup(server.shutdown)
        self.port = server.server_port

    def request(self, method, path, body=None, **headers):
        connection = http.client.HTTPConnection("127.0.0.1", self.port, timeout=3)
        try:
            connection.request(method, path, body, headers)
            result = connection.getresponse()
            return result.status, result.headers, result.read()
        finally:
            connection.close()

    def test_only_authenticated_owner_route_returns_noncacheable_pdf(self):
        self.assertEqual(self.request("GET", GET)[0], 401)
        self.worker.read_current.assert_not_called()
        self.worker.read_current.return_value = b"%PDF-synthetic"
        status, headers, data = self.request("GET", GET, Authorization="Bearer user.jwt")
        self.assertEqual((status, data), (200, b"%PDF-synthetic"))
        self.assertEqual(headers["Content-Type"], "application/pdf")
        self.assertIn("no-store", headers["Cache-Control"])
        self.assertEqual(headers["X-Content-Type-Options"], "nosniff")
        self.worker.read_current.assert_called_once_with("user.jwt", UUID)

    def test_upload_rejects_wrong_length_type_origin_and_paths(self):
        auth = {"Authorization": "Bearer user.jwt"}
        self.assertEqual(self.request("POST", POST, b"x", **auth)[0], 415)
        self.assertEqual(self.request("POST", POST, b"x", **auth, **{
            "Content-Length": str(MAX_BYTES + 1), "Content-Type": "application/pdf"})[0], 413)
        self.assertEqual(self.request("POST", POST, b"x", Origin="https://other.example", **auth)[0], 403)
        self.assertEqual(self.request("POST", POST + "&owner=other", b"x", **auth)[0], 400)
        self.worker.stage_candidate.assert_not_called()

    def test_upload_returns_validation_without_finalizing(self):
        headers = {"Authorization": "Bearer user.jwt", "Content-Type": "application/pdf", "Origin": ORIGIN}
        self.worker.stage_candidate.return_value = False
        self.assertEqual(self.request("POST", POST, b"%PDF-data", **headers)[0], 422)
        self.worker.stage_candidate.return_value = True
        status, response, data = self.request("POST", POST, b"%PDF-data", **headers)
        self.assertEqual((status, data), (204, b""))
        self.assertEqual(response["Access-Control-Allow-Origin"], ORIGIN)
        self.worker.stage_candidate.assert_called_with("user.jwt", UUID, b"%PDF-data", "application/pdf")

    def test_distinguishes_user_denial_and_ambiguous_service_failure(self):
        self.worker.read_current.side_effect = UserAccessDenied(401)
        self.assertEqual(self.request("GET", GET, Authorization="Bearer user.jwt")[0], 401)
        self.worker.read_current.side_effect = TransportStatus(403)
        self.assertEqual(self.request("GET", GET, Authorization="Bearer user.jwt")[0], 503)

    def test_protected_reference_and_origin_fail_closed(self):
        production = "ehzdmsdhdlqmicmwbnwh"
        ref = "a" * 20
        with self.assertRaises(ValueError):
            verified_sandbox_origin(production, f"https://{production}.supabase.co")
        with self.assertRaises(ValueError):
            verified_sandbox_origin(ref, "https://bad.example")
        self.assertEqual(verified_sandbox_origin(ref, f"https://{ref}.supabase.co"),
                         f"https://{ref}.supabase.co")


if __name__ == "__main__":
    unittest.main(verbosity=2)
