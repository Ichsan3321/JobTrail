"""Test real PDF parsing and worker orchestration without contacting Supabase."""
import hashlib
import io
from pathlib import Path
import re
import subprocess
import sys
import unittest
from unittest.mock import Mock, patch

from pypdf import PdfWriter

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "supabase/workers/private_pdf"))

from worker import (InvalidPdf, MAX_BYTES, PDF_TYPE, PdfWorker, TransportStatus,
                    WorkerFailure, validate_pdf)


def generated_pdf(*, pages=1, encrypted=False):
    output = io.BytesIO()
    writer = PdfWriter()
    for _ in range(pages):
        writer.add_blank_page(width=80, height=100)
    if encrypted:
        writer.encrypt("synthetic-password")
    writer.write(output)
    return output.getvalue()


def padded_pdf(size):
    data = generated_pdf()
    marker = re.search(rb"startxref\n(\d+)\n%%EOF", data)
    xref = int(marker[1])
    # Only whitespace is inserted, after all numbered objects and before xref.
    # Correct the startxref offset to keep the padded file structurally valid.
    digits = len(str(size))
    padding = size - len(data) - (digits - len(marker[1]))
    offset = str(xref + padding).zfill(digits).encode()
    return data[:xref] + b"\n" * padding + data[xref:marker.start(1)] + offset + data[marker.end(1):]


class ValidatorTests(unittest.TestCase):
    def test_genuine_batch05_pdfs(self):
        fixtures = ROOT / "tool/fixtures/pdf"
        self.assertEqual(validate_pdf((fixtures / "cv-nara.pdf").read_bytes(), PDF_TYPE), 1)
        self.assertEqual(validate_pdf((fixtures / "portofolio-riset.pdf").read_bytes(), PDF_TYPE), 2)

    def test_bad_type_signature_and_truncated_file(self):
        for data, mime in (
            (generated_pdf(), "image/png"),
            (b"fake document", PDF_TYPE),
            (b"%PDF-1.7\nnot a PDF\n%%EOF", PDF_TYPE),
            (generated_pdf()[:-20], PDF_TYPE),
        ):
            with self.subTest(mime=mime, length=len(data)), self.assertRaises(InvalidPdf):
                validate_pdf(data, mime)

    def test_rejects_pageless_encrypted_and_page_limit(self):
        for options in ({"pages": 0}, {"encrypted": True}, {"pages": 501}):
            with self.subTest(options=options), self.assertRaises(InvalidPdf):
                validate_pdf(generated_pdf(**options), PDF_TYPE)

    def test_exact_cap_is_accepted_and_one_more_byte_rejected(self):
        data = padded_pdf(MAX_BYTES)
        self.assertEqual(len(data), MAX_BYTES)
        self.assertEqual(validate_pdf(data, PDF_TYPE), 1)
        with self.assertRaises(InvalidPdf):
            validate_pdf(data + b" ", PDF_TYPE)

    def test_parser_failure_is_not_a_content_verdict(self):
        with patch("worker.subprocess.run", side_effect=subprocess.TimeoutExpired("parser", 5)):
            with self.assertRaises(WorkerFailure):
                validate_pdf(generated_pdf(), PDF_TYPE)


