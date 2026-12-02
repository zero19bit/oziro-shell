import importlib.util
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch


SPEC = importlib.util.spec_from_file_location(
    "power_provider", Path(__file__).resolve().parents[1] / "power-provider.py"
)
power = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(power)
PPD, PPD_PATH = power.PPD_APIS[0]


def variant(signature, data):
    return {"type": signature, "data": data}


def ppd_properties(profile):
    return {"ActiveProfile": variant("s", profile), "Profiles": variant("aa{sv}", [
        {"Profile": variant("s", "balanced"), "PlatformDriver": variant("s", "platform_profile")},
        {"Profile": variant("s", "power-saver"), "PlatformDriver": variant("s", "platform_profile")},
        {"Profile": variant("u", 3)},
    ])}


class PowerProviderTest(unittest.TestCase):
    def test_requests_keep_asus_ppd_kernel_and_epp_separate(self):
        def fake_bus(service, path, interface, method, *args, **kwargs):
            if method == "ListNames":
                return [[power.ASUS_SERVICE, PPD]]
            if service == PPD:
                self.assertEqual((path, method, args), (PPD_PATH, "GetAll", ("s", PPD)))
                return [ppd_properties("balanced")]
            if service == power.ASUS_SERVICE:
                return [{"PlatformProfile": variant("u", 2), "PlatformProfileOnAc": variant("u", 1),
                         "PlatformProfileOnBattery": variant("u", 3)}]
            self.fail(f"Unexpected D-Bus request: {service}, {method}")

        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            for name, value in {
                "firmware/acpi/platform_profile": "custom",
                "devices/system/cpu/cpufreq/policy0/energy_performance_preference": "power",
                "devices/system/cpu/cpufreq/policy1/energy_performance_preference": "performance",
                "devices/system/cpu/cpufreq/policy2/energy_performance_preference": "power",
                "class/power_supply/BAT0/charge_control_end_threshold": "80",
            }.items():
                path = root / name
                path.parent.mkdir(parents=True, exist_ok=True)
                path.write_text(value, encoding="ascii")
            with patch.object(power, "bus_call", side_effect=fake_bus):
                state = power.snapshot(root)
        self.assertEqual(state["policy"], "conflict")
        self.assertEqual(state["allowedProfiles"], [])
        self.assertEqual(state["asus"]["profile"], "Quiet")
        self.assertEqual(state["asus"]["acProfile"], "Performance")
        self.assertEqual(state["asus"]["batteryProfile"], "Low power")
        self.assertEqual(state["ppd"]["profile"], "balanced")
        self.assertEqual(state["kernel"]["platformProfile"], "custom")
        self.assertEqual(state["kernel"]["cpuEpp"], {"power": 2, "performance": 1})
        self.assertEqual(state["kernel"]["chargeLimits"], {"BAT0": 80})

    def test_unavailable_bus_preserves_kernel_result_without_writes(self):
        with tempfile.TemporaryDirectory() as directory, patch.object(power, "bus_call", return_value=None):
            state = power.snapshot(Path(directory))
        self.assertEqual(state["policy"], "bus-unavailable")
        self.assertIsNone(state["kernel"]["platformProfile"])
        self.assertFalse(state["allowedProfiles"])

    def test_supported_ppd_set_is_owner_bound_and_verified(self):
        original = {"policy": "ppd", "ppd": {"service": PPD, "profile": "balanced"},
                    "allowedProfiles": ["balanced", "power-saver"]}
        updated = {**original, "ppd": {"service": PPD, "profile": "power-saver"}}
        with (patch.dict(power.os.environ, {"OZIRO_NESTED_PREVIEW": "0"}),
              patch.object(power.os, "geteuid", return_value=1000),
              patch.object(power, "snapshot", side_effect=[original, updated]),
              patch.object(power, "bus_call", side_effect=[[":1.12"], []]) as bus):
            self.assertEqual(power.set_profile("power-saver"), updated)
        self.assertEqual(bus.call_args.args,
                         (":1.12", PPD_PATH, "org.freedesktop.DBus.Properties",
                          "Set", "ssv", PPD, "ActiveProfile", "s", "power-saver"))
        self.assertTrue(bus.call_args.kwargs["interactive"])

    def test_stale_readback_reports_failure(self):
        state = {"policy": "ppd", "ppd": {"service": PPD, "profile": "balanced"},
                 "allowedProfiles": ["balanced", "power-saver"]}
        with (patch.dict(power.os.environ, {"OZIRO_NESTED_PREVIEW": "0"}),
              patch.object(power.os, "geteuid", return_value=1000),
              patch.object(power, "snapshot", return_value=state),
              patch.object(power, "bus_call", side_effect=[[":1.12"], []])):
            self.assertIn("verified", power.set_profile("power-saver")["error"])

    def test_conflict_and_preview_refuse_even_valid_requests(self):
        with (patch.object(power.os, "geteuid", return_value=1000),
              patch.object(power, "snapshot", return_value={"allowedProfiles": [], "policy": "conflict"}) as read,
              patch.object(power, "bus_call") as bus):
            with patch.dict(power.os.environ, {"OZIRO_NESTED_PREVIEW": "1"}):
                self.assertIn("unprivileged", power.set_profile("balanced")["error"])
                read.assert_not_called()
            with patch.dict(power.os.environ, {"OZIRO_NESTED_PREVIEW": "0"}):
                self.assertIn("blocks", power.set_profile("balanced")["error"])
            bus.assert_not_called()


if __name__ == "__main__":
    unittest.main()
