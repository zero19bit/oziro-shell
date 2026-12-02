#!/usr/bin/env bash
set -euo pipefail
dir=/usr/lib/oziro-native
quickshell -p "$dir" -n &
shell_pid=$!
trap 'kill "$shell_pid" 2>/dev/null || true' EXIT
for ((attempt=0; attempt<100; attempt++)); do
    kill -0 "$shell_pid" 2>/dev/null || break
    if quickshell -p "$dir" ipc call oziroDev revision 2>/dev/null | grep -q '^0\.9\.27-festival-full' &&
        niri msg --json outputs | python -c 'import json,sys; sys.exit(not any(v.get("logical") for v in json.load(sys.stdin).values()))' &&
        layers=$(niri msg --json layers) &&
        [[ "$layers" == *'"oziro-wallpaper"'* && "$layers" == *'"oziro-panel"'* && "$layers" == *'"oziro-dock"'* ]]; then
        # Presence on the isolated console lets the VM boot test distinguish a
        # ready GUI from a guest that only reached the login prompt.
        printf 'Oziro live layers %s\n' "$layers" | systemd-cat --identifier=oziro-live
        echo OZIRO_LIVE_DISPLAY_READY | systemd-cat --identifier=oziro-live
        break
    fi
    sleep 0.3
done
wait "$shell_pid"
