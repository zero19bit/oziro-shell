#!/usr/bin/env python3
"""Use Arch package databases and hand confirmed operations to pacman."""

import json
import os
from pathlib import Path
import re
import subprocess
import sys

PACMAN = "/usr/bin/pacman"
TERMINAL = "/usr/bin/kitty"
SUDO = "/usr/bin/sudo"
NAME = re.compile(r"[a-z0-9][a-z0-9@._+-]{0,127}", re.ASCII)


def available(command):
    return Path(command).is_file() and os.access(command, os.X_OK)


def query(args, empty=False):
    if not available(PACMAN):
        raise ValueError("This host has no Arch package database")
    result = subprocess.run(
        [PACMAN, *args], env={**os.environ, "LC_ALL": "C", "NO_COLOR": "1"},
        stdin=subprocess.DEVNULL, capture_output=True, encoding="utf-8", errors="replace",
        timeout=8, check=False,
    )
    if result.returncode != 0 and not (empty and result.returncode == 1 and not result.stderr.strip()):
        raise ValueError("Pacman could not read its databases")
    return result.stdout


def local_rows(output):
    rows = []
    for line in output.splitlines():
        fields = line.split()
        if len(fields) >= 2 and NAME.fullmatch(fields[0]):
            rows.append({"name": fields[0], "version": " ".join(fields[1:])[:100], "installed": True})
    return rows


def remote_rows(output, installed):
    rows = []
    names = set()
    for line in output.splitlines():
        if line.startswith((" ", "\t")) and rows and not rows[-1]["description"]:
            rows[-1]["description"] = line.strip()[:250]
            continue
        fields = line.split()
        if len(fields) < 2:
            continue
        source, separator, name = fields[0].partition("/")
        if not separator or not NAME.fullmatch(name) or name in names:
            continue
        names.add(name)
        rows.append({"name": name, "version": fields[1][:80], "source": source[:48],
                     "installed": name in installed, "description": ""})
        if len(rows) == 120:
            break
    return rows


def transactions_available():
    return (os.geteuid() != 0 and os.environ.get("OZIRO_NESTED_PREVIEW") != "1"
            and os.environ.get("OZIRO_LOGIN_SESSION") == "1"
            and all(available(tool) for tool in (TERMINAL, SUDO, PACMAN)))


def transaction(operation, package):
    if operation not in {"install", "remove"} or not NAME.fullmatch(package):
        raise ValueError("Invalid package operation")
    if not transactions_available():
        raise ValueError("Package changes require the independent Arch session, Kitty and sudo")
    options = ["-S", "--needed"] if operation == "install" else ["-R"]
    # Keep pacman's terminal confirmation and the user's existing sudo policy.
    subprocess.Popen([TERMINAL, "--hold", SUDO, PACMAN, *options, "--", package],
                     start_new_session=True, stdin=subprocess.DEVNULL,
                     stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    return {"message": "Read and confirm the proposed transaction in the terminal"}


def main(argv):
    try:
        action, *args = argv
        if action in ("installed", "search") and len(args) == 1:
            term = args[0].strip().lower()
            local = local_rows(query(["-Q"]))
            if action == "installed":
                rows = [row for row in local if term in row["name"]][:120]
            else:
                if len(term) < 2 or not NAME.fullmatch(term) or len(term) > 64:
                    raise ValueError("Enter 2–64 characters of an Arch package name")
                pattern = "".join(f"[{part}]" if part in ".+" else part for part in term)
                rows = remote_rows(query(["-Ss", "--", pattern], empty=True), {row["name"] for row in local})
            state = {"rows": rows, "canTransact": transactions_available()}
        elif action == "updates" and not args:
            rows = local_rows(query(["-Qu"], empty=True))
            state = {"rows": rows[:120], "updates": len(rows),
                     "oziroUpdate": next((row["version"] for row in rows if row["name"] == "oziro-native"), None)}
        elif action == "details" and len(args) == 2 and args[0] in ("local", "remote") and NAME.fullmatch(args[1]):
            text = query(["-Qi" if args[0] == "local" else "-Si", "--", args[1]])
            fields = ("Name", "Version", "Description", "Depends On", "Required By", "Optional Deps", "Repository")
            state = {"details": "\n".join(line for line in text.splitlines()
                     if line.partition(":")[0].strip() in fields)[:1600]}
        elif action in ("install", "remove") and len(args) == 1:
            state = transaction(action, args[0])
        else:
            raise ValueError("Unsupported package request")
    except (ValueError, OSError, subprocess.TimeoutExpired) as exc:
        state = {"error": str(exc)}
    print(json.dumps(state, separators=(",", ":"), ensure_ascii=True))
    return int("error" in state)


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
