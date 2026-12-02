#!/usr/bin/env python3
"""Temporary Niri output settings with a session-local automatic rollback."""

from contextlib import contextmanager
import fcntl
import json
import os
from pathlib import Path
import re
import secrets
import stat
import subprocess
import sys
import tempfile
import time


TRIAL_SECONDS = 20
SCALES = ("1", "1.25", "1.5", "1.75", "2", "2.5", "3")
ROTATIONS = {"Normal": "normal", "90": "90", "180": "180", "270": "270",
             "Flipped": "flipped", "Flipped90": "flipped-90", "Flipped180": "flipped-180", "Flipped270": "flipped-270"}
NAME = re.compile(r"[a-zA-Z0-9][a-zA-Z0-9_.-]{0,59}")


def niri(*args):
    result = subprocess.run(["niri", "msg", *args], stdin=subprocess.DEVNULL,
                            capture_output=True, encoding="utf-8", timeout=3, check=False)
    if result.returncode:
        raise ValueError("Niri rejected or could not read the display configuration")
    return result.stdout


def current_outputs():
    outputs = json.loads(niri("--json", "outputs"))
    if not isinstance(outputs, dict):
        raise ValueError("Niri did not report its outputs")
    return {name: output for name, output in outputs.items()
            if NAME.fullmatch(name) and isinstance(output, dict) and isinstance(output.get("logical"), dict)}


def mode_id(mode):
    refresh = mode["refresh_rate"]
    return f"{mode['width']}x{mode['height']}@{refresh // 1000}.{refresh % 1000:03d}"


def field_value(output, field):
    logical = output["logical"]
    if field == "mode":
        index = output["current_mode"]
        if type(index) is not int or not 0 <= index < len(output["modes"]) or output.get("is_custom_mode"):
            raise ValueError("The previous mode cannot be restored by a standard Niri mode")
        return mode_id(output["modes"][index])
    if field == "scale":
        return format(logical["scale"], ".6g")
    if field == "transform":
        return ROTATIONS[logical["transform"]]
    if field == "position":
        return f"{logical['x']},{logical['y']}"
    raise ValueError("Unsupported display setting")


def validate_request(output, field, value):
    if field == "mode" and value in [mode_id(mode) for mode in output["modes"]]:
        return value
    if field == "scale" and value in SCALES:
        return value
    if field == "transform" and value in ROTATIONS.values():
        return value
    if field == "position" and re.fullmatch(r"-?\d{1,5},-?\d{1,5}", value):
        x, y = map(int, value.split(","))
        if -32768 <= x <= 32768 and -32768 <= y <= 32768:
            return f"{x},{y}"
    raise ValueError("Choose a value supported by the selected output")


def change(name, field, value):
    if field == "position":
        niri("output", name, "position", "set", *value.split(","))
    else:
        niri("output", name, field, value)


def context():
    root = Path(os.environ.get("XDG_RUNTIME_DIR", ""))
    socket = Path(os.environ.get("NIRI_SOCKET", ""))
    if (os.geteuid() == 0 or os.environ.get("OZIRO_NESTED_PREVIEW") == "1"
            or os.environ.get("OZIRO_LOGIN_SESSION") != "1" or not root.is_absolute() or socket.parent != root):
        raise ValueError("Display trials require the independent Oziro session")
    info = root.lstat()
    peer = socket.lstat()
    if (not stat.S_ISDIR(info.st_mode) or info.st_uid != os.geteuid() or info.st_mode & 0o077
            or not stat.S_ISSOCK(peer.st_mode) or peer.st_uid != os.geteuid()):
        raise ValueError("Unsafe display session socket")
    return root, [str(socket), peer.st_dev, peer.st_ino]


@contextmanager
def locked_trial(root, peer):
    lock = root / f"oziro-display-{peer[-1]}.lock"
    fd = os.open(lock, os.O_CREAT | os.O_WRONLY | os.O_NOFOLLOW | os.O_NONBLOCK, 0o600)
    try:
        info = os.fstat(fd)
        if not stat.S_ISREG(info.st_mode) or info.st_uid != os.geteuid():
            raise ValueError("Unsafe display trial lock")
        fcntl.flock(fd, fcntl.LOCK_EX)
        yield root / f"oziro-display-{peer[-1]}.json"
    finally:
        os.close(fd)


