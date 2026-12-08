"""One-shot parser subprocess. Its only input is bounded PDF bytes on stdin."""
import io
import logging
import math
import sys

MAX_BYTES = 10_000_000
MAX_PAGES = 500
INVALID_PDF = 2


def parse(data):
    from pypdf import PdfReader

    logging.disable(logging.CRITICAL)
    reader = PdfReader(io.BytesIO(data), strict=True)
    if reader.is_encrypted:
        return None

    count = len(reader.pages)
    if not 1 <= count <= MAX_PAGES:
        return None
    for page in reader.pages:
        if page.get("/Type") != "/Page":
            return None
        if any(not math.isfinite(value) or value <= 0
               for value in (float(page.mediabox.width), float(page.mediabox.height))):
            return None
        # Resolve and decode page content streams without executing PDF actions.
        contents = page.get_contents()
        if contents is not None:
            contents.get_data()
    return count


def main():
    if sys.platform == "linux":
        import resource

        memory = 256 * 1024 * 1024
        resource.setrlimit(resource.RLIMIT_AS, (memory, memory))
        resource.setrlimit(resource.RLIMIT_CPU, (3, 3))
        resource.setrlimit(resource.RLIMIT_CORE, (0, 0))

    from pypdf.errors import PyPdfError

    data = sys.stdin.buffer.read(MAX_BYTES + 1)
    if not data.startswith(b"%PDF-") or len(data) > MAX_BYTES:
        return INVALID_PDF
    try:
        pages = parse(data)
    except (PyPdfError, ValueError, TypeError, KeyError, IndexError, OverflowError, RecursionError):
        return INVALID_PDF
    if pages is None:
        return INVALID_PDF
    print(pages)
    return 0


if __name__ == "__main__":
    sys.exit(main())
