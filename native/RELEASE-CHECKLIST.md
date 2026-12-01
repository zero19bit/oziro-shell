# Release gates — 1.0 candidate preparation
- User screenshot 0.9.1: shell and Manage page visible; My battery installed; registry 16/16; Settings saved. Dashboard readings, toggling, removal, invalid input and restart persistence are not all independently verified.
- Preflight: no missing files, Bash syntax clean, doctor passes, inspect startup and popup logs. Run on Niri and Hyprland; current Hyprland runtime not confirmed.
- Performance: 0.9.3 main process settled warm 166.9 MiB, idle 168.5 MiB, CPU 0.02% in each 60-sample run. Current short-run targets met (TEST-0093.md). Controlled A/B, helper PSS/CPU, long-run stability and battery A/B remain open. Recheck after visual changes. No energy saving claim yet.
- Reliability: long session, repeated popup openings, suspend/resume, AC transitions, monitor hotplug, audio/network unavailable.
- Independence: isolated standalone session, notification ownership, system tray, lock screen, safe exit/recovery and installer/uninstall; no replacement of Ryoku until tested.
- Design: first panel/dock visual pass in 0.9.4; validate all five themes, contrast, narrow displays, keyboard focus and visual regression. Popup visual pass in 0.9.5; validate slider controls, scrolling, light/dark themes and performance. Further polish remains open.
- Release only after documented acceptance. 0.9.5 is stabilization, not 1.0 RC or a distribution.

- Wallpaper 0.9.8: user confirms Compatibility visibility. Image loading, persistence, both-monitor visual behavior, and resource costs remain open. 0.9.9 tray: verify registration/coexistence and app-provided menu/activation with a real StatusNotifier item; no legacy XEmbed support.

- 0.9.9 screenshot confirms four StatusNotifier items, not menu actions. 0.9.10 manual Hyprlock integration: verify prerequisites, actual lock on all monitors, successful normal password unlock, and coexistence with Ryoku. No automated idle/suspend or production security claim. Preserve system PAM and existing lock mechanisms.

- 0.9.10 user confirms all four manual lock checks on two monitors. Automatic lock, suspend, crash/recovery and broader security tests remain open. 0.9.11 nested development preview: confirm separate window, panel, dock, wallpaper, workspace/launcher, exit and intact host session/settings. Not a real display-manager session.

- 0.9.11 screenshot confirms nested panel, dock, application and widgets; cleanup and settings isolation not independently tested. 0.9.12 read-only host readiness and draft config precede any new login session registration. Confirm active DM, terminal fallback, session lifecycle, no Ryoku service collisions, and rollback before live login.

- 0.9.13: host evidence confirms SDDM wrapper delegates chosen command, Niri service has Ryoku bootstrap drop-in and key Ryoku services are target-bound. Experimental direct-Niri package prepared; installer check, actual login, terminal fallback, exit, original session return, service collisions, and removal still pending. No automatic locking/idle, portal/polkit or security-completeness claim.

- User reports 0.9.13 login and original tests successful. 0.9.14 addresses power menu and settings hub; validate UI, explicit confirmations, logout, normal authorization and cancellation. Suspend/idle, full display/input settings, cohesive visual identity, portal/polkit and complete independent desktop services remain open.

- 0.9.14 user reports Settings works; only Lock works in Power, test context not confirmed. 0.9.15 compact system menu and neutral glass styling; verify source disabled state and installed login capability probe, cancellation, logout, restart and shutdown separately. Challenge/denied is not bypassed. Visual acceptance pending.

- 0.9.15 user confirms power works; precise action coverage not specified. User rejects visual change as insufficient. 0.9.16 new top-bar layout, icon dock and actual Settings window: verify QML load, window close/reopen, all links, settings persistence, panel/dock sizing, multimonitor and visual acceptance. No performance claim.

- 0.9.17 user requests stronger top bar, logos, coordinated themes and wallpapers. Verify nested startup, artwork decoding, theme previews and switching, local image regression, menu access and both monitor widths. No actual visual acceptance or memory measurement yet.

- 0.9.17 user explicitly likes visual direction; individual theme/monitor regression cases remain open. 0.9.18 DockMotion pure math 11/11 in JS engine (not QML runtime). Verify hover/click, neighbor wave, tooltip, reset on exit, overflow scrolling, fixed exclusion zone, click-through headroom, top/bottom placement, Eco/disabled behavior, persisted toggle and PSS/CPU. Handbook added; no release claim.

- 0.9.19 targeted review and fixes; pure JS 78/78. Run audit-check and runtime regression; full security/dependency review and idle/suspend remain open.

