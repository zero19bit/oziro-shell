import copy
import importlib.util
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch


SPEC = importlib.util.spec_from_file_location(
    "display_trial", Path(__file__).resolve().parents[1] / "display-trial.py"
)
display = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(display)


class DisplayTrialTest(unittest.TestCase):
    def setUp(self):
        root = tempfile.TemporaryDirectory()
        self.addCleanup(root.cleanup)
        self.root = Path(root.name)
        self.peer = [str(self.root / "niri.sock"), 4, 17]
        self.output = {
            "logical": {"scale": 1.0, "transform": "90", "x": 0, "y": 0},
            "current_mode": 0,
            "modes": [{"width": 1920, "height": 1080, "refresh_rate": 60000}],
        }
        self.commands = []
        self.enterContext(patch.object(display, "context", return_value=(self.root, self.peer)))
        self.enterContext(patch.object(display, "current_outputs", side_effect=lambda: {"eDP-1": copy.deepcopy(self.output)}))
        self.enterContext(patch.object(display, "change", side_effect=self.change))
        self.start_guard = self.enterContext(patch.object(display.subprocess, "Popen"))

    def change(self, output, field, value):
        self.commands.append((output, field, value))
        self.output["logical"]["scale"] = float(value)

    def test_trial_records_previous_value_before_detaching_guard(self):
        trial = display.apply("eDP-1", "scale", "1.5")
        self.assertEqual(self.commands, [("eDP-1", "scale", "1.5")])
        self.assertTrue(self.start_guard.call_args.kwargs["start_new_session"])
        self.assertEqual(self.start_guard.call_args.args[0][-2:], ["watch", trial["token"]])
        with self.assertRaisesRegex(ValueError, "pending display trial"):
            display.apply("eDP-1", "scale", "2")
        display.finish("undo", trial["token"])
        self.assertEqual(self.commands[-1], ("eDP-1", "scale", "1"))
        self.assertEqual(self.output["logical"]["scale"], 1.0)

    def test_expired_confirmation_restores_original(self):
        trial = display.apply("eDP-1", "scale", "1.25")
        with patch.object(display.time, "monotonic", return_value=display.time.monotonic() + 30):
            display.finish("keep", trial["token"])
        self.assertEqual(self.output["logical"]["scale"], 1)

    def test_keep_and_stale_confirmation_use_the_current_token(self):
        trial = display.apply("eDP-1", "scale", "2")
        self.assertIn("No matching", display.finish("undo", "a" * 24)["message"])
        self.assertEqual(display.status()["token"], trial["token"])
        self.assertIn("kept", display.finish("keep", trial["token"])["message"])
        self.assertEqual(self.output["logical"]["scale"], 2)
        self.assertNotIn("token", display.status())

    def test_only_advertised_modes_and_typed_values_are_accepted(self):
        self.assertEqual(display.field_value(self.output, "transform"), "90")
        self.assertEqual(display.validate_request(self.output, "mode", "1920x1080@60.000"), "1920x1080@60.000")
        self.assertEqual(display.validate_request(self.output, "position", "-0001,002"), "-1,2")
        for field, value in (("mode", "auto"), ("mode", "800x600@60.000"), ("scale", "0"), ("position", "--help")):
            with self.subTest(field=field, value=value), self.assertRaises(ValueError):
                display.validate_request(self.output, field, value)

    def test_reflected_rotation_uses_the_same_value_for_display_and_rollback(self):
        self.output["logical"]["transform"] = "Flipped180"
        rotation = display.status()["outputs"][0]["rotation"]
        self.assertEqual(rotation, "flipped-180")
        self.assertEqual(display.field_value(self.output, "transform"), rotation)
        self.assertEqual(display.validate_request(self.output, "transform", rotation), rotation)
