# Oziro Full repository audit

## Baseline and preservation

The audit used the GitHub refs and a clean source checkout on 2026-12-02. It covered the tracked tree, native runtime and deployment entry points, the five native release/status documents, existing tests and the workflows and assets on the festival branch.

| GitHub ref | Tip at audit | Role |
|---|---|---|
| `main` | `728ce9162b98` | Rust services and GTK/WebKit host, with a React/TypeScript shell |
| `codex/production-readiness` | `8493a5f53393` | Six independent legacy-host packaging, supervision and CI commits. See [open PR #1](https://github.com/zero19bit/oziro-shell/pull/1). |
| `oziro-v2-native-prototype` | `580d4e58263a` | Niri and Quickshell development with ASUS and Oziro-only shortcut fixes |
| `festival-showcase` | `cc040e7cbcbc` | Prototype plus integrated festival features, tests and measured nested Wayland evidence |

GitHub had no tags, releases, `festival-hybrid` or `festival-full` at audit. The isolated `festival-full` worktree starts from `cc040e7cbcbc`. Its native runtime is identical to the native runtime in the successful [rehearsal at 8257ef9](https://github.com/zero19bit/oziro-shell/actions/runs/46767176548). The legacy PR's non-root build practice is applicable. Its PKGBUILD and autostart target the GTK/WebKit host and would install the wrong runtime for this branch.

The existing local `festival-showcase` tip `290a18e0584e` and the GitHub tip have different commits and identical trees. Both histories are retained. The local worktree was clean, and its `FanCenter.qml` and the workspace's isolated installed copy matched the GitHub blob. FanCenter changes on the target laptop outside these copies remain unavailable for comparison. Compare or preserve those changes before replacing any installed copy.

## Dependency map

```mermaid
flowchart TD
    Entry["Preview or Oziro login"] --> Niri["Niri compositor"]
    Entry --> Bus["Session D-Bus"]
    Niri <-->|Wayland, IPC| Shell["Quickshell ShellRoot"]
    Shell --> Surface["Panel, dock, wallpaper per output"]
    Shell --> Tools["On-demand menus and apps"]
    Shell --> Prefs["Validated XDG preferences"]
    Tools --> Services["Desktop service APIs"]
    Tools --> Hardware["Bounded hardware helpers"]
    Bus --> Notifications["Notification and tray services"]
    Services --> Providers["NetworkManager, BlueZ, PipeWire, UPower"]
    Hardware --> System["asusd, profile providers, procfs and sysfs"]
```

| Layer | Source | Dependencies and ownership |
|---|---|---|
| Session | `nested-preview.sh`, `login-session.sh`, Niri KDL | Niri 26.04, Wayland, D-Bus, Bash, logind and an installed terminal. Login and preview use different permission modes and private session buses. |
| Desktop | `shell.qml`, `NiriBackend.qml`, `TopBar.qml`, `Dock.qml`, `WallpaperSurface.qml` | Qt 6 and Quickshell 0.3.2, Niri IPC events, Wayland layer shell. One long-lived compositor state adapter. |
| Applications | `Launcher.qml`, `LauncherModel.js`, `WindowModel.js` | Quickshell desktop entries and compositor app IDs. The dock uses the same pin order. |
| Settings and design | `Preferences.qml`, `ThemeIdentity.js`, `ThemeStudio.qml`, shared controls | Version 1 XDG state JSON via atomic `FileView`; checked-in Oziro assets and palettes. |
| System | `SystemControls.qml`, `WifiCenter.qml`, `BluetoothCenter.qml`, `EnergyEngine.qml` | PipeWire/WirePlumber, BlueZ, NetworkManager through Quickshell and PyGObject, UPower, optional `brightnessctl` and `powerprofilesctl`. |
| Hardware | `FanCenter.qml`, `fan-status.py`, `asus-hardware.py`, `system-monitor.py` | Linux procfs/sysfs reads, optional ASUS D-Bus via `asusctl`. Fan writes use the vendor service and a per-user mutation lock. |
| Notification and widgets | `NotificationBackend.qml`, `TrayCenter.qml`, `WidgetRegistry.js` | Freedesktop Notifications and StatusNotifier, bounded in-memory history and data-only widget definitions. |
| Distribution | `install.sh`, `login-session-install.sh`, `live-update.sh`, `preflight.sh` | User copy and experimental login copy use duplicated inventories. Existing live update publishes individual files and has a file backup. |
| Tests | `native/tests/`, `audit-check.sh`, festival Wayland workflow | Python, Node.js, Arch userspace, Xvfb, software rendering, real nested Niri and Quickshell. |

## Feature and risk inventory

| Area | Baseline evidence | Engineering gap |
|---|---|---|
| Shell, dock, launcher, workspace focus | Nested Wayland runs exercised IPC, context click, graphical app search/launch, pin reordering and workspace movement. Launcher has categories and session recency. | Named workspace and window-layout controls, launcher search history, cold-login and real output hotplug still need coverage. |
| Panels, tray, popups and theming | Festival rehearsal captures rendered menus and live Aurora. A Qt fixture round-tripped settings. Tray renders available StatusNotifier items. | Physical tray actions, touchpad/tooltip edge cases, localization, complete display and input settings. |
| Wi-Fi, Bluetooth, audio, battery | Wi-Fi scanning/join uses NetworkManager with secrets through stdin. BlueZ and PipeWire expose basic controls. Power source uses native UPower. | Target device acceptance, authenticated Bluetooth workflows, multiple audio devices, Ethernet and provider disconnect/recovery. |
| Notifications | Nested private D-Bus owner, exactly one retained notification after QML reload, history with Do Not Disturb. | Real login portal and session-service integration, lock-screen privacy and long-running ownership. |
| Command Center and Energy | Live read-only sensor and capability rendering. Existing curve actions have transaction and restoration logic. | Provider-specific power attribution, ASUS target-machine writes and recovery. |
| System Monitor | Visible, periodic CPU/RAM samples with root-disk and DRM inventory. | Disk activity, network throughput, process search, sustained-load benchmarks. |
| Widgets and screenshots | Registry validation, order and native Niri capture actions. | Developer documentation, file import/export boundaries and dedicated capture workflow. |
| Install and recovery | Existing isolated copy, guarded login, manual lock and live-update checks. | Native Arch package, atomic release installation, signed channel, VM login/lock/suspend/rollback acceptance, distribution image. |

The Rust/React and native implementations overlap at the product level. Keep the native entry points authoritative and avoid a second runtime dependency. Keep the Niri adapter, application models, QML views, validators and provider Python helpers independent. Consolidate payload inventories before packaging. The Oziro branch does not carry the license file proposed by the legacy PR. Establish the release license before distributing through an external package repository.

## Historical regressions and initial results

- `86a7b39` is an ancestor and `self_test()` still declares the test doubles global before saving them. The current isolated self-test returned **33/33**. Python compilation passed.
- `626bddc` still supplies content-driven Manual Fixed Duty height and case-insensitive fan matching. `c78cbe9` backs up the old curve and requires matching read-back. The showcase changes serialize writes, prevent editing a curve with an outstanding restore and delay unloading the action window until a write completes.
- The exact `python -I native/asus-hardware.py restore-previous-curve quiet cpu` entry point reproduced **Manual fan backup file contains an invalid profile or fan** against a temporary version-1 backup with key `quiet|CPU`. The PATH contained a sentinel `asusctl` and it received zero calls. CLI token normalization already worked; disk-key validation rejected alternative casing. This failure can be repaired within backup parsing.
- The Control Center reads and writes the PPD view through `powerprofilesctl`; Command Center also reads the kernel ACPI string. No independent ASUS active profile or CPU EPP is reported. The FA507NVR report that two active daemons competed is historical hardware evidence. Oziro needs separate readings and conservative write gating.
- `bash native/audit-check.sh` passed (Wi-Fi 24/24, fan telemetry 17/17, ASUS 33/33, shortcuts 17/17); Python unittest 8/8 and Node test 9/9 passed. The plain executor preflight reached Bash/inventory checks and lacked an active Wayland session. The inherited Arch rehearsal preflight passed inside Niri.
- `bash native/live-update.sh --check` returned `Unsafe or missing installation` in the clean executor. This command requires a compatible root-owned login install.

The [historical checklist](../../native/RELEASE-CHECKLIST.md) distinguishes user-reported login, cold icons, screenshots and multiple monitors from the nested test coverage. No physical Wi-Fi or Bluetooth devices, battery, ASUS curves, backlight, suspend or display-manager login were exercised in this audit.

## Release priorities

1. Cover backup restoration and profile authority independently with fixtures. Preserve preview write guards.
2. Expand existing Niri and system-provider interfaces with bounded requests and on-demand views. Reuse Quickshell signals and the existing design tokens.
3. Use a package-managed native session and qualify upgrades, rollback and power transitions in a disposable VM. Keep ordinary application and package operations within the user's existing authorization boundaries.
4. Record stage and physical-device acceptance separately. Advance the release gate based on measured results.
