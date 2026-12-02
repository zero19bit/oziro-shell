#!/usr/bin/env python3
"""Read-only Linux resource snapshot for the on-demand System Monitor."""

import argparse
import json
import os
from pathlib import Path
import re
import time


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


def network_counters(text):
    interfaces = {}
    for line in text.splitlines()[2:]:
        name, separator, raw = line.rpartition(":")
        name = name.strip()
        fields = raw.split()
        if (separator and name and name != "lo" and len(fields) >= 16
                and fields[0].isdecimal() and fields[8].isdecimal()):
            interfaces[name] = [int(fields[0]), int(fields[8])]
    return interfaces


def disk_counters(text, block_dir):
    devices = {}
    for line in text.splitlines():
        fields = line.split()
        if len(fields) < 14:
            continue
        major, minor, name = fields[:3]
        device = block_dir / (major + ":" + minor)
        if (not major.isdecimal() or not minor.isdecimal() or name.startswith(("loop", "ram", "dm-", "zram", "md"))
                or not device.is_dir() or (device / "partition").exists()):
            continue
        if fields[5].isdecimal() and fields[9].isdecimal():
            # Linux diskstats sector counters use 512-byte units.
            devices[major + ":" + minor + ":" + name] = [int(fields[5]) * 512, int(fields[9]) * 512]
    return devices


def process_stat(text, page_size):
    pid, start, rest = text.partition(" (")
    name, end, tail = rest.rpartition(") ")
    fields = tail.split()
    if not start or not end or len(fields) < 22 or not pid.isdecimal():
        return None
    try:
        ticks = int(fields[11]) + int(fields[12])
        started = int(fields[19])
        rss = int(fields[21]) * page_size
    except ValueError:
        return None
    if min(ticks, started, rss) < 0:
        return None
    return {"pid": int(pid), "name": name[:64], "ticks": ticks, "start": started, "rss": rss}


def process_list(proc, limit=200):
    page_size = os.sysconf("SC_PAGE_SIZE")
    processes = []
    try:
        with os.scandir(proc) as entries:
            for entry in entries:
                if not entry.name.isdecimal():
                    continue
                process = process_stat(read_text(Path(entry.path) / "stat"), page_size)
                if process:
                    processes.append(process)
                if len(processes) >= 4096:
                    break
    except OSError:
        return []
    return sorted(processes, key=lambda process: (-process["rss"], process["pid"]))[:limit]


def activity_stats(proc, sysfs, drm):
    uptime = read_text(proc / "uptime").split()
    gpu = {}
    for path in sorted(drm.glob("card[0-9]*/device/gpu_busy_percent")):
        name = path.parent.parent.name
        value = read_text(path).strip()
        if re.fullmatch(r"card[0-9]+", name) and value.isdecimal() and 0 <= int(value) <= 100:
            gpu[name] = int(value)
    return {
        "time": time.monotonic(),
        "uptime": int(float(uptime[0])) if uptime and re.fullmatch(r"[0-9]+(?:\.[0-9]+)?", uptime[0]) else None,
        "network": network_counters(read_text(proc / "net/dev")),
        "disk": disk_counters(read_text(proc / "diskstats"), sysfs / "dev/block"),
        "gpu": gpu,
    }


def snapshot(inventory=False, activity=False, processes=False, proc=Path("/proc"), sysfs=Path("/sys")):
    drm = sysfs / "class/drm"
    stats = {
        "cpu": cpu_counters(read_text(proc / "stat")),
        "memory": memory_bytes(read_text(proc / "meminfo")),
    }
    if inventory:
        stats["storage"] = disk_bytes("/")
        stats["gpus"] = gpu_devices(drm)
    if activity:
        stats["activity"] = activity_stats(proc, sysfs, drm)
    if processes:
        stats["processes"] = process_list(proc)
        stats["ticksPerSecond"] = os.sysconf("SC_CLK_TCK")
    return stats


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--inventory", action="store_true", help="include root storage and DRM GPU data")
    parser.add_argument("--activity", action="store_true", help="include Linux activity counters")
    parser.add_argument("--processes", action="store_true", help="include a bounded process snapshot")
    args = parser.parse_args()
    print(json.dumps(snapshot(args.inventory, args.activity, args.processes), separators=(",", ":")))
