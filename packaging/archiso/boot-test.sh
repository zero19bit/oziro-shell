#!/usr/bin/env bash
set -euo pipefail
[[ $# == 2 ]] || { echo "Usage: bash packaging/archiso/boot-test.sh IMAGE_DIR EVIDENCE_DIR" >&2; exit 2; }
[[ $(id -u) != 0 ]] || { echo "Run the virtual machine without root" >&2; exit 2; }
mkdir -p "$2"
evidence="$(realpath -- "$2")"
cd -- "$1"
sha256sum -c SHA256SUMS
shopt -s nullglob
images=(oziro-live-*.iso)
[[ ${#images[@]} == 1 ]] || { echo "Expected one live ISO" >&2; exit 2; }
qemu-system-x86_64 -machine q35,accel=tcg -m 4096 -smp 4 -display none -vga virtio -nic none \
    -cdrom "${images[0]}" -boot d -no-reboot -serial "file:$evidence/guest.log" \
    -monitor "unix:$evidence/monitor.sock,server,nowait" > "$evidence/qemu.log" 2>&1 &
vm=$!
trap 'kill "$vm" 2>/dev/null || true; wait "$vm" 2>/dev/null || true' EXIT
for ((second=0; second<400; second++)); do
    if grep -Fq OZIRO_LIVE_READY "$evidence/guest.log" 2>/dev/null; then
        sleep 2
        python3 - "$evidence" <<'PY'
from pathlib import Path
import socket
import sys
import time

evidence = Path(sys.argv[1])
with socket.socket(socket.AF_UNIX) as monitor:
    monitor.settimeout(4)
    monitor.connect(str(evidence / "monitor.sock"))
    monitor.sendall(f"screendump {evidence / 'desktop.ppm'}\n".encode())
    deadline = time.monotonic() + 4
    while not (evidence / "desktop.ppm").is_file() and time.monotonic() < deadline:
        time.sleep(0.1)
if (evidence / "desktop.ppm").stat().st_size < 4096:
    raise SystemExit("VM framebuffer capture is incomplete")
PY
        echo "PASS: live ISO reached Oziro shell IPC in an isolated QEMU guest"
        exit 0
    fi
    kill -0 "$vm" 2>/dev/null || { cat "$evidence/qemu.log"; exit 1; }
    sleep 1
done
tail -80 "$evidence/guest.log" || true
echo "The VM did not reach Oziro shell IPC before timeout" >&2
exit 1
