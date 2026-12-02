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
acceleration=tcg
if [[ -r /dev/kvm && -w /dev/kvm ]]; then acceleration=kvm; fi
vm=
Xvfb -displayfd 3 -screen 0 1440x900x24 -nolisten tcp +extension GLX \
    3>"$evidence/display" > "$evidence/xvfb.log" 2>&1 &
display_pid=$!
cleanup() {
    if [[ -n "$vm" ]]; then kill "$vm" 2>/dev/null || true; wait "$vm" 2>/dev/null || true; fi
    kill "$display_pid" 2>/dev/null || true
    wait "$display_pid" 2>/dev/null || true
}
trap cleanup EXIT
for ((attempt=0; attempt<50; attempt++)); do
    [[ -s "$evidence/display" ]] && break
    kill -0 "$display_pid" || exit 1
    sleep 0.1
done
export DISPLAY=":$(cat "$evidence/display")"
# The guest uses a virtual GL device. Mesa can render its host side in software
# on runners that lack a physical GPU.
LIBGL_ALWAYS_SOFTWARE=1 SDL_VIDEODRIVER=x11 qemu-system-x86_64 \
    -machine "q35,accel=$acceleration" -m 4096 -smp 4 -display sdl,gl=on -vga none -device virtio-vga-gl -nic none \
    -cdrom "${images[0]}" -boot d -no-reboot -serial "file:$evidence/guest.log" \
    -monitor none > "$evidence/qemu.log" 2>&1 &
vm=$!
screen() {
    # QEMU's monitor screendump can omit the SDL OpenGL surface. Capture what
    # the virtual X11 display actually shows after the guest's Wayland check.
    local window
    window=$(xdotool search --onlyvisible --name '^QEMU' | sed -n '1p') || return
    [[ -n "$window" ]] || return 1
    timeout 6s xdotool windowmove "$window" 0 0 windowsize "$window" 1440 900 || return
    sleep 0.4
    timeout 6s import -window "$window" -strip -depth 8 "ppm:$evidence/desktop.ppm" || return
    python3 - "$evidence" <<'PY'
from pathlib import Path
import sys

evidence = Path(sys.argv[1])
with (evidence / "desktop.ppm").open("rb") as frame:
    if frame.readline().strip() != b"P6":
        raise SystemExit("Unexpected VM framebuffer format")
    width, height = map(int, frame.readline().split())
    if frame.readline().strip() != b"255":
        raise SystemExit("Unexpected VM framebuffer depth")
    pixels = frame.read()
if width < 600 or height < 400 or len(pixels) != width * height * 3:
    raise SystemExit("VM framebuffer capture is incomplete")
blue = sum(pixels[i + 2] > pixels[i] + 15 for i in range(0, len(pixels), 12))
if blue < width * height / 40:
    raise SystemExit("The framebuffer did not show Oziro's dark blue wallpaper")
def chrome(start, end):
    return sum(min(pixels[i:i+3]) > 120 for i in range(start * width * 3, end * width * 3, 3))

if chrome(0, 50) < 40 or chrome(height - 70, height) < 40:
    raise SystemExit("The framebuffer did not expose both the top panel and dock")
PY
}
for ((second=0; second<210; second++)); do
    if grep -Fq OZIRO_LIVE_DISPLAY_READY "$evidence/guest.log" 2>/dev/null; then
        for ((attempt=0; attempt<4; attempt++)); do
            sleep 2
            if screen; then
                echo "PASS: live ISO rendered the Oziro desktop on an active QEMU display"
                exit 0
            fi
        done
        echo "The guest reported an active desktop but its QEMU window could not be verified" >&2
        exit 1
    fi
    kill -0 "$vm" 2>/dev/null || { cat "$evidence/qemu.log"; exit 1; }
    sleep 1
done
screen || true
tail -80 "$evidence/guest.log" || true
echo "The VM did not render the Oziro desktop before timeout" >&2
exit 1
