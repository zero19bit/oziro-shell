#!/usr/bin/env bash
set -euo pipefail
dir=/usr/lib/oziro-native
[[ $(id -un) == oziro-live && $(id -u) != 0 && $(tty) == /dev/tty1 ]] || exit 2
export OZIRO_NESTED_PREVIEW=1 OZIRO_LOGIN_SESSION=0 OZIRO_PRIVATE_BUS=1 OZIRO_NOTIFICATIONS=1
export XDG_CURRENT_DESKTOP=Oziro XDG_SESSION_TYPE=wayland QT_QPA_PLATFORM=wayland
export NIRI_DISABLE_SYSTEM_MANAGER_NOTIFY=1
niri validate --config "$dir/live.kdl"
exec dbus-run-session -- niri --config "$dir/live.kdl" -- bash "$dir/live-shell.sh"
