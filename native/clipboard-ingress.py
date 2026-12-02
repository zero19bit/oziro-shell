#!/usr/bin/env python3
"""Pass bounded, non-sensitive Wayland clipboard text to the opted-in session."""

import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys

MAX_BYTES = 4096
SECRET = re.compile(
    r"-----BEGIN [A-Z ]*PRIVATE KEY-----|"
    r"\b(?:gh[pousr]_[A-Za-z0-9_]{20,}|github_pat_[A-Za-z0-9_]{24,}|"
    r"Bearer[ \t]+[A-Za-z0-9._+/=-]{18,})",
    re.IGNORECASE,
)


def sanitize(state, stream):
    if state != "data":
        return None
    data = stream.read(MAX_BYTES + 1)
    if len(data) > MAX_BYTES or b"\0" in data:
        return None
    try:
        text = data.decode("utf-8")
    except UnicodeError:
        return None
    return text if text.strip() and not SECRET.search(text) else None


def watch():
    binary = shutil.which("wl-paste")
    if not binary:
        return 2
    try:
        result = subprocess.run([binary, "--version"], capture_output=True, text=True, timeout=3, check=False)
    except (OSError, subprocess.TimeoutExpired):
        return 2
    match = re.search(r"\b([0-9]+)\.([0-9]+)\.[0-9]+\b", result.stdout)
    if result.returncode or not match or tuple(map(int, match.groups())) < (2, 3):
        return 2
    command = [binary, "--type", "text", "--watch", sys.executable, "-I", str(Path(__file__).resolve()), "read"]
    os.execv(binary, command)


def main(argv):
    if argv == ["watch"]:
        return watch()
    if argv == ["read"]:
        text = sanitize(os.environ.get("CLIPBOARD_STATE"), sys.stdin.buffer)
        if text is not None:
            print(json.dumps({"text": text}, ensure_ascii=True, separators=(",", ":")), flush=True)
        return 0
    return 2


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
