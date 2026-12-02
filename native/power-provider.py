#!/usr/bin/env python3
"""Read power policies through their owners and gate explicit PPD requests."""

import json
import os
from pathlib import Path
import re
import subprocess
import sys


PPD_APIS = (
    ("org.freedesktop.UPower.PowerProfiles", "/org/freedesktop/UPower/PowerProfiles"),
    ("net.hadess.PowerProfiles", "/net/hadess/PowerProfiles"),
)
ASUS_SERVICE = "xyz.ljones.Asusd"
ASUS_INTERFACE = "xyz.ljones.Platform"
PROFILE_IDS = ("power-saver", "balanced", "performance")
ASUS_PROFILES = ("Balanced", "Performance", "Quiet", "Low power", "Custom")


def bus_call(*args, interactive=False):
    seconds = 12 if interactive else 2
    try:
        result = subprocess.run(
            ["busctl", "--system", "--auto-start=no", "--json=short", f"--timeout={seconds}s",
             f"--allow-interactive-authorization={'yes' if interactive else 'no'}", "call", *args],
            stdin=subprocess.DEVNULL, capture_output=True, encoding="utf-8", errors="replace",
            timeout=seconds + 1, check=False,
        )
        if result.returncode == 0:
            return json.loads(result.stdout)["data"] if result.stdout else []
    except (OSError, ValueError, TypeError, KeyError, subprocess.TimeoutExpired):
        pass
    return None


def bus_names():
    response = bus_call("org.freedesktop.DBus", "/org/freedesktop/DBus", "org.freedesktop.DBus", "ListNames")
    if isinstance(response, list) and len(response) == 1 and isinstance(response[0], list):
        return {name for name in response[0] if isinstance(name, str)}
    return None


def properties(service, path, interface):
    response = bus_call(service, path, "org.freedesktop.DBus.Properties", "GetAll", "s", interface)
    if isinstance(response, list) and len(response) == 1 and isinstance(response[0], dict):
        return response[0]
    return {}


def variant(table, key, signature):
    value = table.get(key)
    if isinstance(value, dict) and value.get("type") == signature:
        return value.get("data")
    return None


def token(value):
    return value if isinstance(value, str) and re.fullmatch(r"[a-zA-Z0-9_-]{1,48}", value) else None


def read_token(path):
    try:
        return token(path.read_text(encoding="ascii").strip())
    except (OSError, UnicodeError):
        return None


def ppd_state(api):
    service, path = api
    data = properties(service, path, service)
    active = variant(data, "ActiveProfile", "s")
    profiles = variant(data, "Profiles", "aa{sv}")
    choices = {}
    if isinstance(profiles, list):
        for profile in profiles:
            if not isinstance(profile, dict):
                continue
            name = variant(profile, "Profile", "s")
            if name in PROFILE_IDS:
                choices[name] = (
                    token(variant(profile, "PlatformDriver", "s"))
                    or token(variant(profile, "Driver", "s"))
                )
    return {
        "service": service,
        "profile": active if active in PROFILE_IDS else None,
        "platformDriver": choices.get(active) if isinstance(active, str) else None,
        "profiles": [profile for profile in PROFILE_IDS if profile in choices],
    }


def asus_state():
    data = properties(ASUS_SERVICE, "/xyz/ljones", ASUS_INTERFACE)
    fields = {"profile": "PlatformProfile", "acProfile": "PlatformProfileOnAc",
              "batteryProfile": "PlatformProfileOnBattery"}
    state = {}
    for key, name in fields.items():
        number = variant(data, name, "u")
        state[key] = ASUS_PROFILES[number] if type(number) is int and 0 <= number < len(ASUS_PROFILES) else None
    return state


def kernel_state(sysfs):
    kernel = read_token(sysfs / "firmware/acpi/platform_profile")
    epp = {}
    for path in sorted((sysfs / "devices/system/cpu/cpufreq").glob("policy[0-9]*/energy_performance_preference"))[:256]:
        value = read_token(path)
        if value:
            epp[value] = epp.get(value, 0) + 1
    charge_limits = {}
    for path in sorted((sysfs / "class/power_supply").glob("*/charge_control_end_threshold"))[:16]:
        value = read_token(path)
        name = token(path.parent.name)
        if name and value and value.isdecimal() and 0 <= int(value) <= 100:
            charge_limits[name] = int(value)
    return {"platformProfile": kernel, "cpuEpp": epp, "chargeLimits": charge_limits}


def snapshot(sysfs=Path("/sys")):
    names = bus_names()
    running = names if names is not None else set()
    api = next((api for api in PPD_APIS if api[0] in running), None)
    ppd = ppd_state(api) if api else None
    asus = asus_state() if ASUS_SERVICE in running else None
    if names is None:
        policy = "bus-unavailable"
    elif ppd is not None and asus is not None:
        policy = "conflict"
    elif ppd is not None and ppd["profile"] and ppd["profiles"]:
        policy = "ppd"
    elif asus is not None:
        policy = "asus-read-only"
    else:
        policy = "unavailable"
    return {
        "ppd": ppd, "asus": asus, "kernel": kernel_state(sysfs), "policy": policy,
        "allowedProfiles": ppd["profiles"] if policy == "ppd" else [],
    }


def set_profile(profile):
    if profile not in PROFILE_IDS:
        return {"error": "Unsupported power profile"}
    if os.geteuid() == 0 or os.environ.get("OZIRO_NESTED_PREVIEW") == "1":
        return {"error": "Profile changes require an unprivileged desktop session"}
    state = snapshot()
    if profile not in state["allowedProfiles"]:
        return {**state, "error": "The current provider policy blocks this profile change"}
    ppd = state["ppd"]
    if ppd["profile"] == profile:
        return state
    service, path = next(api for api in PPD_APIS if api[0] == ppd["service"])
    owner = bus_call("org.freedesktop.DBus", "/org/freedesktop/DBus", "org.freedesktop.DBus",
                     "GetNameOwner", "s", service)
    if (not isinstance(owner, list) or len(owner) != 1
            or not isinstance(owner[0], str) or not re.fullmatch(r":[0-9]+\.[0-9]+", owner[0])):
        return {**state, "error": "The power profile provider disappeared"}
    result = bus_call(owner[0], path, "org.freedesktop.DBus.Properties", "Set", "ssv", service,
                      "ActiveProfile", "s", profile, interactive=True)
    updated = snapshot()
    if result is None:
        return {**updated, "error": "The power profile provider rejected or timed out on the request"}
    if updated["policy"] != "ppd" or updated["ppd"]["profile"] != profile:
        return {**updated, "error": "The selected profile could not be verified"}
    return updated


def main(argv):
    if argv == ["status"]:
        state = snapshot()
    elif len(argv) == 2 and argv[0] == "set":
        state = set_profile(argv[1])
    else:
        print("Usage: power-provider.py status | set PROFILE", file=sys.stderr)
        return 2
    print(json.dumps(state, separators=(",", ":")))
    return int("error" in state)


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
