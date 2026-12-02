#!/usr/bin/env bash
# CI smoke test in an isolated Xvfb + nested Niri + private session bus.
set -euo pipefail
native="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd -P)"
[[ $(id -u) -ne 0 ]] || { echo "Use an unprivileged test user" >&2; exit 1; }

if [[ "${1:-}" == --inside ]]; then
    report=$2
    exec > "$report/wayland-tests.log" 2>&1
    shell_pid=
    ppd_pid=
    finish() {
        local status=$?
        [[ -z "$shell_pid" ]] || kill "$shell_pid" 2>/dev/null || true
        [[ -z "$ppd_pid" ]] || kill "$ppd_pid" 2>/dev/null || true
        printf '%s\n' "$status" > "$report/wayland-status"
        niri msg action quit --skip-confirmation >/dev/null 2>&1 || true
    }
    trap finish EXIT

    fail() { printf 'FAIL: %s\n' "$*" >&2; tail -n 60 "$report/quickshell.log" >&2; exit 1; }
    ipc() { quickshell -p "$native" ipc call "$@"; }
    host_input() { DISPLAY="$OZIRO_TEST_DISPLAY" xdotool "$@"; }
    eventually() {
        for ((attempt=0; attempt<100; attempt++)); do
            if "$@"; then return; fi
            sleep 0.1
        done
        return 1
    }
    screenshot() {
        local file="$report/$1.png"
        grim "$file"
        eventually test -s "$file" || fail "screenshot $1"
    }
    menu() {
        local before reply
        before=$(wc -l < "$report/quickshell.log")
        reply=$(ipc oziroMenu open "$1")
        [[ "$reply" == true ]] || fail "IPC menu $1 returned $reply"
        opened() { tail -n "+$((before + 1))" "$report/quickshell.log" | grep -q "Oziro menu opened: $1"; }
        eventually opened "$1" || fail "load menu $1"
    }

    export QT_QPA_PLATFORM=wayland XDG_SESSION_TYPE=wayland
    export OZIRO_NESTED_PREVIEW=1 OZIRO_LOGIN_SESSION=0 OZIRO_NOTIFICATIONS=1 OZIRO_PRIVATE_BUS=1
    started=$(date +%s%N)
    quickshell -p "$native" -n --no-color --log-times > "$report/quickshell.log" 2>&1 &
    shell_pid=$!
    revision() { ipc oziroDev revision 2>/dev/null | grep -q 'festival'; }
    eventually revision || fail 'shell IPC readiness'
    printf 'Shell IPC ready in %s ms\n' "$(( ($(date +%s%N) - started) / 1000000 ))" > "$report/performance.txt"
    niri msg --json outputs > "$report/outputs.json"
    bash "$native/preflight.sh" | tee "$report/preflight.txt"
    bash "$native/measure.sh" "$shell_pid" idle 12 >> "$report/performance.txt" &
    measurement=$!
    screenshot 01-desktop
    wait "$measurement"
    cat "$report/performance.txt"

    window=$(host_input search --onlyvisible --name '[Nn]iri' | sed -n '1p') || fail 'Xvfb Niri window'
    host_input windowfocus "$window"
    host_input mousemove --window "$window" 250 260 click 3
    eventually grep -q 'Oziro menu opened: desktop' "$report/quickshell.log" || fail 'desktop context menu'
    sleep 0.3
    screenshot 02-desktop-menu
    host_input mousemove --window "$window" 315 393 click 1
    sleep 0.45
    screenshot 02-native-capture
    host_input key Escape

    menu launcher
    sleep 0.25
    host_input type 'Showcase Terminal'
    sleep 0.3
    screenshot 03-launcher
    host_input mousemove --window "$window" 909 227 click 1
    first_pin() { ipc oziroDev pins | grep -qx 'oziro-showcase-terminal'; }
    eventually first_pin || fail 'pin application through launcher'
    host_input mousemove --window "$window" 450 120 click 1 key ctrl+a type 'Showcase Alternate'
    sleep 0.2
    host_input mousemove --window "$window" 909 227 click 1
    two_pins() { ipc oziroDev pins | grep -qx 'oziro-showcase-terminal,oziro-showcase-alternate'; }
    eventually two_pins || fail 'pin second application'
    ipc oziroMenu dismiss
    sleep 0.25
    screenshot 04-pinned-dock
    host_input mousemove --window "$window" 672 760 mousedown 1 \
        mousemove --window "$window" 706 760 sleep 0.12 mousemove --window "$window" 747 760 sleep 0.12 mouseup 1
    reordered() { ipc oziroDev pins | grep -qx 'oziro-showcase-alternate,oziro-showcase-terminal'; }
    drag_verified=0
    if eventually reordered; then
        drag_verified=1
        screenshot 05-reordered-dock
    else
        echo "Dock pin order after drag: $(ipc oziroDev pins)"
    fi
    menu launcher
    sleep 0.25
    host_input type 'Showcase Terminal'
    sleep 0.2
    host_input key Return
    terminal_opened() { niri msg --json windows | jq -e 'any(.[]; .app_id == "oziro-showcase-terminal")' >/dev/null; }
    eventually terminal_opened || fail 'keyboard launcher opened native terminal'
    screenshot 04-running-app
    terminal_id=$(niri msg --json windows | jq -er '.[] | select(.app_id == "oziro-showcase-terminal") | .id')
    captured_window=$(python -I "$native/screenshot-capture.py" capture window "$terminal_id")
    [[ $(jq -er '.width > 0 and .height > 0' <<<"$captured_window") == true ]] || fail 'native window screenshot'
    python -I "$native/screenshot-capture.py" discard "$(jq -er .directory <<<"$captured_window")"
    workspace_id() { niri msg --json workspaces | jq -er '.[] | select(.is_focused) | .id'; }
    original_workspace=$(workspace_id)
    host_input key Alt+Down
    workspace_moved() { [[ $(workspace_id) != "$original_workspace" ]]; }
    eventually workspace_moved || fail 'keyboard workspace navigation'
    host_input key Alt+Up
    workspace_restored() { [[ $(workspace_id) == "$original_workspace" ]]; }
    eventually workspace_restored || fail 'workspace return'
    destination=$(niri msg --json workspaces | jq -er 'map(select(.id != '"$original_workspace"'))[0].id')
    [[ $(ipc oziroWorkspace arrange "$terminal_id" float) == true ]] || fail 'float action was not queued'
    terminal_floating() { niri msg --json windows | jq -e --argjson id "$terminal_id" 'any(.[]; .id == $id and .is_floating)' >/dev/null; }
    eventually terminal_floating || fail 'window floated'
    [[ $(ipc oziroWorkspace arrange "$terminal_id" float) == true ]] || fail 'tile action was not queued'
    terminal_tiled() { ! terminal_floating; }
    eventually terminal_tiled || fail 'window tiled again'
    [[ $(ipc oziroWorkspace rename "$original_workspace" Stage) == true ]] || fail 'rename action was not queued'
    workspace_named() { niri msg --json workspaces | jq -e --argjson id "$original_workspace" 'any(.[]; .id == $id and .name == "Stage")' >/dev/null; }
    eventually workspace_named || fail 'workspace name accepted by Niri'
    [[ $(ipc oziroWorkspace move "$terminal_id" "$destination") == true ]] || fail 'move action was not queued'
    window_in_workspace() {
        niri msg --json windows | jq -e --argjson id "$terminal_id" --argjson ws "$1" 'any(.[]; .id == $id and .workspace_id == $ws)' >/dev/null
    }
    eventually window_in_workspace "$destination" || fail 'window moved'
    [[ $(ipc oziroWorkspace move "$terminal_id" "$original_workspace") == true ]] || fail 'move-back action was not queued'
    eventually window_in_workspace "$original_workspace" || fail 'window moved back'
    menu workspaces
    sleep 0.45
    screenshot workspaces
    ipc oziroMenu dismiss
    eventually terminal_opened || fail 'workspace menu closed'
    host_input key Alt+q
    terminal_closed() { ! terminal_opened; }
    eventually terminal_closed || fail 'close demo terminal'

    for surface in calendar controls wifi bluetooth audio settings appearance widgets monitor screenshots welcome clipboard applications display input tray shortcuts energy; do
        menu "$surface"
        case "$surface" in monitor) sleep 3.4;; *) sleep 0.45;; esac
        screenshot "$surface"
        case "$surface" in
            controls)
                host_input mousemove --window "$window" 970 626 click 1
                eventually grep -q 'Oziro Command Center: window loaded' "$report/quickshell.log" || fail 'open Command Center'
                sleep 0.65
                screenshot command-center
                host_input key Alt+q
                ;;
            appearance)
                host_input mousemove --window "$window" 936 333 click 1
                sleep 0.6
                screenshot aurora
                host_input mousemove --window "$window" 782 333 click 1
                ;;
        esac
    done
    ipc oziroMenu dismiss
    python -I "$native/package-browser.py" installed niri \
        | jq -e 'any(.rows[]; .name == "niri" and .installed) and .canTransact == false' >/dev/null
    echo 'PASS: Arch package reads and nested transaction denial'
    python -I "$native/display-trial.py" list \
        | jq -e '(.outputs | length > 0) and .canChange == false' >/dev/null
    if python -I "$native/display-trial.py" apply winit scale 1.5 >/dev/null; then fail 'nested display write'; fi
    echo 'PASS: Niri display discovery and nested mutation denial'
    # The helper's system-bus transport is routed exclusively to this disposable
    # D-Bus instance for the fake PPD read and write.
    python -I "$native/tests/ppd-fixture.py" > "$report/ppd-fixture.log" 2>&1 &
    ppd_pid=$!
    fake_ppd_ready() {
        env DBUS_SYSTEM_BUS_ADDRESS="$DBUS_SESSION_BUS_ADDRESS" python -I "$native/power-provider.py" status \
            | jq -e '.policy == "ppd" and .ppd.profile == "balanced" and .ppd.platformDriver == "fixture"' >/dev/null
    }
    eventually fake_ppd_ready || { cat "$report/ppd-fixture.log"; fail 'PPD properties over the private bus'; }
    env DBUS_SYSTEM_BUS_ADDRESS="$DBUS_SESSION_BUS_ADDRESS" OZIRO_NESTED_PREVIEW=0 \
        python -I "$native/power-provider.py" set power-saver \
        | jq -e '.policy == "ppd" and .ppd.profile == "power-saver"' >/dev/null
    kill "$ppd_pid"
    wait "$ppd_pid" 2>/dev/null || true
    ppd_pid=
    echo 'PASS: private D-Bus PPD read and confirmed profile change against a synthetic provider'

    # Opt in at the helper boundary using known fixture text on the isolated clipboard.
    clip_log="$XDG_RUNTIME_DIR/clipboard-fixture.jsonl"
    python -I "$native/clipboard-ingress.py" watch > "$clip_log" 2> "$report/clipboard-provider.log" &
    clip_pid=$!
    ordinary_clipboard_received() {
        kill -0 "$clip_pid" 2>/dev/null && grep -q 'Oziro stage clipboard sample' "$clip_log"
    }
    sleep 0.3
    wl-copy 'Oziro stage clipboard sample'
    eventually ordinary_clipboard_received || { kill "$clip_pid" 2>/dev/null || true; fail 'Wayland clipboard watcher'; }
    wl-copy --sensitive 'marked-private-fixture'
    sleep 0.35
    kill "$clip_pid"
    wait "$clip_pid" 2>/dev/null || true
    if grep -Fq 'marked-private-fixture' "$clip_log"; then fail 'sensitive clipboard item was captured'; fi
    wl-copy --clear
    echo 'PASS: isolated Wayland clipboard rejects sensitive offers'

    owns_notifications() { busctl --user call org.freedesktop.DBus /org/freedesktop/DBus org.freedesktop.DBus NameHasOwner s org.freedesktop.Notifications | grep -qx 'b true'; }
    eventually owns_notifications || fail 'notification ownership on private bus'
    notify-send --app-name=Oziro --category=im.received 'Showcase message' 'Delivered on the isolated session bus.'
    exactly_one_notification() { ipc oziroDev notificationCount | grep -qx 1; }
    eventually exactly_one_notification || fail 'one notification before reload'
    sleep 0.2
    screenshot 05-notification-toast
    menu notifications
    sleep 0.45
    screenshot 06-notification-history
    ipc oziroMenu dismiss
    sleep 0.2
    ipc oziroDev reload
    sleep 1
    eventually owns_notifications || fail 'notification ownership after reload'
    eventually exactly_one_notification || fail 'one retained notification after reload'
    menu notifications
    sleep 0.45
    screenshot 07-notification-history-after-reload
    host_input mousemove --window "$window" 900 135 click 1
    notify-send --app-name=Oziro 'While Do Not Disturb is on' 'The message is retained in history.'
    exactly_two_notifications() { ipc oziroDev notificationCount | grep -qx 2; }
    eventually exactly_two_notifications || fail 'history still receives notifications under Do Not Disturb'
    sleep 0.45
    screenshot 08-do-not-disturb

    [[ "$drag_verified" == 1 ]] || fail 'drag reorders dock pins'
    ipc oziroMenu dismiss
    bash "$native/measure.sh" "$shell_pid" warm-idle 7 | tee -a "$report/performance.txt"
    menu monitor
    sleep 3.3
    bash "$native/measure.sh" "$shell_pid" monitor-open 7 | tee -a "$report/performance.txt"
    ipc oziroMenu dismiss

    menu settings
    sleep 0.4
    host_input mousemove --window "$window" 75 299 click 1
    sleep 0.4
    screenshot dock-options
    host_input mousemove --window "$window" 385 270 click 1
    ipc oziroMenu dismiss
    sleep 0.4
    screenshot dock-left
    # Reload cleared the temporary pins. The two built-in icons are centered.
    host_input mousemove --window "$window" 39 389
    tip_visible() { niri msg --json layers | jq -e 'any(.[]; .namespace == "oziro-tooltip")' >/dev/null; }
    eventually tip_visible || fail 'tooltip at the vertical dock'
    screenshot dock-left-tooltip
    before=$(wc -l < "$report/quickshell.log")
    host_input click 1
    left_dock_launched() { tail -n "+$((before + 1))" "$report/quickshell.log" | grep -q 'Oziro menu opened: launcher'; }
    eventually left_dock_launched || fail 'left dock activated the launcher'
    ipc oziroMenu dismiss
    echo 'PASS: Settings moved the dock to the left edge, with hover and launcher activation'
    if grep -En 'Failed to load configuration|menu load failed|Binding loop|TypeError:|ReferenceError:|Unable to assign|built against Qt .* updated' "$report/quickshell.log"; then
        fail 'QML runtime diagnostic'
    fi
    if find "$XDG_STATE_HOME" -name '*preferences.json' -print -quit | grep -q .; then fail 'preview persisted preferences'; fi
    echo 'PASS: isolated Wayland shell, context click, launcher, dock drag, workspace navigation, menus and notification reload'
    exit 0