- Earlier reported tooltip/dismissal failures were observed while the local runtime was reportedly still 0.9.18 before DNS recovery; they do not establish a 0.9.20 or 0.9.21 failure. The 0.9.21 alternative Layer Shell path was initially unverified. Check outside click, Escape, menu interactions, tooltip positions, both screen edges, no persistent overlay after close, power pending confirmation, Settings and tray. No global input monitoring. First outside click closes only; second reaches underlying app.

- 2026-11-28: user-reported 0.9.21 acceptance, 15/15 PASS. Intended runtime baseline: `88d29bb9fa2aac9b4c741763f7d7722eedf1c82b`. Local Git SHA, raw logs, exact display scales and command output were not supplied, so this is user-reported evidence, not independently reproduced or SHA-attested. No current independent SDDM login, destructive power action, suspend, security certification or performance claim follows from this report. See [acceptance report](../docs/native-v2/TEST-00921.md). Keep independent-login, recovery, portals/Polkit, notification ownership, lock/idle/suspend and performance gates open.

- 0.9.22: verify Dock hover recovery, tap/scroll, Eco explanation, both Niri configs and screenshot output, icon/switch regression across themes. Editable shortcuts and full connectivity remain release gaps.

- 2026-11-28: user reports independent Oziro 0.9.22 session acceptance: 16 PASS, 0 FAIL, 3 NOT TESTED (19 total). Intended runtime baseline b81a6c825d218d05f24d24ccb15dd33654f1385f; installed SHA and raw logs not independently supplied. Dock and touchpad checks all passed in the reported session; intermittent-wave long-duration regression remains open. Super+Shift+S passed; Print, Ctrl+Print and Alt+Print not tested. Logout/return to Ryoku and two monitors reported PASS. No security, screenshot storage/clipboard, long-run or performance certification implied. See [test record](../docs/native-v2/TEST-00922.md).

- 0.9.23: cold login icons, wave, tooltip and alternate screenshot keys reported PASS; intentionally missing icon and long-run tests still open. Network/pairing and editable shortcuts remain open.

2026-11-28: user-reported 0.9.23 native regression acceptance: 11 PASS, 0 FAIL, 0 NOT TESTED. Intended runtime baseline `b5f096ffbd841c04fb4f9f7da038e6fbc92e5f90`. Correct dock icons at login and without pin edits, three login/logout cycles, new app icons, pin/unpin, wave, tooltip, all three no-Print screenshot shortcuts and two monitors reported PASS. Installed SHA and raw logs not independently supplied; no independent reproduction, long-duration reliability, screenshot storage/clipboard or security certification implied.
See [test record](../docs/native-v2/TEST-00923.md).

- 0.9.24: Wi-Fi manager acceptance, authorization, profile save/reuse and wrong-password behavior pending. Bluetooth, shortcut manager, full network profile editing remain open.

- 0.9.25: Bluetooth discovery/pairing/connect/disconnect and notification private-bus ownership/toast/history/DND target checks pending; authenticated pairing and host-session-bus integration remain open.


## 0.9.25-command.2 — guarded ASUS controls
Added `asus-hardware.py` as a no-shell, no-sudo bridge to the supported `asusctl` client. Read-only probe checks `asusctl fan-curve --mod-profile` for Quiet/Balanced/Performance and `asusctl battery info`; the UI only enables controls when command output is parseable. Curve editing is per profile/fan, exactly eight points, temperatures 0–100 °C, raw PWM 0–255, non-decreasing temperature/duty. Save uses asusd D-Bus via asusctl, preserves the previous enable state, reads back and attempts rollback. Curve enable/disable is explicit. Battery threshold supports 20–100%, explicit save, read-back and rollback. Mutations require non-root independent Oziro session and are denied in nested preview. No direct EC/sysfs writes, no automatic changes, no fixed RPM. Probe self-test 14/14; hardware runtime not yet verified. FA507NVR support remains conditional on successful local asusctl probe; installed CLI alone is not evidence of support. User should run audit and probe, then test with an unchanged curve first before attempting a custom curve.


- 0.9.25-command.3 ASUS helper: user-reported asus-hardware.py --self-test 33/33 PASS and Python compile succeeded on 2026-12-01. This covers automated helper logic only; actual ASUS curve apply/restore, thermal behavior, battery threshold changes and QML runtime remain unverified. Do not claim hardware acceptance.
- 0.9.26-shortcuts.1: verify Niri 26.04 optional include, manager loading in independent login, add/list/remove, invalid key rejection, duplicate and reserved-key rejection, executable/argument handling, live reload, persistence after logout/login, nested-preview denial, and no changes to Ryoku/host Niri config.
