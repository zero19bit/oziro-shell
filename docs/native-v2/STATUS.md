# Feature status — 0.9.24

Status labels: **Confirmed** = user reported or screenshot supports the stated behavior; **Partial** = implemented, some evidence or important gaps; **Implemented** = code exists, runtime unverified; **Planned** = not delivered. Historical evidence is not a guarantee for current HEAD.

| Area | State | Evidence / gaps |
|---|---|---|
| Niri IPC, panel and workspace model | Confirmed historically | Niri 26.04, Quickshell 0.3.2 on development Arch; current regressions need test |
| Launcher and dock pin/focus | Confirmed historically | 0.4 user tests; current UI changed |
| Power source and adaptive policy | Partial | 0.8.1 user confirmed AC transitions; actual energy savings unverified |
| Network/Bluetooth toggles, audio, brightness | Partial | 0.5 user 13/14; system profile change unconfirmed; no join/pairing UI |
| Notifications | Partial | 0.6 private bus 10/10; independent-session ownership not integrated |
| Themes, wallpaper and brand | Confirmed visual direction | 0.9.17 user explicitly likes appearance; each theme, persisted custom image and multi-output regressions pending |
| Widgets | Partial | 0.9.1 actual QML registry 16/16; 0.9.2 dashboard observed; full CRUD/persistence not all verified |
| System Tray | Partial | 0.9.9 screenshot 4 entries; activation/menu and ownership not verified |
| Manual lock | Confirmed historically | 0.9.10 user confirms both monitors locked, password required and unlock succeeds; idle/suspend/recovery pending |
| Nested preview | Confirmed | 0.9.11 screenshot; 0.9.17 user visual approval; temporary preview, not security sandbox |
| SDDM Oziro experimental login | Confirmed historically | 0.9.13 user reports test successful; no complete services or distribution |
| Power menu | Partial | 0.9.15 user reports works; exact action coverage not recorded; suspend disabled |
| Settings window | Partial | 0.9.21 user reports open/close PASS; full links and persistence regression pending |
| Wave dock | Confirmed (user report) | 0.9.18 11/11 pure JS math; 0.9.21 wave and tooltip reported PASS; overflow, scale and performance pending |
| Full display/input/default apps settings | Planned | no pretend controls |
| Portals, Polkit, secure idle/suspend, session lifecycle | Planned/partial | highest release blockers |
| AI, SDK, app/update manager, ISO | Planned | later milestones |

Known platform: development host uses Niri, not Hyprland. Hyprland compatibility is not a current verified target. Main branch remains unchanged; active branch is oziro-v2-native-prototype.

0.9.19 targeted hardening implemented; see [audit](AUDIT-00919.md). Runtime pending.

## Current acceptance
2026-11-28: user-reported 0.9.21 acceptance, 15/15 PASS. Intended runtime baseline: `88d29bb9fa2aac9b4c741763f7d7722eedf1c82b`. Local Git SHA, raw logs, exact display scales and command output were not supplied, so this is user-reported evidence, not independently reproduced or SHA-attested. No current independent SDDM login, destructive power action, suspend, security certification or performance claim follows from this report.

Layer Shell outside-click/Escape, Control Center, passive tooltips, focus/non-interference, overlay cleanup and two-monitor behavior reported PASS. See [test record](TEST-00921.md). Earlier reported tooltip/dismissal failures were observed while the local runtime was reportedly still 0.9.18 before DNS recovery; they do not establish a 0.9.20 or 0.9.21 failure.

## 0.9.22 implementation (runtime pending)
0.9.22: input and control usability pass. Dock hover uses explicit viewport coordinates and non-blocking handlers; taps use DragThreshold rather than a competing MouseArea; overflow accepts horizontal touchpad scrolling and vertical wheel fallback with bounded offsets. Wave remains intentionally paused by Eco; Settings exposes the reason and a Balanced action. Oziro-owned Niri configs enable tap, natural scroll and disable-while-typing; add native screenshot bindings. Wi-Fi/Bluetooth tiles get drawn symbols and switch-style state. No change to Ryoku, PAM, host services or secrets. Native Wi-Fi selection/authentication, Bluetooth discovery/pairing and editable shortcuts remain pending. Runtime unverified.