fi

[[ $# -eq 1 ]] || { echo "Usage: $0 EVIDENCE_DIR" >&2; exit 2; }
report=$(realpath "$1")
[[ -d "$report" && -w "$report" ]]
work=$(mktemp -d)
x_pid=
cleanup() {
    [[ -z "$x_pid" ]] || kill "$x_pid" 2>/dev/null || true
    rm -rf -- "$work"
}
trap cleanup EXIT
export XDG_RUNTIME_DIR="$work/run" XDG_CONFIG_HOME="$work/config" XDG_DATA_HOME="$work/data" XDG_STATE_HOME="$work/state" XDG_CACHE_HOME="$work/cache"
mkdir -m 700 -p "$XDG_RUNTIME_DIR" "$XDG_STATE_HOME" "$XDG_DATA_HOME/applications"
cat > "$XDG_DATA_HOME/applications/oziro-showcase-terminal.desktop" <<'EOF'
[Desktop Entry]
Type=Application
Name=Showcase Terminal
Exec=foot --app-id=oziro-showcase-terminal --title=Showcase-Terminal bash --noprofile --norc
Icon=utilities-terminal
Categories=System;TerminalEmulator;
EOF
cat > "$XDG_DATA_HOME/applications/oziro-showcase-alternate.desktop" <<'EOF'
[Desktop Entry]
Type=Application
Name=Showcase Alternate
Exec=foot --app-id=oziro-showcase-alternate --title=Showcase-Alternate bash --noprofile --norc
Icon=utilities-terminal
Categories=System;TerminalEmulator;
EOF
quickshell --version | tee "$report/versions.txt"
niri --version | tee -a "$report/versions.txt"
niri validate --config "$native/nested-preview.kdl"
niri validate --config "$native/session-candidate.kdl"
python -I -c 'import runpy,sys; p=runpy.run_path(sys.argv[1]); print(p["render"]({**p["DEFAULTS"],"layout":"us,ir","tap":False}), end="")' \
    "$native/input-profile.py" > "$work/input-fixture.kdl"
niri validate --config "$work/input-fixture.kdl"
bash "$native/audit-check.sh" | tee "$report/audit.txt"
PYTHONPYCACHEPREFIX="$work/pycache" python -m compileall -q "$native"
if [[ -x /usr/lib/qt6/bin/qmllint ]]; then
    /usr/lib/qt6/bin/qmllint -I "$native" --json "$report/qml-lint.json" "$native"/*.qml || true
    jq -e '(.files | length > 0) and all(.files[].warnings[]; .type != "error")' "$report/qml-lint.json" >/dev/null
else
    echo 'FAIL: The Arch runtime must provide the Qt QML linter' >&2
    exit 1
fi
python -B -m unittest discover -s "$native/tests" -p 'test_*.py' 2>&1 | tee "$report/python-tests.txt"
node --test "$native/tests/desktop-models.test.cjs" | tee "$report/js-tests.txt"
mkdir -- "$work/preferences-config"
cp -- "$native"/{Preferences.qml,WallpaperPolicy.js,WidgetRegistry.js,AppearanceProfile.js} "$work/preferences-config/"
cp -- "$native/tests/preferences-test.qml" "$work/preferences-config/shell.qml"
for phase in write read; do
    env QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software OZIRO_NESTED_PREVIEW=0 OZIRO_LOGIN_SESSION=0 \
        OZIRO_TEST_PREFS_PHASE="$phase" XDG_STATE_HOME="$work/persistence" \
        timeout 10s quickshell -p "$work/preferences-config" --no-color 2>&1 | tee -a "$report/preferences.txt"
done

Xvfb -displayfd 3 -screen 0 1440x900x24 -nolisten tcp -noreset 3>"$work/display" > "$report/xvfb.log" 2>&1 &
x_pid=$!
for ((attempt=0; attempt<70; attempt++)); do
    [[ -s "$work/display" ]] && break
    kill -0 "$x_pid"
    sleep 0.1
done
export DISPLAY=":$(cat "$work/display")"
export OZIRO_TEST_DISPLAY="$DISPLAY"
export NIRI_DISABLE_SYSTEM_MANAGER_NOTIFY=1 LIBGL_ALWAYS_SOFTWARE=1 QT_QUICK_BACKEND=software
env -u WAYLAND_DISPLAY -u WAYLAND_SOCKET -u NIRI_SOCKET -u NOTIFY_SOCKET timeout 150s dbus-run-session -- niri --config "$native/nested-preview.kdl" -- bash "$native/tests/festival-wayland.sh" --inside "$report" 2>&1 | tee "$report/niri.log"
cat "$report/wayland-tests.log"
[[ $(cat "$report/wayland-status") == 0 ]]
