# Festival test report

## Automated and static verification

| Check | Result | Scope |
| --- | --- | --- |
| `python -m py_compile native/*.py native/tests/*.py` | Pass | Python syntax |
| `python -m unittest discover -s native/tests` | 8/8 | CPU and RAM parsing, DRM capability handling, installer inventory, competing ASUS transactions and symlinked recovery files |
| `node --test native/tests/desktop-models.test.cjs` | 9/9 | Launcher categories, recent order, pin movement, dock geometry, appearance, widget order, energy and window model |
| `bash native/audit-check.sh` | Pass | Bash parsing, denial of preview mutations and simulated provider helpers |
| Helper self-tests | 91/91 | Wi-Fi 24, fan telemetry 17, ASUS 33, shortcuts 17. Hardware calls are not exercised by these checks. |
| ShellCheck 0.10.0, error severity | Pass | Runtime and smoke-test Bash scripts |
| `qmllint` 6.12.0 with Quickshell type metadata | Pass with warnings | Native QML and imported JS. Warnings include dynamic `var` bindings and Quickshell types provided at runtime. |
| `niri validate` 26.04 | Pass | Both Niri configs. The empty test account reports the optional shortcuts include as missing. |
| Qt preference fixture | Pass | Actual Preferences component writes and rereads theme, dock pins, ordered widgets and Do Not Disturb in an isolated state directory. |
| Native preflight | Pass on nested Arch runner | Running Quickshell, Wayland and Niri IPC. Hardware-provider warnings are expected in the disposable runner. |
| User installer | Pass in isolated XDG data directory | Runtime, ASUS and shortcuts files copied. A second installation refused to overwrite the destination. |
| `bash native/live-update.sh --check` | Requires installed copy | This check refused the pristine environment because its compatible installed-login payload was absent. |

The workflow builds a private session on an Arch archive snapshot with Niri 26.04, Quickshell 0.3.2 and compatible Qt 6.12.0 packages. It creates a real Wayland client connection through the nested compositor using a virtual X11 display and software rendering. [Festival Wayland runs](https://github.com/zero19bit/oziro-shell/actions/workflows/festival-wayland.yml?query=branch%3Afestival-showcase)

## Nested Wayland acceptance

The integrated run at `349cedb` passed launch and compositor IPC, wallpaper context click, graphical launcher search and execution, pin creation and reordering through pointer input, keyboard workspace navigation and close, and popup or window loading for the calendar, Control Center, Wi-Fi, Bluetooth, Settings, Theme Studio, widgets, System Monitor, tray, shortcuts and energy. [Passing Wayland run and evidence archive](https://github.com/zero19bit/oziro-shell/actions/runs/46766659521)

The smoke test also verified freedesktop notification ownership in the private bus and exactly one retained message after a soft reload. Preview preferences were absent on disk at the end of the run. The separate Qt preference fixture exercised writes and a fresh load with a private test configuration. [Runtime screenshots](screenshots/README.md)

A second passing run at `8257ef9` rehearsed the stage gestures. The screenshots show Niri's area-selection UI opened from the desktop context menu, Aurora applied across the desktop and Theme Studio, the read-only Command Center, and two history entries with Do Not Disturb enabled after reload. CPU and RAM readings were visible in System Monitor. The QML diagnostic gate found no failed component loads, binding loops or JavaScript exceptions. Qt Wayland emitted text-input focus warnings during several window transitions. [Passing rehearsal and captured evidence](https://github.com/zero19bit/oziro-shell/actions/runs/46767176548)

## Target-machine acceptance

The remote runner has no physical Wi-Fi, Bluetooth, audio, backlight, GPU telemetry or battery provider. Before showing any hardware change on stage, verify the provider's actual state and its failure feedback on the FA507NVR in a disposable test session. Leave curve and charge-threshold experimentation out of the festival presentation until read-back and restoration are verified there.

| Still to exercise on the demonstration machine | Evidence to collect |
| --- | --- |
| Wi-Fi, Bluetooth and microphone | Visible service state, safe connect/disconnect and mute transitions. Use a disposable hotspot and device for connection tests. |
| UPower, brightness and profiles | Charger transitions, correct battery state, backlight and profile read-back, recovery when a provider disappears. |
| ASUS controls | Read-only telemetry first. Exact current curve, enabled state and verified restore on supported provider versions. |
| Independent login and recovery | Login/logout, return to the existing desktop, lock, suspend boundaries and update/rollback using the supported installed copy. |
| Real displays and longer sessions | Multiple outputs, scale and hotplug, dock focus and overflow, notification ownership over time and long-run memory. |

Keep the tested workflow SHA, runtime versions and date with any new evidence. Report session type and whether the operation was a simulation or used physical hardware.
