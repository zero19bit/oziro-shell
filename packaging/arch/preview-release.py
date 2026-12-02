#!/usr/bin/env python3
"""Verify, stage, activate and roll back unprivileged native preview copies."""

import argparse
from contextlib import contextmanager
import fcntl
import json
import os
from pathlib import Path
import re
import shutil
import stat
import subprocess
import tempfile


ORIGIN = "https://github.com/zero19bit/oziro-shell.git"
CHANNEL_REFS = {"preview": "refs/heads/festival-full", "stable": "refs/tags/oziro-native-stable"}
REPOSITORY = Path(__file__).resolve().parents[2]
COMMIT = re.compile(r"[0-9a-f]{40}")
FILENAME = re.compile(r"[A-Za-z0-9][A-Za-z0-9_.-]*")


def git(*args):
    return subprocess.check_output(
        ["git", "-C", str(REPOSITORY), *args], stderr=subprocess.PIPE,
        env={**os.environ, "GIT_TERMINAL_PROMPT": "0"}, timeout=30
    )


def runtime_manifest(text):
    matches = [
        re.search(r"^oziro_runtime_files=\(([^)]*)\)$", text, re.MULTILINE),
        re.search(r"^oziro_user_tools=\(([^)]*)\)$", text, re.MULTILINE),
    ]
    if not all(matches):
        raise ValueError("The commit lacks the native preview manifest")
    files = [name for match in matches for name in match[1].split()]
    if (len(files) != len(set(files)) or "shell.qml" not in files
            or any(not FILENAME.fullmatch(name) for name in files)):
        raise ValueError("The native preview manifest is invalid")
    return files


def directory(path):
    path.mkdir(mode=0o700, parents=True, exist_ok=True)
    info = path.lstat()
    if not stat.S_ISDIR(info.st_mode) or info.st_uid != os.geteuid() or info.st_mode & 0o077:
        raise ValueError(f"{path} must be a private user-owned directory")
    return path


def store():
    if os.geteuid() == 0:
        raise ValueError("Run as your desktop user")
    data = Path(os.environ.get("XDG_DATA_HOME", str(Path.home() / ".local/share")))
    if not data.is_absolute():
        raise ValueError("XDG_DATA_HOME must be absolute")
    return directory(data / "oziro-native-releases")


@contextmanager
def locked(root):
    fd = os.open(root / "lock", os.O_CREAT | os.O_WRONLY | os.O_NOFOLLOW | os.O_NONBLOCK, 0o600)
    try:
        info = os.fstat(fd)
        if not stat.S_ISREG(info.st_mode) or info.st_uid != os.geteuid() or info.st_mode & 0o077:
            raise ValueError("Unsafe preview store lock")
        fcntl.flock(fd, fcntl.LOCK_EX)
        yield
    finally:
        os.close(fd)


def read_selection(root):
    path = root / "selection.json"
    if path.is_symlink() or (path.exists() and (not path.is_file() or path.stat().st_size > 512)):
        raise ValueError("Unsafe preview selection data")
    state = json.loads(path.read_text(encoding="utf-8")) if path.exists() else {}
    if not isinstance(state, dict) or any(
        key not in {"active", "previous"} or not isinstance(value, str) or not COMMIT.fullmatch(value)
        for key, value in state.items()
    ):
        raise ValueError("Invalid preview selection data")
    return state


def write_selection(root, state):
    fd, temporary = tempfile.mkstemp(prefix=".selection-", dir=root)
    try:
        with os.fdopen(fd, "w", encoding="utf-8") as file:
            json.dump(state, file, separators=(",", ":"))
            file.flush()
            os.fsync(file.fileno())
        os.replace(temporary, root / "selection.json")
        directory_fd = os.open(root, os.O_RDONLY | os.O_DIRECTORY)
        try:
            os.fsync(directory_fd)
        finally:
            os.close(directory_fd)
    finally:
        Path(temporary).unlink(missing_ok=True)