## 0.9.22 independent session evidence
2026-11-28: user reports independent Oziro 0.9.22 session acceptance: 16 PASS, 0 FAIL, 3 NOT TESTED (19 total). Intended runtime baseline b81a6c825d218d05f24d24ccb15dd33654f1385f; installed SHA and raw logs not independently supplied. Dock and touchpad checks all passed in the reported session; intermittent-wave long-duration regression remains open. Super+Shift+S passed; Print, Ctrl+Print and Alt+Print not tested. Logout/return to Ryoku and two monitors reported PASS. No security, screenshot storage/clipboard, long-run or performance certification implied.
See [test record](TEST-00922.md).

## 0.9.23 implementation and user acceptance
0.9.23: Dock cold-start icon recovery and keyboard-independent screenshot bindings. Observe DesktopEntries.applications.values for pinned/running entry resolution instead of untracked lookup alone. Check theme icon paths before loading, show a bundled local fallback if absent/loading/error, and preserve fixed hit targets and existing wave behavior. No new polling, theme dependencies, or host configuration changes. Add Super+Shift+3 (focused screen) and Super+Shift+4 (focused window), retain Super+Shift+S and Print bindings. Cold-login and new screenshot checks subsequently reported PASS; original cause not conclusively established.

2026-11-28: user-reported 0.9.23 native regression acceptance: 11 PASS, 0 FAIL, 0 NOT TESTED. Intended runtime baseline `b5f096ffbd841c04fb4f9f7da038e6fbc92e5f90`. Correct dock icons at login and without pin edits, three login/logout cycles, new app icons, pin/unpin, wave, tooltip, all three no-Print screenshot shortcuts and two monitors reported PASS. Installed SHA and raw logs not independently supplied; no independent reproduction, long-duration reliability, screenshot storage/clipboard or security certification implied.
See [test record](TEST-00923.md).

## 0.9.24 (runtime pending)
0.9.24: on-demand native Wi-Fi Manager via NetworkManager system D-Bus and optional Python/GIO helper. Cached list, explicit scan, signal strength, saved profile reuse, open/WPA2/WPA3 personal join, optional save after activation, disconnect confirmation. Secrets via private stdin, never CLI or Oziro preferences; normal NM authorization; no host config changes or resident daemon. Preview read-only. Unsupported enterprise/WEP/OWE/hidden networks and multiple matching saved profiles are not silently connected. New password for existing profile is temporary; no profile editing/deletion. Real runtime and save behavior pending.

## 0.9.24 panel hotfix and live update evidence
2026-11-28: user reports Wi-Fi Manager working after applying patch `73fe01e34b3dbc4eb5d118fb4e8868217392dc6d` via the in-session development workflow. This resolves the reported panel-opening blocker at user-report level. Earlier terminal evidence: live update published five files; Niri validation, Preflight and Audit passed, Wi-Fi helper self-tests 24/24, preview mutation guard passed, and direct read-only NetworkManager list returned three networks. User separately confirmed updated About version and preserved open windows without logout. No raw post-patch log or installed SHA supplied. Actual scan, authentication, wrong password, saved/volatile profiles, disconnect, multi-output and absence of binding warnings after patch remain unverified; do not infer full Wi-Fi acceptance from the brief report.
See [test record](TEST-00924.md).

## 0.9.25 (runtime pending)
0.9.25: native Bluetooth panel using Quickshell.Bluetooth/BlueZ, event-driven device state, manual 12-second discovery, explicit selected-device pair/connect/disconnect and confirmed forget; no automatic trust or discoverable/pairable changes, mutations only in independent login. Authenticated PIN/passkey pairing agent not included; external agent may be required. Notification service now enabled in independent Oziro private D-Bus login (not host/nested), toast overlay with required properties set at creation, preserve non-transient history during reload without replaying old toasts. Apps on another session bus are not bridged. Live update compatible; target testing pending.

## 0.9.25 thermal capability preview (runtime pending)
User reported previous issues OK after DNS recovery; no detailed Bluetooth/notification acceptance matrix or post-hotfix log supplied. Fan Manager added ahead of shortcuts: read-only hwmon RPM/temperature and controller capability probe, optional three-second refresh only while open, existing system power profiles through SystemControls (not direct fan RPM). Manual numerical control is deliberately not implemented until the actual model, driver, supported provider, safe range and automatic thermal fallback are verified. No root/EC/PWM writes, persistent service or automatic fan control changes. Probe: `python -I native/fan-status.py --probe`; self-test: `python -I native/fan-status.py --self-test`. ASUS support varies by model; see https://asus-linux.org/faq/asusctl/custom-fan-curves/. Test real sensors, profile changes and reopen/close; manual acceptance remains pending.