class WorkerTests(unittest.TestCase):
    owner = "81000000-0000-4000-8000-000000000001"
    operation = "84000000-0000-4000-8000-000000000001"
    generation = "85000000-0000-4000-8000-000000000001"

    def setUp(self):
        self.data = generated_pdf()
        self.transport = Mock()
        self.worker = PdfWorker(self.transport)
        self.candidate = {"key": f"{self.generation}.pdf", "bytes": len(self.data),
                          "sha256": hashlib.sha256(self.data).hexdigest(),
                          "object_id": self.generation, "object_version": "stored-version"}
        self.transport.rpc.return_value = self.candidate
        self.transport.upload_owner.return_value = self.owner
        self.transport.download.return_value = self.data, PDF_TYPE

    def test_non_upsert_transfer_bound_to_operation_bytes(self):
        with self.assertRaises(InvalidPdf):
            self.worker.transfer("simulated-user-jwt", self.operation, self.data, "application/octet-stream")
        self.worker.transfer("simulated-user-jwt", self.operation, self.data, PDF_TYPE)
        self.transport.upload.assert_not_called()
        self.candidate["object_id"] = None
        self.worker.transfer("simulated-user-jwt", self.operation, self.data, PDF_TYPE)
        self.transport.upload.assert_called_once_with(self.candidate["key"], self.data)

    def test_unavailable_reservation_and_forged_path_fail_closed(self):
        self.transport.upload_owner.return_value = None
        with self.assertRaises(WorkerFailure):
            self.worker.transfer("simulated-other-jwt", self.operation, self.data, PDF_TYPE)
        self.transport.rpc.assert_not_called()
        self.transport.upload.assert_not_called()
        self.transport.rpc.return_value = None
        with self.assertRaises(WorkerFailure):
            self.worker.validate(self.owner, self.operation)
        self.transport.rpc.return_value = {**self.candidate, "key": "../another.pdf"}
        with self.assertRaises((ValueError, WorkerFailure)):
            self.worker.validate(self.owner, self.operation)
        self.transport.download.assert_not_called()

    def test_validation_attests_exact_object_and_rejects_substitution(self):
        self.assertTrue(self.worker.validate(self.owner, self.operation))
        self.transport.rpc.assert_called_with(
            "attest", p_owner=self.owner, p_operation=self.operation, p_object=self.generation,
            p_object_version="stored-version", p_bytes=len(self.data),
            p_sha256=self.candidate["sha256"], p_pages=1, p_rejected=False)
        self.transport.download.return_value = self.data[:-1] + b"X", PDF_TYPE
        self.assertFalse(self.worker.validate(self.owner, self.operation))
        self.assertTrue(self.transport.rpc.call_args.kwargs["p_rejected"])

    def test_infrastructure_failure_never_attests(self):
        with patch.object(self.worker, "validator", side_effect=WorkerFailure("unavailable")):
            with self.assertRaises(WorkerFailure):
                self.worker.validate(self.owner, self.operation)
        self.assertEqual([call.args[0] for call in self.transport.rpc.call_args_list], ["candidate"])

    def test_mediated_read_checks_authorization_and_exact_bytes(self):
        self.transport.current_for_user.return_value = None
        self.assertIsNone(self.worker.read_current("simulated-user-jwt", self.operation))
        self.transport.download.assert_not_called()
        self.transport.current_for_user.side_effect = [self.candidate, None]
        with self.assertRaises(WorkerFailure):
            self.worker.read_current("simulated-user-jwt", self.operation)
        self.transport.current_for_user.side_effect = None
        self.transport.current_for_user.return_value = self.candidate
        self.assertEqual(self.worker.read_current("simulated-user-jwt", self.operation), self.data)

    def test_uncertain_cleanup_is_retried_without_early_acknowledgement(self):
        claimed = {"object_key": self.candidate["key"], "generation": self.generation}
        self.transport.rpc.side_effect = [[claimed], [claimed], True]
        self.transport.delete.side_effect = [WorkerFailure("unconfirmed"), None]
        self.assertEqual(self.worker.cleanup(), 0)
        self.assertEqual(self.worker.cleanup(), 1)
        self.assertEqual([call.args[0] for call in self.transport.rpc.call_args_list],
                         ["claim_cleanup", "claim_cleanup", "finish_cleanup"])


    def test_absent_object_requires_catalog_confirmation(self):
        claimed = {"object_key": self.candidate["key"], "generation": self.generation}
        self.transport.rpc.side_effect = [[claimed], False, [claimed], True]
        self.transport.delete.side_effect = TransportStatus(404)
        self.assertEqual(self.worker.cleanup(), 0)
        self.assertEqual(self.worker.cleanup(), 1)


if __name__ == "__main__":
    unittest.main(verbosity=2)
