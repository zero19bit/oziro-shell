#!/usr/bin/env python3
"""Own only the generated Oziro Niri input include."""

import json
import os
from pathlib import Path
import stat
import subprocess
import sys
import tempfile


HEADER = "// Oziro input profile v1 "
DEFAULTS = {"tap": True, "natural": True, "dwt": True, "mouseSpeed": 0.0, "touchpadSpeed": 0.0,
            "repeatDelay": 600, "repeatRate": 25, "layout": ""}
LAYOUTS = ("", "us", "ir", "us,ir", "de")


def validated(config):
    if not isinstance(config, dict) or set(config) != set(DEFAULTS):
        raise ValueError("Invalid input profile")
    for key in ("tap", "natural", "dwt"):
        if type(config[key]) is not bool:
            raise ValueError("Input switches must be boolean")
    for key in ("mouseSpeed", "touchpadSpeed"):
        if type(config[key]) not in (int, float) or not -1 <= config[key] <= 1:
            raise ValueError("Pointer speed must be from -1 to 1")
    for key, low, high in (("repeatDelay", 100, 1500), ("repeatRate", 5, 65)):
        if type(config[key]) is not int or not low <= config[key] <= high:
            raise ValueError("Keyboard repeat is out of range")
    if config["layout"] not in LAYOUTS:
        raise ValueError("Choose a supported keyboard layout")
    return config


def render(config):
    config = validated(config)
    lines = [HEADER + json.dumps(config, sort_keys=True, separators=(",", ":")), "input {", "    keyboard {"]
    if config["layout"]:
        lines += ["        xkb {", f'            layout "{config["layout"]}"']
        if config["layout"] == "us,ir":
            lines.append('            options "grp:alt_shift_toggle"')
        lines.append("        }")
    lines += [f'        repeat-delay {config["repeatDelay"]}', f'        repeat-rate {config["repeatRate"]}', "    }",
              "    mouse {", f'        accel-speed {config["mouseSpeed"]:.2f}', "    }", "    touchpad {"]
    lines.extend("        " + token for flag, token in (("tap", "tap"), ("natural", "natural-scroll"), ("dwt", "dwt"))
                 if config[flag])
    lines += [f'        accel-speed {config["touchpadSpeed"]:.2f}', '        tap-button-map "left-right-middle"', "    }", "}"]
    return "\n".join(lines) + "\n"


def require_login(init=False):
    if (os.geteuid() == 0 or os.environ.get("OZIRO_NESTED_PREVIEW") == "1"
            or os.environ.get("OZIRO_LOGIN_SESSION") != "1" or (not init and not os.environ.get("NIRI_SOCKET"))):
        raise PermissionError("Input changes require the independent Oziro session")


def path_for_input():
    # This corresponds to the literal include in session-candidate.kdl.
    directory = Path.home() / ".config/oziro"
    if directory.is_symlink() or (directory.exists() and not directory.is_dir()):
        raise PermissionError("Unsafe Oziro input configuration directory")
    return directory / "input.kdl"


def read(path):
    if path.is_symlink():
        raise PermissionError("The Oziro input include is a symlink")
    if not path.exists():
        return DEFAULTS, True
    info = path.stat()
    if not stat.S_ISREG(info.st_mode) or info.st_uid != os.geteuid() or info.st_size > 8192:
        raise PermissionError("Unsafe Oziro input include")
    text = path.read_text(encoding="utf-8")
    if text.startswith(HEADER):
        profile = json.loads(text.splitlines()[0][len(HEADER):])
        if render(profile) == text:
            return profile, True
    return DEFAULTS, False


def publish(path, profile, create=False):
    content = render(profile)
    path.parent.mkdir(mode=0o700, parents=True, exist_ok=True)
    fd, temporary = tempfile.mkstemp(prefix=".oziro-input-", suffix=".kdl", dir=path.parent)
    try:
        with os.fdopen(fd, "w", encoding="utf-8") as file:
            file.write(content)
            file.flush()
            os.fsync(file.fileno())
        result = subprocess.run(["niri", "validate", "--config", temporary], stdin=subprocess.DEVNULL,
                                capture_output=True, timeout=8, check=False)
        if result.returncode:
            raise ValueError("Niri rejected the input profile")
        # A first login may race another process creating its own settings.
        if create:
            try:
                os.link(temporary, path)
            except FileExistsError:
                pass
        else:
            if not read(path)[1]:
                raise PermissionError("This input include has been edited outside Oziro")
            os.replace(temporary, path)
    finally:
        Path(temporary).unlink(missing_ok=True)


def main(argv):
    try:
        if argv == ["status"] and os.environ.get("OZIRO_NESTED_PREVIEW") == "1":
            print(json.dumps({"profile": DEFAULTS, "defaults": DEFAULTS, "managed": True, "canChange": False}))
            return 0
        path = path_for_input()
        if argv == ["initialize"]:
            require_login(init=True)
            if not path.exists() and not path.is_symlink():
                publish(path, DEFAULTS, create=True)
        elif len(argv) == 2 and argv[0] == "save":
            require_login()
            if len(argv[1]) > 4096:
                raise ValueError("Input profile is too large")
            profile = json.loads(argv[1])
            publish(path, profile)
        elif argv != ["status"]:
            raise ValueError("Unsupported input request")
        profile, managed = read(path)
        ready = os.environ.get("OZIRO_LOGIN_SESSION") == "1" and os.environ.get("OZIRO_NESTED_PREVIEW") != "1"
        result = {"profile": profile, "defaults": DEFAULTS, "managed": managed, "canChange": managed and ready}
    except (OSError, ValueError, subprocess.TimeoutExpired) as exc:
        result = {"error": str(exc)}
    print(json.dumps(result, ensure_ascii=True, separators=(",", ":")))
    return int("error" in result)


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
