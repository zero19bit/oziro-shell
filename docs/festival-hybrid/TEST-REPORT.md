# Testing and evidence

| Test category | Result |
|---|---|
| Static | Bash syntax, all native Python sources, Niri session and preview configuration, payload consistency and QML parse diagnostics passed in the Arch runner. Qt's static analysis still reports import/type inference and unqualified-access warnings, which are kept in the artifact. |
| Automated | 35 Python tests and 15 JavaScript tests. The helper checks passed at Wi-Fi 24/24, fan telemetry 17/17, ASUS 33/33 and shortcuts 17/17. |
| Synthetic provider integration | A real private D-Bus instance carries reads and writes to a synthetic PPD service. ASUS fixed-duty/restore and display rollback use controlled fixtures. |
| Real nested Wayland | Niri 26.04, Quickshell 0.3.2 and Qt 6.12.0. Launcher execution, dock pin/reorder, left-dock placement and tooltip, keyboard workspace navigation, typed window movement and floating, native screenshot capture, menu lifecycles, private-bus notifications and marked-sensitive clipboard filtering passed. |
| Device and package reads | Pacman queries the actual Arch CI database. The test verifies nested package and display write denial. The Qt preference fixture writes and reloads a separate state directory. |
| Preview installation | Two native revisions were staged and activated using a temporary XDG directory. Rollback selected the previous revision. The source copy installer also refused to replace its destination on a second invocation. |
| Arch package | Non-root package build, archive inventory, standard desktop entry and signed build provenance passed. |
| Virtual machine | On the live build at `4a74389`, QEMU booted from the ISO without a disk or network. Niri reported the active `Virtual-1` output and all three Oziro surfaces. The visible frame confirms the top panel, dock and wallpaper at 1440 × 900. |
| Real hardware | The runner has virtual graphics and lacks target Wi-Fi, Bluetooth, battery, backlight and ASUS devices. Physical acceptance is pending. |

The developer preflight needs an active Oziro/Niri session and passed inside nested Wayland. `bash native/live-update.sh --check` reported a missing compatible experimental login payload in the clean executor. That check will be meaningful on an installed copy.

## Captures and raw material

- The selected `a78e5ed` Wayland run includes live screenshots, compositor and Qt logs, measurement samples and test output. [Wayland run](https://github.com/zero19bit/oziro-shell/actions/runs/46816808649) · [Download captures and logs](https://github.com/zero19bit/oziro-shell/actions/runs/46816808649/artifacts/15572399137)
- The Arch artifact includes the exact source SHA, package manifest, session entry and checksum file. [Package and attestation run](https://github.com/zero19bit/oziro-shell/actions/runs/46816808646) · [Download package](https://github.com/zero19bit/oziro-shell/actions/runs/46816808646/artifacts/15574076148)
- The live artifact includes an ISO, SHA-256 digest and source commit. The guest log and framebuffer are stored separately. [QEMU build and boot](https://github.com/zero19bit/oziro-shell/actions/runs/46816447337) · [Live ISO](https://github.com/zero19bit/oziro-shell/actions/runs/46816447337/artifacts/15573417497) · [VM evidence](https://github.com/zero19bit/oziro-shell/actions/runs/46816447337/artifacts/15573772309)
- The initial live image reached the guest login but did not satisfy the Oziro GUI marker in QEMU. The build and guest logs are retained with the earlier run. [Initial live image evidence](https://github.com/zero19bit/oziro-shell/actions/runs/46810235775)

### Selected runtime screenshots

![Oziro desktop and vertical dock tooltip](screenshots/dock-left-tooltip.webp)

[Control Center](screenshots/controls.webp) · [System Monitor](screenshots/monitor.webp) · [Display controls](screenshots/display.webp) · [Aurora theme preview](screenshots/aurora.webp) · [Live desktop in QEMU](screenshots/qemu-desktop.webp)

The [historical regression report](../full-engineering/REGRESSION-REPORT.md) connects earlier user-reported issues to current coverage. The [target acceptance run](../full-engineering/TARGET-ACCEPTANCE.md) covers the remaining hardware and installed-session workflows.
