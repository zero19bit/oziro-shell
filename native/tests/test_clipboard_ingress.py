import importlib.util
import io
from pathlib import Path
import unittest


SPEC = importlib.util.spec_from_file_location(
    "clipboard_ingress", Path(__file__).resolve().parents[1] / "clipboard-ingress.py"
)
clipboard = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(clipboard)


class ClipboardIngressTest(unittest.TestCase):
    def test_sensitive_empty_or_unknown_events_are_never_read(self):
        for state in ("sensitive", "nil", "clear", None, "unknown"):
            with self.subTest(state=state):
                self.assertIsNone(clipboard.sanitize(state, None))

    def test_bounded_text_preserves_unicode_without_accepting_binary(self):
        self.assertEqual(clipboard.sanitize("data", io.BytesIO("اوزیرو\n".encode())), "اوزیرو\n")
        for contents in (b"\x00test", b"\xff", b" " * 4097, b"\n"):
            with self.subTest(contents=contents[:16]):
                self.assertIsNone(clipboard.sanitize("data", io.BytesIO(contents)))

    def test_known_key_formats_are_excluded(self):
        for contents in (b"-----BEGIN OPENSSH PRIVATE KEY-----\n", b"example: Bearer abcdef12345678901234"):
            with self.subTest(contents=contents[:16]):
                self.assertIsNone(clipboard.sanitize("data", io.BytesIO(contents)))
