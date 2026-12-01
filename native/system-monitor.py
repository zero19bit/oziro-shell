#!/usr/bin/env python3
"""Read-only Linux resource snapshot for the on-demand System Monitor."""

import argparse
import json
import os
from pathlib import Path
import re


def read_text(path):
    try:
        return path.read_text(encoding="utf-8", errors="replace")
    except OSError:
        return ""


def cpu_counters(text):
    lines = text.splitlines()
    if not lines:
        return None
    fields = lines[0].split()
    if len(fields) < 5 or fields[0] != "cpu" or not all(field.isdecimal() for field in fields[1:9]):
        return None
    ticks = [int(field) for field in fields[1:9]]
    return {
        "total": sum(ticks),
        "idle": sum(ticks[3:5]),
        "cores": sum(bool(re.match(r"^cpu[0-9]+\s", line)) for line in lines[1:]),
    }


def memory_bytes(text):
    sizes = {name: int(size) * 1024 for name, size in re.findall(
        r"^(MemTotal|MemAvailable):\s+([0-9]+)\s+kB$", text, re.MULTILINE
    )}
    total, available = sizes.get("MemTotal", 0), sizes.get("MemAvailable")
    if total <= 0 or available is None or available > total:
        return None
    return {"total": total, "used": total - available}


def disk_bytes(path):
    try:
        stats = os.statvfs(path)
    except OSError:
        return None
    if stats.f_blocks <= 0 or stats.f_frsize <= 0:
        return None
    return {
        "total": stats.f_blocks * stats.f_frsize,
        "used": (stats.f_blocks - stats.f_bfree) * stats.f_frsize,
    }


def gpu_devices(drm):
    vendors = {"0x1002": "AMD", "0x10de": "NVIDIA", "0x8086": "Intel"}
    cards = []
    for card in sorted(drm.glob("card[0-9]*")):
        if not re.fullmatch(r"card[0-9]+", card.name):
            continue
        device = card / "device"
        if not device.is_dir():
            continue
        vendor = read_text(device / "vendor").strip().lower()
        model = read_text(device / "device").strip().lower()
        total = read_text(device / "mem_info_vram_total").strip()
        used = read_text(device / "mem_info_vram_used").strip()
        vram = None
        if total.isdecimal() and used.isdecimal() and 0 <= int(used) <= int(total) and int(total) > 0:
            vram = {"total": int(total), "used": int(used)}
        cards.append({
            "card": card.name,
            "vendor": vendors.get(vendor, "GPU"),
            "pciDevice": model if re.fullmatch(r"0x[0-9a-f]{4}", model) else "",
            "vram": vram,
        })
    return cards


def snapshot(inventory=False):
    stats = {
        "cpu": cpu_counters(read_text(Path("/proc/stat"))),
        "memory": memory_bytes(read_text(Path("/proc/meminfo"))),
    }
    if inventory:
        stats["storage"] = disk_bytes("/")
        stats["gpus"] = gpu_devices(Path("/sys/class/drm"))
    return stats


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--inventory", action="store_true", help="include root storage and DRM GPU data")
    print(json.dumps(snapshot(parser.parse_args().inventory)))
