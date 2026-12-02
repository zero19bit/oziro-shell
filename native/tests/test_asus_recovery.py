import importlib.util
import json
import os
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest
from unittest.mock import patch


HELPER = Path(__file__).resolve().parents[1] / "asus-hardware.py"
SPEC = importlib.util.spec_from_file_location("asus_hardware", HELPER)
asus = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(asus)


class AsusRecoveryTest(unittest.TestCase):
    def setUp(self):
        directory = tempfile.TemporaryDirectory()
        self.addCleanup(directory.cleanup)
        self.root = Path(directory.name)
        self.backup = self.root / "oziro" / "fan-curve-backups.json"
        self.backup.parent.mkdir()
        self.original = [{"temp": 25 + i * 8, "pwm": 30 + i * 20} for i in range(8)]
        self.fixed = [{"temp": p["temp"], "pwm": 204} for p in self.original]
        self.old = {"points": self.original, "enabled": False}
        self.enterContext(patch.object(asus, "manual_backup_path", return_value=self.backup))

    def write_backup(self, curves, version=1):
        self.backup.write_text(json.dumps({"version": version, "curves": curves}), encoding="utf-8")

    def test_normalization_accepts_known_tokens_only(self):
        self.assertEqual(asus.canonical_profile(" qUiEt "), "Quiet")
        self.assertEqual(asus.canonical_fan(" CPU "), "cpu")
        for token in ("idle", "../Quiet", "Quiet|cpu", None):
            with self.subTest(profile=token), self.assertRaises(ValueError):
                asus.canonical_profile(token)
        for token in ("CPU/GPU", "all", "--cpu", None):
            with self.subTest(fan=token), self.assertRaises(ValueError):
                asus.canonical_fan(token)

    def test_case_insensitive_legacy_backup_and_conflicting_keys(self):
        self.write_backup({" quiet |CPU": self.old})
        self.assertEqual(asus.manual_backup_list(), [{"profile": "Quiet", "fan": "cpu"}])
        self.write_backup({"Quiet|cpu": self.old, "quiet|CPU": self.old})
        with self.assertRaisesRegex(RuntimeError, "duplicate"):
            asus.load_manual_backups()

    def test_restore_refuses_unrelated_live_curve_and_keeps_backup(self):
        self.write_backup({"Quiet|cpu": {**self.old, "manualPoints": [self.fixed]}}, version=2)
        previous = self.backup.read_bytes()
        current = {"fan": "CPU", "points": self.original, "enabled": True}
        with (patch.object(asus, "require_mutation_context"),
              patch.object(asus, "query_profile", return_value=[current]),
              patch.object(asus, "write_curve_state") as write):
            with self.assertRaisesRegex(RuntimeError, "refusing to overwrite a newer custom curve"):
                asus.restore_previous_curve("quiet", "CPU")
            write.assert_not_called()
        self.assertEqual(self.backup.read_bytes(), previous)

    def test_cli_restore_quiet_cpu_using_only_fake_asusctl(self):
        self.write_backup({"quiet|CPU": self.old})
        runtime = self.root / "run"
        runtime.mkdir(mode=0o700)
        binary = self.root / "asusctl"
        calls = self.root / "calls"
        temps = ",".join(str(point["temp"]) for point in self.original)
        pwm = ",".join(str(point["pwm"]) for point in self.original)
        # The provider already exposes the original state. The CLI must query
        # once and clear the backup without issuing any mutation.
        binary.write_text(
            "#!/bin/sh\n"
            "printf '%s\\n' \"$*\" >> \"$OZIRO_TEST_CALLS\"\n"
            "[ \"$*\" = 'fan-curve --mod-profile Quiet' ] || exit 99\n"
            f"printf '%s\\n' '(fan: CPU, pwm: ({pwm}), temp: ({temps}), enabled: false)'\n",
            encoding="utf-8",
        )
        binary.chmod(0o700)
        result = subprocess.run(
            [sys.executable, "-I", str(HELPER), "restore-previous-curve", "quiet", "cpu"],
            env={**os.environ, "PATH": str(self.root), "XDG_CONFIG_HOME": str(self.root),
                 "XDG_RUNTIME_DIR": str(runtime), "OZIRO_LOGIN_SESSION": "1",
                 "OZIRO_NESTED_PREVIEW": "0", "OZIRO_TEST_CALLS": str(calls)},
            capture_output=True, text=True, timeout=10, check=False,
        )
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
        self.assertEqual(json.loads(result.stdout)["action"], "restore_previous_curve")
        self.assertEqual(calls.read_text(encoding="utf-8"), "fan-curve --mod-profile Quiet\n")
        self.assertFalse(self.backup.exists())


if __name__ == "__main__":
    unittest.main()
