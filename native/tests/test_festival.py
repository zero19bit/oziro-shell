import importlib.util
from pathlib import Path
import re
import tempfile
import unittest
from unittest.mock import patch

NATIVE = Path(__file__).resolve().parents[1]


def load_helper(filename):
    spec = importlib.util.spec_from_file_location(filename, NATIVE / filename)
    helper = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(helper)
    return helper


monitor = load_helper("system-monitor.py")
asus = load_helper("asus-hardware.py")


class MonitorTests(unittest.TestCase):
    def test_cpu_aggregates_without_double_counting_guest_ticks(self):
        stat = "cpu  10 2 3 40 5 1 1 2 4 1\ncpu0 5 1 1 20\ncpu1 5 1 2 20\n"
        self.assertEqual(monitor.cpu_counters(stat), {"total": 64, "idle": 45, "cores": 2})

    def test_missing_and_invalid_cpu_data(self):
        for value in ("", "\n", "cpu0 1 2 3 4", "cpu 1 2 -3 4", "cpu 1 2 3"):
            with self.subTest(value=value):
                self.assertIsNone(monitor.cpu_counters(value))

    def test_memory_snapshot_requires_memavailable(self):
        self.assertEqual(monitor.memory_bytes("MemTotal: 10 kB\nMemAvailable: 4 kB\n"),
                         {"total": 10240, "used": 6144})
        self.assertIsNone(monitor.memory_bytes("MemTotal: 10 kB\nMemFree: 3 kB\n"))
        self.assertIsNone(monitor.memory_bytes("MemTotal: 10 kB\nMemAvailable: 17 kB\n"))

    def test_drm_connectors_and_unavailable_vram(self):
        with tempfile.TemporaryDirectory() as directory:
            drm = Path(directory)
            device = drm / "card1" / "device"
            device.mkdir(parents=True)
            (drm / "card1-HDMI-A-1").mkdir()
            (device / "vendor").write_text("0x1002\n")
            (device / "device").write_text("0x1700\n")
            (device / "mem_info_vram_total").write_text("1024\n")
            self.assertEqual(monitor.gpu_devices(drm), [
                {"card": "card1", "vendor": "AMD", "pciDevice": "0x1700", "vram": None}
            ])
            (device / "mem_info_vram_used").write_text("256\n")
            self.assertEqual(monitor.gpu_devices(drm)[0]["vram"], {"total": 1024, "used": 256})

    def test_storage_and_inventory_are_optional(self):
        with patch.object(monitor, "disk_bytes") as disk, patch.object(monitor, "gpu_devices") as gpu:
            self.assertEqual(set(monitor.snapshot()), {"cpu", "memory"})
            disk.assert_not_called()
            gpu.assert_not_called()
            self.assertEqual(set(monitor.snapshot(True)), {"cpu", "memory", "storage", "gpus"})

    def test_activity_uses_interface_and_whole_disk_bytes(self):
        interface = "Inter-| Receive | Transmit\n face | bytes | bytes\n"
        interface += " lo: " + "1 " * 16 + "\n"
        interface += " wlan0: 123 0 0 0 0 0 0 0 456 0 0 0 0 0 0 0\n"
        self.assertEqual(monitor.network_counters(interface), {"wlan0": [123, 456]})
        with tempfile.TemporaryDirectory() as directory:
            block = Path(directory)
            (block / "8:0").mkdir()
            (block / "8:1").mkdir()
            (block / "8:1" / "partition").touch()
            lines = "8 0 sda 1 0 123 0 1 0 456 0 0 0 0\n8 1 sda1 1 0 789 0 1 0 900 0 0 0 0\n"
            self.assertEqual(monitor.disk_counters(lines, block), {"8:0:sda": [123 * 512, 456 * 512]})

    def test_process_stat_handles_spaces_and_closing_parentheses(self):
        fields = ["S"] + ["0"] * 21
        fields[11], fields[12], fields[19], fields[21] = "3", "7", "99", "2"
        state = monitor.process_stat("73 (Qt helper) job) " + " ".join(fields), 4096)
        self.assertEqual(state, {"pid": 73, "name": "Qt helper) job", "ticks": 10, "start": 99, "rss": 8192})
        self.assertIsNone(monitor.process_stat("73 (vanished)", 4096))


class AsusRecoveryTests(unittest.TestCase):
    def test_conflicting_operations_are_refused_and_lock_released(self):
        with tempfile.TemporaryDirectory() as directory:
            with asus.mutation_lock(directory):
                with self.assertRaisesRegex(RuntimeError, "still running"):
                    with asus.mutation_lock(directory):
                        self.fail("second operation obtained the lock")
            with asus.mutation_lock(directory):
                self.assertEqual((Path(directory) / "oziro-asus-hardware.lock").stat().st_mode & 0o777, 0o600)

    def test_dangling_symlink_backup_is_preserved(self):
        with tempfile.TemporaryDirectory() as directory:
            backup = Path(directory) / "fan-curve-backups.json"
            backup.symlink_to(Path(directory) / "missing")
            with patch.object(asus, "manual_backup_path", return_value=backup):
                with self.assertRaisesRegex(RuntimeError, "symlink"):
                    asus.load_manual_backups()
                with self.assertRaisesRegex(RuntimeError, "symlink"):
                    asus.save_manual_backups({})
            self.assertTrue(backup.is_symlink())


class PayloadTests(unittest.TestCase):
    def test_payload_lists_include_every_runtime_module(self):
        runtime = {p.name for p in NATIVE.iterdir() if p.suffix in (".qml", ".js", ".svg", ".py")}
        manifest = (NATIVE / "runtime-files.sh").read_text()
        common = re.search(r"^oziro_runtime_files=\(([^)]+)\)$", manifest, re.MULTILINE)[1].split()
        user = re.search(r"^oziro_user_tools=\(([^)]+)\)$", manifest, re.MULTILINE)[1].split()
        self.assertEqual(common[-1], "shell.qml")
        for filename, extras in {
            "preflight.sh": user, "install.sh": user, "live-update.sh": [],
            "login-session-install.sh": ["login-session.sh", "oziro-preview.desktop"],
        }.items():
            with self.subTest(filename=filename):
                script = (NATIVE / filename).read_text()
                self.assertRegex(script, r'source "\$(?:src|dir)/runtime-files\.sh"')
                self.assertIn('"${oziro_runtime_files[@]}"', script)
                entries = common + extras
                self.assertEqual(len(entries), len(set(entries)), "repeated manifest entry")
                self.assertEqual(runtime.difference(entries), set(), "runtime files missing")
                self.assertEqual({name for name in entries if not (NATIVE / name).is_file()}, set())


if __name__ == "__main__":
    unittest.main()