## 0.9.25-command.1 — Command Center preview
Replaces the small fan popup with a single lazily loaded FloatingWindow; entry points remain Control Center, Energy and Settings. Native dashboard, Overview/Cooling/Hardware/Capabilities navigation, actual hwmon readings, system power-profile controls, ASUS curve normalization and graph, in-memory numeric duty preview and discard. Curves use raw 0–255 PWM (converted to percent for UI), real reported temperature coordinates; no fixed RPM, no hardware curve apply, no GPU switching, battery cap, RGB or game profiles. Missing GPU sensor stays unavailable; no extra GPU interrogation. Profile changes use existing provider and remain explicit. Polling only while window is visible; no new persistent services. Confirmed model FA507NVR from earlier user output, but asusctl version/help and asusd readiness still needed to select/validate safe provider. Preview edits do not write to disk or hardware; discard on close/reload or firmware profile change. New window uses existing FanCenter.qml path, no changes to installation manifests. Test opening from all entry points, close and reopen, resize, both monitor setups, profile changes, data refresh and graph edit/discard; runtime not yet verified. References: https://quickshell.org/docs/v0.3.2/types/Quickshell/FloatingWindow/ and https://asus-linux.org/faq/asusctl/custom-fan-curves/.


## 0.9.25-command.2 — guarded ASUS controls
Added `asus-hardware.py` as a no-shell, no-sudo bridge to the supported `asusctl` client. Read-only probe checks `asusctl fan-curve --mod-profile` for Quiet/Balanced/Performance and `asusctl battery info`; the UI only enables controls when command output is parseable. Curve editing is per profile/fan, exactly eight points, temperatures 0–100 °C, raw PWM 0–255, non-decreasing temperature/duty. Save uses asusd D-Bus via asusctl, preserves the previous enable state, reads back and attempts rollback. Curve enable/disable is explicit. Battery threshold supports 20–100%, explicit save, read-back and rollback. Mutations require non-root independent Oziro session and are denied in nested preview. No direct EC/sysfs writes, no automatic changes, no fixed RPM. Probe self-test 14/14; hardware runtime not yet verified. FA507NVR support remains conditional on successful local asusctl probe; installed CLI alone is not evidence of support. User should run audit and probe, then test with an unchanged curve first before attempting a custom curve.


## 0.9.25-command.3 — reversible fixed-duty fan mode
Added an explicit fixed-PWM mode for supported ASUS profiles and CPU/GPU fan channels. The helper backs up the previous eight-point curve and enabled state in a user-owned config file with restrictive permissions, applies a constant PWM duty using asusctl/asusd, reads the result back, and offers an explicit restore action. The numeric range is intentionally limited to 80–100%; this is PWM duty, not RPM, and does not ramp with temperature. UI warns to use it temporarily, monitor temperatures, and restore the previous curve. No raw EC/sysfs writes or privileged helper. Runtime hardware write/restore tests are still required before claiming acceptance.


## 0.9.25-command.3 — user-reported helper test
2026-12-01: user ran python -m py_compile native/asus-hardware.py successfully and python -I native/asus-hardware.py --self-test returned {"passed":33,"total":33}. This is direct user-reported automated helper evidence. It does not verify actual fan-curve hardware writes/restores, thermal behavior, battery threshold mutation, or the QML runtime.

## 0.9.26-shortcuts.1 — implementation (runtime pending)
Added an Oziro-only application shortcut manager. The independent Niri config optionally includes ~/.config/oziro/shortcuts.kdl (Niri 26.04 optional include); up to 24 app-launch bindings can be added/removed from Settings. The helper normalizes modifier order, rejects duplicate and reserved system keys, validates generated KDL with niri validate, and atomically writes a user-owned 0600 file. Launches use Niri spawn with discrete arguments, not shell evaluation. Writes are denied outside independent Oziro login and in nested preview. QML, live reload, persistence and target-session acceptance are pending.
