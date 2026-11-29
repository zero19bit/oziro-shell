#!/usr/bin/env python3
"""Guarded ASUS hardware bridge. Uses asusctl/asusd, never raw EC/sysfs writes."""
import json
import os
import re
import shutil
import subprocess
import sys
from pathlib import Path

PROFILES = ("Quiet", "Balanced", "Performance")
FANS = ("cpu", "gpu", "mid")
TIMEOUT = 4.0


def emit(value, code=0):
    print(json.dumps(value, ensure_ascii=True, separators=(",", ":")))
    return code


def run_asusctl(args, timeout=TIMEOUT):
    binary = shutil.which("asusctl")
    if not binary:
        return 127, "", "asusctl not installed"
    env = os.environ.copy()
    env["LC_ALL"] = "C"
    try:
        result = subprocess.run(
            [binary, *args], stdin=subprocess.DEVNULL, capture_output=True,
            text=True, encoding="utf-8", errors="replace", timeout=timeout,
            env=env, check=False,
        )
        return result.returncode, result.stdout.strip(), result.stderr.strip()
    except subprocess.TimeoutExpired:
        return 124, "", "asusctl timed out"
    except OSError as exc:
        return 126, "", str(exc)


def run_systemctl_active():
    binary = shutil.which("systemctl")
    if not binary:
        return None
    try:
        result = subprocess.run(
            [binary, "is-active", "asusd.service"], stdin=subprocess.DEVNULL,
            capture_output=True, text=True, timeout=2, check=False,
        )
        return result.stdout.strip() == "active"
    except (OSError, subprocess.TimeoutExpired):
        return None


def parse_ints(raw):
    try:
        values = [int(part.strip()) for part in raw.split(",") if part.strip()]
    except ValueError:
        return None
    return values if len(values) == 8 else None


def parse_ron_curves(output):
    curves = []
    for match in re.finditer(r"\(([^()]*)\)", output, re.S):
        body = match.group(1)
        fan_match = re.search(r"\bfan\s*:\s*(CPU|GPU|MID)\b", body)
        pwm_match = re.search(r"\bpwm\s*:\s*\[([^\]]*)\]", body)
        temp_match = re.search(r"\btemp\s*:\s*\[([^\]]*)\]", body)
        enabled_match = re.search(r"\benabled\s*:\s*(true|false)\b", body)
        if not (fan_match and pwm_match and temp_match and enabled_match):
            continue
        pwm = parse_ints(pwm_match.group(1))
        temps = parse_ints(temp_match.group(1))
        if pwm is None or temps is None:
            continue
        if any(value < 0 or value > 255 for value in pwm + temps):
            continue
        curves.append({
            "fan": fan_match.group(1),
            "enabled": enabled_match.group(1) == "true",
            "points": [{"temp": t, "pwm": p} for t, p in zip(temps, pwm)],
        })
    return curves


def validate_points(points, max_temp=100):
    if not isinstance(points, list) or len(points) != 8:
        raise ValueError("A fan curve must contain exactly eight points")
    temps, pwm = [], []
    for point in points:
        if not isinstance(point, dict):
            raise ValueError("Invalid fan curve point")
        t, p = point.get("temp"), point.get("pwm")
        if type(t) is not int or type(p) is not int:
            raise ValueError("Temperature and PWM must be integers")
        if not 0 <= t <= max_temp:
            raise ValueError("Temperature is outside the allowed range")
        if not 0 <= p <= 255:
            raise ValueError("PWM must be between 0 and 255")
        temps.append(t)
        pwm.append(p)
    if any(a > b for a, b in zip(temps, temps[1:])):
        raise ValueError("Temperatures must be non-decreasing")
    if any(a > b for a, b in zip(pwm, pwm[1:])):
        raise ValueError("Fan duty must be non-decreasing")
    return [{"temp": t, "pwm": p} for t, p in zip(temps, pwm)]


def parse_curve_argument(raw):
    pieces = raw.split(",")
    if len(pieces) != 8:
        raise ValueError("Expected eight temperature:PWM pairs")
    points = []
    for piece in pieces:
        match = re.fullmatch(r"\s*(\d{1,3})c:(\d{1,3})\s*", piece)
        if not match:
            raise ValueError("Use raw curve values such as 45c:20 (without %)")
        points.append({"temp": int(match.group(1)), "pwm": int(match.group(2))})
    return validate_points(points)


def serialize_points(points, max_temp=100):
    points = validate_points(points, max_temp=max_temp)
    return ",".join(f"{point['temp']}c:{point['pwm']}" for point in points)


