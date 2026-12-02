#!/usr/bin/env python3
"""Guarded ASUS hardware bridge. Uses asusctl/asusd, never raw EC/sysfs writes."""
from contextlib import contextmanager
import fcntl
import json
import os
import re
import shutil
import stat
import subprocess
import sys
import tempfile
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
    """Parse the RON tuples printed by asusctl, plus older list-style output."""
    curves = []
    fan_matches = list(re.finditer(r"\bfan\s*:\s*(CPU|GPU|MID)\b", output, re.I))
    for index, fan_match in enumerate(fan_matches):
        end = fan_matches[index + 1].start() if index + 1 < len(fan_matches) else len(output)
        body = output[fan_match.end():end]

        def read_values(field):
            match = re.search(
                rf"\b{field}\s*:\s*(?:\(([^()]*)\)|\[([^\[\]]*)\])",
                body,
                re.I,
            )
            if not match:
                return None
            raw = match.group(1) if match.group(1) is not None else match.group(2)
            return parse_ints(raw)

        pwm = read_values("pwm")
        temps = read_values("temp")
        enabled_match = re.search(r"\benabled\s*:\s*(true|false)\b", body, re.I)
        if pwm is None or temps is None or enabled_match is None:
            continue
        if any(value < 0 or value > 255 for value in pwm + temps):
            continue
        curves.append({
            "fan": fan_match.group(1).upper(),
            "enabled": enabled_match.group(1).lower() == "true",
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



def canonical_profile(value):
    if not isinstance(value, str):
        raise ValueError("Invalid ASUS profile")
    result = next((p for p in PROFILES if p.casefold() == value.strip().casefold()), None)
    if result is None:
        raise ValueError("Invalid ASUS profile")
    return result


def canonical_fan(value):
    if not isinstance(value, str):
        raise ValueError("Invalid fan channel")
    result = next((f for f in FANS if f.casefold() == value.strip().casefold()), None)
    if result is None:
        raise ValueError("Invalid fan channel")
    return result


def same_curve_state(left, right):
    return left["points"] == right["points"] and left["enabled"] == right["enabled"]


def is_fixed_duty_state(curve):
    points = curve["points"]
    return (
        curve["enabled"]
        and len(points) == 8
        and all(point["pwm"] == points[0]["pwm"] for point in points)
        and 204 <= points[0]["pwm"] <= 255
    )


def manual_backup_path():
    config_home = os.environ.get("XDG_CONFIG_HOME")
    base = Path(config_home) if config_home and os.path.isabs(config_home) else Path.home() / ".config"
    return base / "oziro" / "fan-curve-backups.json"


def load_manual_backups():
    path = manual_backup_path()
    if path.is_symlink() or path.parent.is_symlink():
        raise RuntimeError("Manual fan backup path is a symlink")
    if not path.exists():
        return {}
    if not path.is_file() or path.stat().st_size > 65536:
        raise RuntimeError("Manual fan backup file is unsafe or too large; refusing to modify it")
    try:
        data = json.loads(path.read_text(encoding="utf-8"))
    except (OSError, UnicodeError, json.JSONDecodeError) as exc:
        raise RuntimeError("Manual fan backup file cannot be read: " + str(exc))
    version = data.get("version") if isinstance(data, dict) else None
    if type(version) is not int or version not in (1, 2) or not isinstance(data.get("curves"), dict):
        raise RuntimeError("Manual fan backup file has an unsupported format")
    backups = {}
    for key, entry in data["curves"].items():
        if not isinstance(key, str) or "|" not in key or not isinstance(entry, dict):
            raise RuntimeError("Manual fan backup file contains an invalid entry")
        try:
            profile, fan = key.split("|", 1)
            canonical_key = canonical_profile(profile) + "|" + canonical_fan(fan)
        except ValueError as exc:
            raise RuntimeError("Manual fan backup file contains an invalid profile or fan") from exc
        if canonical_key in backups:
            raise RuntimeError("Manual fan backup file contains duplicate entries for " + canonical_key)
        if type(entry.get("enabled")) is not bool:
            raise RuntimeError("Manual fan backup file contains an invalid enabled state")
        try:
            points = validate_points(entry.get("points"))
            manual_points = []
            if version == 2:
                raw_manual_points = entry.get("manualPoints", [])
                if not isinstance(raw_manual_points, list) or len(raw_manual_points) > 8:
                    raise ValueError("Invalid fixed-duty state list")
                manual_points = [validate_points(item) for item in raw_manual_points]
        except (ValueError, TypeError) as exc:
            raise RuntimeError("Manual fan backup file contains an invalid curve: " + str(exc))
        backups[canonical_key] = {
            "points": points,
            "enabled": entry["enabled"],
            "manualPoints": manual_points,
        }
    return backups


def save_manual_backups(backups):
    path = manual_backup_path()
    if path.is_symlink() or path.parent.is_symlink():
        raise RuntimeError("Manual fan backup path is a symlink")
    if not backups:
        try:
            path.unlink()
        except FileNotFoundError:
            pass
        return
    path.parent.mkdir(parents=True, exist_ok=True, mode=0o700)
    normalized = {}
    for key, entry in backups.items():
        normalized[key] = {
            "points": validate_points(entry["points"]),
            "enabled": entry["enabled"],
            "manualPoints": [validate_points(points) for points in entry.get("manualPoints", [])],
        }
    payload = json.dumps({"version": 2, "curves": normalized}, separators=(",", ":"))
    fd, temp_path = tempfile.mkstemp(prefix=".fan-curve-", suffix=".tmp", dir=str(path.parent))
    try:
        os.fchmod(fd, 0o600)
        with os.fdopen(fd, "w", encoding="utf-8") as stream:
            stream.write(payload)
            stream.flush()
            os.fsync(stream.fileno())
        os.replace(temp_path, path)
        directory = os.open(path.parent, os.O_DIRECTORY | os.O_RDONLY | os.O_CLOEXEC)
        try:
            os.fsync(directory)
        finally:
            os.close(directory)
    except Exception:
        try:
            os.close(fd)
        except OSError:
            pass
        try:
            os.unlink(temp_path)
        except OSError:
            pass
        raise


def manual_backup_list():
    return [
        {"profile": key.split("|", 1)[0], "fan": key.split("|", 1)[1]}
        for key in load_manual_backups()
    ]


def manual_duty_points(points, percent):
    if type(percent) is not int or not 80 <= percent <= 100:
        raise ValueError("Fixed fan duty must be an integer from 80 to 100 percent")
    original = validate_points(points)
    pwm = round(percent * 255 / 100)
    return [{"temp": point["temp"], "pwm": pwm} for point in original]


def write_curve_state(profile, fan, points, enabled):
    points = validate_points(points, max_temp=255)
    data = serialize_points(points, max_temp=255)
    code, out, err = run_asusctl([
        "fan-curve", "--mod-profile", profile, "--fan", fan, "--data", data,
    ])
    if code != 0:
        return False, err or out or "Fan curve write failed"
    code, out, err = enable_curve(profile, fan, enabled)
    if code != 0:
        return False, err or out or "Fan curve enable state could not be applied"
    try:
        observed = find_curve(query_profile(profile), fan)
    except (RuntimeError, ValueError) as exc:
        return False, str(exc)
    if observed["points"] != points or observed["enabled"] is not enabled:
        return False, "Fan curve read-back did not match the requested state"
    return True, ""


def set_manual_duty(profile, fan, raw_percent):
    require_mutation_context()
    profile, fan = canonical_profile(profile), canonical_fan(fan)
    if not re.fullmatch(r"(?:8[0-9]|9[0-9]|100)", raw_percent):
        raise ValueError("Fixed fan duty must be an integer from 80 to 100 percent")
    percent = int(raw_percent)
    current = find_curve(query_profile(profile), fan)
    key = profile + "|" + fan
    backups = load_manual_backups()
    created = key not in backups
    if created:
        entry = {"points": current["points"], "enabled": current["enabled"], "manualPoints": []}
        current_is_original = True
    else:
        entry = backups[key]
        current_is_original = same_curve_state(current, entry)
        known_manual = entry.get("manualPoints", [])
        current_is_manual = (
            current["enabled"] and current["points"] in known_manual
        ) if known_manual else is_fixed_duty_state(current)
        if not current_is_original and not current_is_manual:
            raise RuntimeError("This fan curve changed after the manual backup was made; restore or review it before replacing it")

    target = manual_duty_points(current["points"], percent)
    candidates = list(entry.get("manualPoints", []))
    if is_fixed_duty_state(current) and current["points"] not in candidates:
        candidates.append(current["points"])
    if target not in candidates:
        candidates.append(target)
    entry["manualPoints"] = candidates[-8:]
    backups[key] = entry

    # Persist the original curve and the intended fixed state before touching hardware.
    save_manual_backups(backups)
    try:
        ok, error = write_curve_state(profile, fan, target, True)
        if not ok:
            raise RuntimeError(error)
        entry["manualPoints"] = [target]
        backups[key] = entry
        save_manual_backups(backups)
    except (RuntimeError, ValueError, OSError) as exc:
        restored, restore_error = write_curve_state(
            profile, fan, current["points"], current["enabled"]
        )
        if restored:
            if current_is_original:
                backups.pop(key, None)
            else:
                entry["manualPoints"] = [current["points"]] if is_fixed_duty_state(current) else []
                backups[key] = entry
            try:
                save_manual_backups(backups)
            except OSError as save_exc:
                raise RuntimeError(str(exc) + "; previous fan state restored, but backup metadata could not be saved: " + str(save_exc))
            raise RuntimeError(str(exc) + "; previous fan state restored and verified")
        entry["manualPoints"] = candidates
        backups[key] = entry
        try:
            save_manual_backups(backups)
        except OSError:
            pass
        raise RuntimeError(str(exc) + "; automatic rollback could not be verified; backup retained. " + restore_error)

    return {
        "ok": True, "action": "set_manual_duty", "profile": profile, "fan": fan,
        "dutyPercent": percent,
        "message": "Constant PWM duty applied and verified; previous curve is backed up for restore",
    }


def restore_previous_curve(profile, fan):
    require_mutation_context()
    profile, fan = canonical_profile(profile), canonical_fan(fan)
    backups = load_manual_backups()
    key = profile + "|" + fan
    if key not in backups:
        raise RuntimeError("No Oziro manual-duty backup exists for this profile and fan")
    entry = backups[key]
    current = find_curve(query_profile(profile), fan)
    original = {"points": entry["points"], "enabled": entry["enabled"]}
    if same_curve_state(current, original):
        backups.pop(key, None)
        try:
            save_manual_backups(backups)
        except OSError as exc:
            raise RuntimeError("Previous curve is already restored, but backup cleanup failed: " + str(exc))
        return {
            "ok": True, "action": "restore_previous_curve", "profile": profile, "fan": fan,
            "message": "Previous curve was already restored; backup cleared",
        }

    expected = entry.get("manualPoints", [])
    if expected:
        is_expected_manual = current["enabled"] and current["points"] in expected
    else:
        # Backward compatibility for version-1 backups created before exact fixed-state tracking.
        is_expected_manual = is_fixed_duty_state(current)
    if not is_expected_manual:
        raise RuntimeError("The current curve no longer matches Oziro's saved fixed-duty state; refusing to overwrite a newer custom curve")

    restored, error = write_curve_state(profile, fan, original["points"], original["enabled"])
    if not restored:
        rolled_back, rollback_error = write_curve_state(
            profile, fan, current["points"], current["enabled"]
        )
        if rolled_back:
            raise RuntimeError("Previous curve restore failed; fixed-duty state restored and backup retained. " + error)
        raise RuntimeError("Previous curve restore failed and fixed-duty rollback could not be verified; backup retained. " + error + "; " + rollback_error)

    backups.pop(key, None)
    try:
        save_manual_backups(backups)
    except OSError as exc:
        raise RuntimeError("Previous curve restored and verified, but backup cleanup failed; run restore again to clear it: " + str(exc))
    return {
        "ok": True, "action": "restore_previous_curve", "profile": profile, "fan": fan,
        "message": "Previous fan curve restored and verified",
    }


def query_profile(profile):
    profile = canonical_profile(profile)
    code, out, err = run_asusctl(["fan-curve", "--mod-profile", profile])
    if code != 0:
        raise RuntimeError(err or out or f"asusctl exited with {code}")
    curves = parse_ron_curves(out)
    if not curves:
        raise RuntimeError("asusctl returned no parseable fan curves for " + profile)
    return curves


def find_curve(curves, fan):
    fan = canonical_fan(fan)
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
    try:
        manual_backups = manual_backup_list()
        manual_backup_error = None
    except RuntimeError as exc:
        manual_backups = []
        manual_backup_error = str(exc)
    return {
        "ok": True, "action": "probe",
        "manualBackups": manual_backups,
        "manualBackupError": manual_backup_error,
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


@contextmanager
def mutation_lock(runtime_directory):
    """Keep hardware and recovery updates serialized across Oziro windows."""
    parent = Path(runtime_directory)
    if not parent.is_absolute():
        raise RuntimeError("Oziro runtime directory is unavailable")
    info = parent.stat(follow_symlinks=False)
    if not stat.S_ISDIR(info.st_mode) or info.st_uid != os.geteuid() or info.st_mode & 0o077:
        raise RuntimeError("Oziro runtime directory must be private and user-owned")
    flags = os.O_RDWR | os.O_CREAT | os.O_CLOEXEC | os.O_NOFOLLOW | os.O_NONBLOCK
    fd = os.open(parent / "oziro-asus-hardware.lock", flags, 0o600)
    try:
        info = os.fstat(fd)
        if not stat.S_ISREG(info.st_mode) or info.st_uid != os.geteuid() or info.st_mode & 0o077:
            raise RuntimeError("Unsafe ASUS operation lock")
        try:
            fcntl.flock(fd, fcntl.LOCK_EX | fcntl.LOCK_NB)
        except BlockingIOError as exc:
            raise RuntimeError("Another Oziro hardware change is still running") from exc
        yield
    finally:
        os.close(fd)


def require_curve_without_manual_backup(profile, fan):
    if profile + "|" + fan in load_manual_backups():
        raise RuntimeError("Restore the saved curve before editing its settings")


def enable_curve(profile, fan, enabled):
    profile, fan = canonical_profile(profile), canonical_fan(fan)
    return run_asusctl([
        "fan-curve", "--mod-profile", profile,
        "--enable-fan-curve", "true" if enabled else "false",
        "--fan", fan,
    ])


def apply_curve(profile, fan, raw_data):
    require_mutation_context()
    profile, fan = canonical_profile(profile), canonical_fan(fan)
    points = parse_curve_argument(raw_data)
    require_curve_without_manual_backup(profile, fan)
    old = find_curve(query_profile(profile), fan)
    applied, error = write_curve_state(profile, fan, points, old["enabled"])
    if applied:
        return {
            "ok": True, "action": "apply_curve", "profile": profile, "fan": fan,
            "message": "Curve saved and verified; previous enabled state preserved",
        }
    restored, rollback_error = write_curve_state(
        profile, fan, old["points"], old["enabled"]
    )
    if restored:
        raise RuntimeError((error or "Curve apply failed") + "; previous curve restored and verified")
    raise RuntimeError((error or "Curve apply failed") + "; automatic rollback could not be verified: " + rollback_error)


def set_curve_enabled(profile, fan, enabled_text):
    require_mutation_context()
    profile, fan = canonical_profile(profile), canonical_fan(fan)
    if enabled_text not in ("true", "false"):
        raise ValueError("Enabled state must be true or false")
    require_curve_without_manual_backup(profile, fan)
    old = find_curve(query_profile(profile), fan)
    wanted = enabled_text == "true"
    if old["enabled"] == wanted:
        return {
            "ok": True, "action": "enable_curve", "profile": profile, "fan": fan,
            "enabled": wanted, "message": "No change needed",
        }
    code, out, err = enable_curve(profile, fan, wanted)
    if code == 0:
        try:
            new = find_curve(query_profile(profile), fan)
            if new["enabled"] == wanted:
                return {
                    "ok": True, "action": "enable_curve", "profile": profile, "fan": fan,
                    "enabled": wanted, "message": "Curve state saved and verified",
                }
            err = "Read-back did not match requested enabled state"
        except (RuntimeError, ValueError) as exc:
            err = str(exc)
    restored, rollback_error = write_curve_state(
        profile, fan, old["points"], old["enabled"]
    )
    if restored:
        raise RuntimeError((err or out or "Curve enable failed") + "; previous state restored and verified")
    raise RuntimeError((err or out or "Curve enable failed") + "; previous state rollback could not be verified: " + rollback_error)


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
    global run_asusctl, query_profile, enable_curve, require_mutation_context, manual_backup_path
    # Current asusctl RON output uses tuples for pwm/temp, not square brackets.
    ron = """Fan curves for Balanced

[
    (
        fan: CPU,
        pwm: (5, 22, 38, 45, 56, 63, 81, 94),
        temp: (45, 49, 54, 68, 74, 79, 84, 89),
        enabled: false,
    ),
    (
        fan: GPU,
        pwm: (5, 20, 38, 43, 56, 66, 84, 112),
        temp: (40, 42, 43, 60, 65, 69, 74, 78),
        enabled: true,
    ),
]"""
    parsed = parse_ron_curves(ron)
    legacy = parse_ron_curves(
        "(fan: CPU, pwm: [5, 22, 38, 45, 56, 63, 81, 94], "
        "temp: [45, 49, 54, 68, 74, 79, 84, 89], enabled: false)"
    )
    performance = parse_ron_curves(
        "(fan: GPU, pwm: (25, 43, 66, 84, 112, 127, 173, 201), "
        "temp: (20, 39, 45, 50, 55, 60, 70, 76), enabled: false)"
    )
    good = [{"temp": 40 + i * 5, "pwm": i * 20} for i in range(8)]
    checks = [
        len(parsed) == 2,
        parsed[0]["fan"] == "CPU" and parsed[0]["points"][0] == {"temp": 45, "pwm": 5},
        parsed[0]["points"][-1] == {"temp": 89, "pwm": 94},
        parsed[1]["fan"] == "GPU" and parsed[1]["enabled"] is True,
        parsed[1]["points"][-1] == {"temp": 78, "pwm": 112},
        len(legacy) == 1 and legacy[0]["fan"] == "CPU",
        len(performance) == 1 and performance[0]["points"][-1] == {"temp": 76, "pwm": 201},
        len(parse_ron_curves("(fan: CPU, pwm: (1, 2), temp: (3, 4), enabled: false)")) == 0,
        validate_points(good) == good,
        len(parse_curve_argument(serialize_points(good))) == 8,
        canonical_profile("quiet") == "Quiet",
        canonical_profile("BALANCED") == "Balanced",
        canonical_fan("CPU") == "cpu",
        canonical_fan("Gpu") == "gpu",
        manual_duty_points(good, 80)[0]["pwm"] == round(80 * 255 / 100),
        manual_duty_points(good, 100)[0]["pwm"] == 255,
        all(point["pwm"] == round(80 * 255 / 100) for point in manual_duty_points(good, 80)),
        manual_duty_points(good, 80)[-1]["temp"] == good[-1]["temp"],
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
    try:
        manual_duty_points(good, 79)
        checks.append(False)
    except ValueError:
        checks.append(True)
    checks.extend([
        serialize_points(good).count(",") == 7,
        parse_battery_limit("Current battery charge limit: 80%") == 80,
        parse_battery_limit("unsupported") is None,
        serialize_points([{"temp": 109, "pwm": 100}] * 8, max_temp=255).startswith("109c:100"),
    ])

    # Exercise fixed-duty apply/restore and rollback paths against an in-memory fake asusd.
    saved = {
        "run_asusctl": run_asusctl,
        "query_profile": query_profile,
        "enable_curve": enable_curve,
        "require_mutation_context": require_mutation_context,
        "manual_backup_path": manual_backup_path,
    }
    try:
        with tempfile.TemporaryDirectory() as directory:
            original_points = [{"temp": 40 + i * 5, "pwm": 10 + i * 20} for i in range(8)]
            state = {"points": [dict(p) for p in original_points], "enabled": False}
            failures = {"write": 0, "enable_true": 0, "enable_false": 0}

            def fake_query(profile):
                return [{"fan": "CPU", "enabled": state["enabled"],
                         "points": [dict(p) for p in state["points"]]}]

            def fake_run(args, timeout=TIMEOUT):
                if args and args[0] == "fan-curve" and "--data" in args:
                    points = parse_curve_argument(args[args.index("--data") + 1])
                    state["points"] = [dict(p) for p in points]
                    if failures["write"]:
                        failures["write"] -= 1
                        return 1, "", "simulated partial write"
                return 0, "", ""

            def fake_enable(profile, fan, enabled):
                key = "enable_true" if enabled else "enable_false"
                if failures[key]:
                    failures[key] -= 1
                    return 1, "", "simulated enable failure"
                state["enabled"] = enabled
                return 0, "", ""

            run_asusctl = fake_run
            query_profile = fake_query
            enable_curve = fake_enable
            require_mutation_context = lambda: None
            manual_backup_path = lambda: Path(directory) / "fan-curve-backups.json"

            applied = set_manual_duty("quiet", "CPU", "80")
            fixed_state = {
                "points": [dict(p) for p in state["points"]],
                "enabled": state["enabled"],
            }
            checks.append(
                applied["ok"] and state["enabled"]
                and len({p["pwm"] for p in state["points"]}) == 1
                and len(load_manual_backups()) == 1
            )
            restored = restore_previous_curve("QUIET", "cpu")
            checks.append(
                restored["ok"] and state["points"] == original_points
                and state["enabled"] is False and not load_manual_backups()
            )

            failures["write"] = 1
            try:
                apply_curve("Balanced", "CPU", serialize_points(good))
                checks.append(False)
            except RuntimeError as exc:
                checks.append("restored and verified" in str(exc)
                              and state["points"] == original_points
                              and state["enabled"] is False)

            failures["enable_true"] = 1
            try:
                set_manual_duty("Balanced", "cpu", "80")
                checks.append(False)
            except RuntimeError as exc:
                checks.append("restored and verified" in str(exc)
                              and state["points"] == original_points
                              and state["enabled"] is False
                              and not load_manual_backups())

            set_manual_duty("Balanced", "cpu", "80")
            fixed_state = {"points": [dict(p) for p in state["points"]], "enabled": state["enabled"]}
            failures["enable_false"] = 1
            try:
                restore_previous_curve("Balanced", "CPU")
                checks.append(False)
            except RuntimeError as exc:
                checks.append("fixed-duty state restored" in str(exc)
                              and state["points"] == fixed_state["points"]
                              and state["enabled"] is True
                              and len(load_manual_backups()) == 1)
            final_restore = restore_previous_curve("Balanced", "CPU")
            checks.append(
                final_restore["ok"] and state["points"] == original_points
                and state["enabled"] is False and not load_manual_backups()
            )
    except Exception:
        checks.append(False)
    finally:
        run_asusctl = saved["run_asusctl"]
        query_profile = saved["query_profile"]
        enable_curve = saved["enable_curve"]
        require_mutation_context = saved["require_mutation_context"]
        manual_backup_path = saved["manual_backup_path"]

    return emit({"passed": sum(checks), "total": len(checks)}, 0 if all(checks) else 1)


def main(argv):
    if argv == ["--self-test"]:
        return self_test()
    if argv == ["probe"]:
        return emit(probe())
    handlers = {
        "apply-curve": (apply_curve, 3), "enable-curve": (set_curve_enabled, 3),
        "set-manual-duty": (set_manual_duty, 3), "restore-previous-curve": (restore_previous_curve, 2),
        "set-battery-limit": (set_battery_limit, 1),
    }
    handler = handlers.get(argv[0]) if argv else None
    if handler is None or len(argv) - 1 != handler[1]:
        return emit({"ok": False, "error": "Usage: probe | apply-curve PROFILE FAN DATA | enable-curve PROFILE FAN true|false | set-manual-duty PROFILE FAN 80..100 | restore-previous-curve PROFILE FAN | set-battery-limit 20..100"}, 2)
    try:
        require_mutation_context()
        with mutation_lock(os.environ.get("XDG_RUNTIME_DIR", "")):
            result = handler[0](*argv[1:])
        return emit(result)
    except (ValueError, PermissionError, RuntimeError, OSError) as exc:
        return emit({"ok": False, "error": str(exc)}, 1)


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
