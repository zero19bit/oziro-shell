import importlib.util
from pathlib import Path
import struct
import tempfile
import unittest


SPEC = importlib.util.spec_from_file_location(
    "screenshot_capture", Path(__file__).resolve().parents[1] / "screenshot-capture.py"
)
capture = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(capture)


class ScreenshotTest(unittest.TestCase):
    def setUp(self):
        directory = tempfile.TemporaryDirectory()
        self.addCleanup(directory.cleanup)
        self.root = Path(directory.name)
        self.preview = self.root / "oziro-capture-abcdef12"
        self.preview.mkdir(mode=0o700)
        self.source = self.preview / "capture.png"
        self.source.write_bytes(
            b"\x89PNG\r\n\x1a\n\x00\x00\x00\x0dIHDR" + struct.pack(">2I", 1280, 800)
            + b"\x00\x00\x00\x00IEND\xaeB\x60\x82"
        )

    def test_preview_is_private_and_contained(self):
        self.assertEqual(capture.preview_path(self.root, self.preview), self.source)
        other = self.root / "oziro-capture-different"
        other.symlink_to(self.preview)
        with self.assertRaises(ValueError):
            capture.preview_path(self.root, other)

    def test_save_is_atomic_and_refuses_overwrite(self):
        existing = self.root / "My screenshot.png"
        self.assertEqual(capture.save(self.source, existing.as_uri()), {"saved": True})
        self.assertEqual(existing.read_bytes(), self.source.read_bytes())
        self.assertEqual(existing.stat().st_mode & 0o777, 0o600)
        existing.write_bytes(b"existing file")
        with self.assertRaises(FileExistsError):
            capture.save(self.source, existing.as_uri())
        self.assertEqual(existing.read_bytes(), b"existing file")
        self.assertEqual(list(self.root.glob(".oziro-capture-*")), [])

    def test_capture_commands_accept_only_typed_targets(self):
        self.assertEqual(capture.capture_arguments("screen", "HDMI-A-1", self.source)[:3],
                         ["grim", "-o", "HDMI-A-1"])
        for mode, value in (("screen", "output with spaces"), ("window", "--help"), ("window", "-1")):
            with self.subTest(mode=mode, value=value), self.assertRaises(ValueError):
                capture.capture_arguments(mode, value, self.source)
