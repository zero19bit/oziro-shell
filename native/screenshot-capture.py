#!/usr/bin/env python3
"""Use Wayland capture tools and keep previews in a private runtime directory."""

import json
import os
from pathlib import Path
import re
import shutil
import stat
import struct
import subprocess
import sys
import tempfile
import time
from urllib.parse import unquote, urlsplit


PNG_LIMIT = 64 * 1024 * 1024


def runtime():
    root = Path(os.environ.get("XDG_RUNTIME_DIR", ""))
    if not root.is_absolute() or os.geteuid() == 0:
        raise ValueError("A private unprivileged Wayland runtime is required")
    info = root.lstat()
    if not stat.S_ISDIR(info.st_mode) or info.st_uid != os.geteuid() or info.st_mode & 0o077:
        raise ValueError("The Wayland runtime directory is not private")
    return root


def preview_path(root, value):
    directory = Path(value)
    if directory.parent != root or not re.fullmatch(r"oziro-capture-[a-zA-Z0-9_]{8}", directory.name):
        raise ValueError("Invalid screenshot preview")
    info = directory.lstat()
    if not stat.S_ISDIR(info.st_mode) or info.st_uid != os.geteuid() or info.st_mode & 0o077:
        raise ValueError("Unsafe screenshot preview")
    return directory / "capture.png"


def dimensions(file):
    info = file.lstat()
    if not stat.S_ISREG(info.st_mode) or info.st_size < 33 or info.st_size > PNG_LIMIT:
        raise ValueError("Screenshot is empty or exceeds the preview limit")
    with file.open("rb") as stream:
        header = stream.read(24)
        stream.seek(-12, os.SEEK_END)
        footer = stream.read(12)
    if header[:16] != b"\x89PNG\r\n\x1a\n\x00\x00\x00\x0dIHDR":
        raise ValueError("Screenshot tool did not produce a PNG")
    if footer != b"\x00\x00\x00\x00IEND\xaeB\x60\x82":
        raise ValueError("Screenshot tool did not finish writing the PNG")
    width, height = struct.unpack(">2I", header[16:24])
    if not (width and height and width * height <= 40_000_000):
        raise ValueError("Screenshot dimensions exceed the preview limit")
    return width, height


def run(command, seconds):
    return subprocess.run(command, stdin=subprocess.DEVNULL, capture_output=True,
                          text=True, timeout=seconds, check=False)


def capture_arguments(mode, selection, destination):
    if mode == "window" and re.fullmatch(r"[1-9][0-9]{0,15}", selection) and int(selection) <= 2**53 - 1:
        return ["niri", "msg", "action", "screenshot-window", "--id", selection,
                "--write-to-disk", "true", "--path", str(destination)]
    if mode == "screen":
        if selection and not re.fullmatch(r"[a-zA-Z0-9_.-]{1,60}", selection):
            raise ValueError("Invalid output identifier")
        return ["grim", *([] if not selection else ["-o", selection]), str(destination)]
    if mode == "region" and not selection:
        region = run(["slurp"], 30)
        if region.returncode != 0:
            raise ValueError("Region capture cancelled")
        geometry = region.stdout.strip()
        if not re.fullmatch(r"-?\d{1,6},-?\d{1,6} [1-9]\d{0,4}x[1-9]\d{0,4}", geometry):
            raise ValueError("Invalid selected region")
        return ["grim", "-g", geometry, str(destination)]
    raise ValueError("Unsupported screenshot request")


def discard(path):
    path.unlink(missing_ok=True)
    path.parent.rmdir()


def capture(root, mode, selection):
    directory = Path(tempfile.mkdtemp(prefix="oziro-capture-", dir=root))
    path = directory / "capture.png"
    keep = False
    try:
        result = run(capture_arguments(mode, selection, path), 5)
        if result.returncode:
            raise ValueError("Capture tool failed in this Wayland session")
        for _ in range(50):
            if path.exists():
                try:
                    width, height = dimensions(path)
                    keep = True
                    return {"directory": str(directory), "image": path.as_uri(), "width": width, "height": height}
                except ValueError:
                    pass
            time.sleep(0.1)
        raise ValueError("The capture tool did not produce a complete screenshot")
    finally:
        if not keep:
            discard(path)


def save(source, selected_url):
    url = urlsplit(selected_url)
    destination = Path(unquote(url.path))
    if (url.scheme != "file" or url.netloc or url.query or url.fragment or not destination.is_absolute()
            or destination.suffix.lower() != ".png"):
        raise ValueError("Choose a local .png file")
    dimensions(source)
    fd, temporary = tempfile.mkstemp(prefix=".oziro-capture-", dir=destination.parent)
    try:
        with os.fdopen(fd, "wb") as target, source.open("rb") as original:
            shutil.copyfileobj(original, target)
            target.flush()
            os.fsync(target.fileno())
        os.link(temporary, destination)
    finally:
        Path(temporary).unlink(missing_ok=True)
    return {"saved": True}


def main(argv):
    try:
        action, *args = argv
        if action == "capabilities" and not args:
            result = {tool: shutil.which(tool) is not None for tool in ("grim", "slurp", "niri")}
        elif action == "capture" and len(args) == 2:
            result = capture(runtime(), *args)
        elif action == "save" and len(args) == 2:
            result = save(preview_path(runtime(), args[0]), args[1])
        elif action == "discard" and len(args) == 1:
            discard(preview_path(runtime(), args[0]))
            result = {}
        else:
            raise ValueError("Invalid screenshot action")
    except FileExistsError:
        result = {"error": "Choose a new filename to keep the existing file"}
    except subprocess.TimeoutExpired:
        result = {"error": "Screenshot operation timed out"}
    except (OSError, ValueError) as exc:
        result = {"error": str(exc)}
    print(json.dumps(result, ensure_ascii=True, separators=(",", ":")))
    return int("error" in result)


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
