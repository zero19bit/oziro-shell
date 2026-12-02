import importlib.util
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch


SPEC = importlib.util.spec_from_file_location(
    "input_profile", Path(__file__).resolve().parents[1] / "input-profile.py"
)
settings = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(settings)


class InputProfileTest(unittest.TestCase):
    def test_typed_input_profile_generates_only_allowlisted_kdl(self):
        profile = {**settings.DEFAULTS, "tap": False, "natural": False, "dwt": False,
                   "layout": "us,ir", "mouseSpeed": -0.5}
        output = settings.render(profile)
        self.assertIn('layout "us,ir"', output)
        self.assertIn('options "grp:alt_shift_toggle"', output)
        self.assertIn("accel-speed -0.50", output)
        self.assertNotIn("\n        tap\n", output)
        self.assertNotIn("\n        dwt\n", output)
        self.assertNotIn("\n        natural-scroll\n", output)
        with self.assertRaises(ValueError):
            settings.render({**profile, "layout": 'us"\n}'})

    def test_hand_edited_config_is_never_replaced(self):
        with tempfile.TemporaryDirectory() as directory:
            path = Path(directory) / "input.kdl"
            manual = settings.render(settings.DEFAULTS) + "// manual changes\n"
            path.write_text(manual, encoding="utf-8")
            self.assertEqual(settings.read(path), (settings.DEFAULTS, False))
            with patch.object(settings.subprocess, "run") as niri:
                niri.return_value.returncode = 0
                with self.assertRaisesRegex(PermissionError, "edited outside"):
                    settings.publish(path, {**settings.DEFAULTS, "tap": False})
            self.assertEqual(path.read_text(encoding="utf-8"), manual)