def query_profile(profile):
    if profile not in PROFILES:
        raise ValueError("Unsupported fan profile")
    code, out, err = run_asusctl(["fan-curve", "--mod-profile", profile])
    if code != 0:
        raise RuntimeError(err or out or f"asusctl exited with {code}")
    curves = parse_ron_curves(out)
    if not curves:
        raise RuntimeError("asusctl returned no parseable fan curves for " + profile)
    return curves


def find_curve(curves, fan):
    for curve in curves:
        if curve["fan"] == fan.upper():
            return curve
    raise RuntimeError("The " + fan.upper() + " fan curve is not exposed by this laptop")


def parse_battery_limit(output):
    match = re.search(r"(?:current\s+)?battery\s+charge\s+limit\s*:\s*(\d{1,3})\s*%", output, re.I)
    if not match:
        return None
    value = int(match.group(1))
    return value if 20 <= value <= 100 else None


def read_battery_limit():
    code, out, err = run_asusctl(["battery", "info"])
    if code != 0:
        return None
    return parse_battery_limit(out)


def probe():
    version_code, version_out, version_err = run_asusctl(["--version"])
    if version_code != 0:
        version_code, version_out, version_err = run_asusctl(["info"])
    version_match = re.search(r"asusctl\s+v?([0-9][A-Za-z0-9.+-]*)", version_out, re.I)
    fan_profiles, errors = [], []
    for profile in PROFILES:
        try:
            curves = query_profile(profile)
            fan_profiles.append({"profile": profile, "curves": curves})
        except (ValueError, RuntimeError) as exc:
            errors.append(profile + ": " + str(exc)[:180])
    battery_limit = read_battery_limit()
    platform_profile = ""
    try:
        platform_profile = Path("/sys/firmware/acpi/platform_profile").read_text(encoding="ascii").strip()
    except OSError:
        pass
    return {
        "ok": True, "action": "probe",
        "asusctlAvailable": shutil.which("asusctl") is not None,
        "asusctlVersion": version_match.group(1) if version_match else None,
        "daemonActive": run_systemctl_active(),
        "fanCurveSupported": bool(fan_profiles),
        "fanProfiles": fan_profiles,
        "batterySupported": battery_limit is not None,
        "batteryLimit": battery_limit,
        "platformProfile": platform_profile,
        "probeErrors": errors,
    }


def require_mutation_context():
    if os.geteuid() == 0:
        raise PermissionError("Do not run the Oziro ASUS bridge as root")
    if os.environ.get("OZIRO_NESTED_PREVIEW") == "1":
        raise PermissionError("Hardware changes are disabled in nested preview")
    if os.environ.get("OZIRO_LOGIN_SESSION") != "1":
        raise PermissionError("Hardware changes are available only in the independent Oziro session")


def enable_curve(profile, fan, enabled):
    return run_asusctl([
        "fan-curve", "--mod-profile", profile,
        "--enable-fan-curve", "true" if enabled else "false",
        "--fan", fan,
    ])


def apply_curve(profile, fan, raw_data):
    require_mutation_context()
    if profile not in PROFILES or fan not in FANS:
        raise ValueError("Invalid profile or fan")
    points = parse_curve_argument(raw_data)
    old = find_curve(query_profile(profile), fan)
    code, out, err = run_asusctl([
        "fan-curve", "--mod-profile", profile, "--fan", fan,
        "--data", serialize_points(points),
    ])
    if code == 0:
        code, out, err = enable_curve(profile, fan, old["enabled"])
    if code == 0:
        try:
            new = find_curve(query_profile(profile), fan)
            if new["points"] == points and new["enabled"] == old["enabled"]:
                return {"ok": True, "action": "apply_curve", "profile": profile, "fan": fan,
                        "message": "Curve saved and verified; previous enabled state preserved"}
            err = "Read-back did not match the requested curve"
        except (RuntimeError, ValueError) as exc:
            err = str(exc)
    rollback_code, rollback_out, rollback_err = run_asusctl([
        "fan-curve", "--mod-profile", profile, "--fan", fan,
        "--data", serialize_points(old["points"], max_temp=255),
    ])
    enable_code, enable_out, enable_err = enable_curve(profile, fan, old["enabled"])
    if rollback_code != 0 or enable_code != 0:
        raise RuntimeError("Apply failed and automatic rollback was not confirmed; check asusctl/firmware state")
    raise RuntimeError((err or out or "Curve apply failed") + "; previous curve restored")


