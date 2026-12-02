#!/usr/bin/env bash
# Supervise the shell only inside the independent Oziro compositor.
set -euo pipefail
dir="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)"

if [[ $(id -u) -eq 0 || "${OZIRO_LOGIN_SESSION:-}" != 1 || "${OZIRO_NESTED_PREVIEW:-}" == 1
      || ! -S "${NIRI_SOCKET:-}" || -z "${DBUS_SESSION_BUS_ADDRESS:-}" ]]; then
    echo "Oziro supervisor requires an independent unprivileged Niri session" >&2
    exit 2
fi

child=
shutdown() {
    if [[ -n "$child" ]]; then
        kill "$child" 2>/dev/null || true
        wait "$child" 2>/dev/null || true
    fi
}
trap 'shutdown; exit 0' TERM INT HUP

# Publish display variables to this isolated D-Bus instance for activated
# desktop services. The user systemd environment is shared and stays separate.
if [[ "${OZIRO_PRIVATE_BUS:-}" == 1 ]]; then
    timeout 4s /usr/bin/dbus-update-activation-environment WAYLAND_DISPLAY XDG_CURRENT_DESKTOP XDG_SESSION_DESKTOP XDG_SESSION_TYPE \
        || echo "Oziro: private bus activation environment unavailable" >&2
fi

failures=0
while [[ -S "$NIRI_SOCKET" ]]; do
    started=$SECONDS
    /usr/bin/quickshell -p "$dir" -n &
    child=$!
    rc=0
    wait "$child" || rc=$?
    child=
    if (( rc == 0 )) || [[ ! -S "$NIRI_SOCKET" ]]; then exit 0; fi
    if (( SECONDS - started >= 60 )); then failures=0; fi
    failures=$((failures + 1))
    if (( failures >= 3 )); then
        printf 'Oziro: shell exited with %d three times. Use Super+Return for a terminal or Super+Shift+E to log out.\n' "$rc" >&2
        exit "$rc"
    fi
    printf 'Oziro: shell exited with %d; retrying inside the same session\n' "$rc" >&2
    sleep 2
done