def verified_path(root, commit):
    if not COMMIT.fullmatch(commit):
        raise ValueError("Specify the full expected commit SHA")
    path = root / commit
    marker = path / ".source-commit"
    if (not path.is_dir() or path.is_symlink() or marker.is_symlink() or not marker.is_file()
            or marker.read_text(encoding="ascii").strip() != commit
            or not (path / "shell.qml").is_file() or (path / "shell.qml").is_symlink()):
        raise ValueError("Stage that commit first")
    manifest = path / "runtime-files.sh"
    if manifest.is_symlink() or not manifest.is_file():
        raise ValueError("The staged preview has no verified manifest")
    if any((path / name).is_symlink() or not (path / name).is_file()
           for name in runtime_manifest(manifest.read_text(encoding="utf-8"))):
        raise ValueError("The staged preview is incomplete")
    return path


def write_file(path, data):
    with path.open("wb") as file:
        file.write(data)
        file.flush()
        os.fsync(file.fileno())


def stage(root, commit, require_signature):
    if not COMMIT.fullmatch(commit) or git("rev-parse", "--verify", commit + "^{commit}").decode().strip() != commit:
        raise ValueError("Specify the full expected commit SHA from a fetched revision")
    if require_signature:
        git("verify-commit", commit)
    files = runtime_manifest(git("show", commit + ":native/runtime-files.sh").decode())
    with locked(root):
        if (root / commit).exists():
            return verified_path(root, commit)
        staging = Path(tempfile.mkdtemp(prefix=".preview-", dir=root))
        try:
            for name in files:
                # Git's path lookup and this manifest both select tracked files
                # individually. No archive entry can escape the staging directory.
                mode = git("ls-tree", commit, "--", "native/" + name).split(b" ", 1)[0]
                if mode not in (b"100644", b"100755"):
                    raise ValueError(f"Unsafe runtime file {name}")
                write_file(staging / name, git("show", commit + ":native/" + name))
            write_file(staging / ".source-commit", (commit + "\n").encode("ascii"))
            staging.rename(root / commit)
        finally:
            if staging.exists():
                shutil.rmtree(staging)
    return verified_path(root, commit)


def activate(root, commit=None):
    with locked(root):
        state = read_selection(root)
        target = commit or state.get("previous")
        if not target:
            raise ValueError("There is no previously activated preview")
        path = verified_path(root, target)
        if target != state.get("active"):
            new = {"active": target}
            if state.get("active"):
                new["previous"] = state["active"]
            write_selection(root, new)
        return path


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    commands = parser.add_subparsers(dest="action", required=True)
    check = commands.add_parser("check")
    check.add_argument("channel", choices=CHANNEL_REFS)
    staging = commands.add_parser("stage")
    staging.add_argument("commit")
    staging.add_argument("--require-signature", action="store_true")
    commands.add_parser("activate").add_argument("commit")
    commands.add_parser("rollback")
    commands.add_parser("current")
    args = parser.parse_args()
    try:
        if args.action == "check":
            ref = CHANNEL_REFS[args.channel]
            result = {}
            for entry in git("ls-remote", ORIGIN, ref, ref + "^{}").decode().splitlines():
                commit, name = entry.split("\t", 1)
                result[name] = commit
            value = result.get(ref + "^{}", result.get(ref, ""))
            if not COMMIT.fullmatch(value):
                raise ValueError(f"No {args.channel} release is published")
            print(value)
            return
        root = store()
        if args.action == "stage":
            path = stage(root, args.commit, args.require_signature)
        elif args.action == "activate":
            path = activate(root, args.commit)
        elif args.action == "rollback":
            path = activate(root)
        else:
            active = read_selection(root).get("active")
            if not active:
                raise ValueError("No preview is active")
            path = verified_path(root, active)
        print(path)
    except (ValueError, OSError, subprocess.SubprocessError) as exc:
        parser.exit(1, f"Oziro preview: {exc}\n")


if __name__ == "__main__":
    main()