def set_curve_enabled(profile, fan, enabled_text):
    require_mutation_context()
    if profile not in PROFILES or fan not in FANS or enabled_text not in ("true", "false"):
        raise ValueError("Invalid profile, fan or enabled state")
    old = find_curve(query_profile(profile), fan)
    wanted = enabled_text == "true"
    if old["enabled"] == wanted:
        return {"ok": True, "action": "enable_curve", "profile": profile, "fan": fan,
                "enabled": wanted, "message": "No change needed"}
    code, out, err = enable_curve(profile, fan, wanted)
    if code == 0:
        try:
            new = find_curve(query_profile(profile), fan)
            if new["enabled"] == wanted:
                return {"ok": True, "action": "enable_curve", "profile": profile, "fan": fan,
                        "enabled": wanted, "message": "Curve state saved and verified"}
            err = "Read-back did not match requested enabled state"
        except (RuntimeError, ValueError) as exc:
            err = str(exc)
    restore_code, restore_out, restore_err = enable_curve(profile, fan, old["enabled"])
    if restore_code != 0:
        raise RuntimeError("Enable change failed and previous state could not be restored")
    raise RuntimeError((err or out or "Curve enable failed") + "; previous state restored")


def set_battery_limit(raw):
    require_mutation_context()
    if not re.fullmatch(r"(?:[2-9][0-9]|100)", raw):
        raise ValueError("Battery charge limit must be an integer from 20 to 100")
    wanted = int(raw)
    old = read_battery_limit()
    if old is None:
        raise RuntimeError("asusctl battery limit is unavailable on this system")
    code, out, err = run_asusctl(["battery", "limit", str(wanted)])
    if code == 0 and read_battery_limit() == wanted:
        return {"ok": True, "action": "set_battery_limit", "batteryLimit": wanted,
                "message": "Battery charge limit saved and verified"}
    rollback_code, rollback_out, rollback_err = run_asusctl(["battery", "limit", str(old)])
    if rollback_code != 0 or read_battery_limit() != old:
        raise RuntimeError("Battery limit change failed and previous threshold could not be verified; inspect asusctl")
    raise RuntimeError((err or out or "Battery limit could not be verified") + "; previous threshold restored")


def self_test():
    ron = """Fan curves for Balanced
[
    (fan: CPU, pwm: [5, 22, 38, 45, 56, 63, 81, 94], temp: [45, 49, 54, 68, 74, 79, 84, 89], enabled: false),
    (fan: GPU, pwm: [5, 20, 38, 43, 56, 66, 84, 112], temp: [40, 42, 43, 60, 65, 69, 74, 78], enabled: true),
]"""
    parsed = parse_ron_curves(ron)
    good = [{"temp": 40 + i * 5, "pwm": i * 20} for i in range(8)]
    checks = [
        len(parsed) == 2,
        parsed[0]["fan"] == "CPU" and parsed[0]["points"][0] == {"temp": 45, "pwm": 5},
        parsed[1]["fan"] == "GPU" and parsed[1]["enabled"] is True,
        len(parse_ron_curves("(fan: CPU, pwm: [1], temp: [2], enabled: false)")) == 0,
        validate_points(good) == good,
        len(parse_curve_argument(serialize_points(good))) == 8,
    ]
    for bad in (
        good[:-1],
        [dict(p) for p in good[:-1]] + [{"temp": 101, "pwm": 255}],
        [{"temp": p["temp"], "pwm": 250 - i * 10} for i, p in enumerate(good)],
        [{"temp": 100 - i, "pwm": p["pwm"]} for i, p in enumerate(good)],
    ):
        try:
            validate_points(bad)
            checks.append(False)
        except ValueError:
            checks.append(True)
    checks.extend([
        serialize_points(good).count(",") == 7,
        parse_battery_limit("Current battery charge limit: 80%") == 80,
        parse_battery_limit("unsupported") is None,
        serialize_points([{"temp": 109, "pwm": 100}] * 8, max_temp=255).startswith("109c:100"),
    ])
    return emit({"passed": sum(checks), "total": len(checks)}, 0 if all(checks) else 1)


def main(argv):
    if argv == ["--self-test"]:
        return self_test()
    if argv == ["probe"]:
        return emit(probe())
    try:
        if len(argv) == 4 and argv[0] == "apply-curve":
            result = apply_curve(argv[1], argv[2], argv[3])
        elif len(argv) == 4 and argv[0] == "enable-curve":
            result = set_curve_enabled(argv[1], argv[2], argv[3])
        elif len(argv) == 2 and argv[0] == "set-battery-limit":
            result = set_battery_limit(argv[1])
        else:
            return emit({"ok": False, "error": "Usage: probe | apply-curve PROFILE FAN DATA | enable-curve PROFILE FAN true|false | set-battery-limit 20..100"}, 2)
        return emit(result)
    except (ValueError, PermissionError, RuntimeError) as exc:
        return emit({"ok": False, "error": str(exc)}, 1)


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