def read_trial(path):
    if path.is_symlink():
        raise ValueError("Unsafe display trial state")
    if not path.exists():
        return None
    if not path.is_file() or path.stat().st_size > 2048:
        raise ValueError("Invalid display trial state")
    return json.loads(path.read_text(encoding="utf-8"))


def write_trial(path, state):
    fd, temporary = tempfile.mkstemp(prefix=".oziro-display-", dir=path.parent)
    try:
        with os.fdopen(fd, "w", encoding="utf-8") as stream:
            json.dump(state, stream)
        os.replace(temporary, path)
    finally:
        Path(temporary).unlink(missing_ok=True)


def restore(state):
    output = current_outputs().get(state["output"])
    if not output:
        raise ValueError("The display disconnected before rollback")
    if field_value(output, state["field"]) == state["new"]:
        old = state["old"]
        change(state["output"], state["field"], old)
    else:
        old = state["old"]
        if field_value(output, state["field"]) != old:
            raise ValueError("Another process changed this display setting")
    for _ in range(10):
        output = current_outputs().get(state["output"])
        if output and field_value(output, state["field"]) == old:
            return
        time.sleep(0.1)
    raise ValueError("Niri could not verify the restored display setting")


def apply(output_name, field, value):
    root, peer = context()
    with locked_trial(root, peer) as path:
        previous = read_trial(path)
        if previous and previous.get("peer") == peer:
            raise ValueError("Finish the pending display trial first")
        output = current_outputs().get(output_name)
        if not output:
            raise ValueError("Display disconnected")
        new = validate_request(output, field, value)
        old = field_value(output, field)
        if old == new:
            return {"message": "The selected value is already active"}
        state = {"token": secrets.token_hex(12), "peer": peer, "output": output_name,
                 "field": field, "old": old, "new": new, "deadline": time.monotonic() + TRIAL_SECONDS}
        write_trial(path, state)
        try:
            subprocess.Popen(
                [sys.executable, "-I", str(Path(__file__).resolve()), "watch", state["token"]],
                start_new_session=True, stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL,
            )
        except OSError:
            path.unlink()
            raise
        change(output_name, field, new)
        for _ in range(10):
            output = current_outputs().get(output_name)
            if output and field_value(output, field) == new:
                return {"token": state["token"], "remaining": int(state["deadline"] - time.monotonic())}
            time.sleep(0.1)
        raise ValueError("Niri did not verify that display value. Any applied trial will expire automatically.")


def finish(action, token):
    if not re.fullmatch(r"[a-f0-9]{24}", token):
        raise ValueError("Invalid display trial")
    root, peer = context()
    with locked_trial(root, peer) as path:
        state = read_trial(path)
        if not state or state["token"] != token or state["peer"] != peer:
            return {"message": "No matching display trial is active"}
        delay = state["deadline"] - time.monotonic()
        if action != "watch":
            if action == "undo" or delay <= 0:
                restore(state)
            path.unlink()
            return {"message": "Previous display state restored" if action == "undo" or delay <= 0
                    else "Display setting kept for this Niri session"}
    time.sleep(max(0, delay))
    return finish("undo", token)


def status():
    try:
        root, peer = context()
        writable = True
    except (ValueError, OSError):
        writable = False
    rows = []
    for name, output in current_outputs().items():
        rows.append({"name": name, "logical": output["logical"], "modes": [mode_id(mode) for mode in output["modes"]],
                     "currentMode": output["current_mode"], "standardMode": not output.get("is_custom_mode"),
                     "rotation": ROTATIONS.get(output["logical"].get("transform"))})
    result = {"outputs": rows, "canChange": writable}
    if writable:
        with locked_trial(root, peer) as path:
            trial = read_trial(path)
            if trial and trial["peer"] == peer:
                result.update(token=trial["token"], remaining=max(0, int(trial["deadline"] - time.monotonic())))
    return result


def main(argv):
    try:
        action, *args = argv
        if action == "list" and not args:
            response = status()
        elif action == "apply" and len(args) == 3:
            response = apply(*args)
        elif action in ("keep", "undo", "watch") and len(args) == 1:
            response = finish(action, args[0])
        else:
            raise ValueError("Unknown display action")
    except (ValueError, OSError, KeyError, TypeError, subprocess.TimeoutExpired) as exc:
        response = {"error": str(exc)}
    print(json.dumps(response, separators=(",", ":"), ensure_ascii=True))
    return int("error" in response)


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
