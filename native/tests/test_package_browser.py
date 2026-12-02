import importlib.util
from pathlib import Path
import unittest
from unittest.mock import patch


SPEC = importlib.util.spec_from_file_location(
    "package_browser", Path(__file__).resolve().parents[1] / "package-browser.py"
)
packages = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(packages)


class PackageBrowserTest(unittest.TestCase):
    def test_pacman_results_distinguish_installed_and_repository_versions(self):
        local = packages.local_rows("thunar 4.20.1-1\nmalformed\n")
        self.assertEqual(local, [{"name": "thunar", "version": "4.20.1-1", "installed": True}])
        remote = packages.remote_rows("extra/thunar 4.20.2-1 [installed]\n    File manager\n"
                                      "extra/thunar-archive-plugin 1.0-1\n    Archives\n", {"thunar"})
        self.assertTrue(remote[0]["installed"])
        self.assertEqual(remote[0]["description"], "File manager")
        self.assertFalse(remote[1]["installed"])

    def test_unavailable_or_unsafe_transactions_never_launch_terminal(self):
        with (patch.object(packages, "transactions_available", return_value=False),
              patch.object(packages.subprocess, "Popen") as start):
            with self.assertRaisesRegex(ValueError, "independent Arch"):
                packages.transaction("install", "thunar")
            for operation, name in (("install", "--noconfirm"), ("install", "x/y"), ("remove-all", "thunar")):
                with self.subTest(operation=operation, name=name), self.assertRaises(ValueError):
                    packages.transaction(operation, name)
            start.assert_not_called()

    def test_terminal_handoff_preserves_pacman_confirmation(self):
        with (patch.object(packages, "transactions_available", return_value=True),
              patch.object(packages.subprocess, "Popen") as start):
            packages.transaction("remove", "thunar")
        self.assertEqual(start.call_args.args[0], [packages.TERMINAL, "--hold", packages.SUDO,
                                                  packages.PACMAN, "-R", "--", "thunar"])
