# Oziro Festival Showcase architecture

## Repository baseline

The festival branch starts at [`580d4e5`](https://github.com/zero19bit/oziro-shell/commit/580d4e58263a8bf63c96fef54930a2ffaf414251) on `oziro-v2-native-prototype`. The audit found three remote branches. `main` was an ancestor of the prototype (70 additional prototype commits). `codex/production-readiness` had six independent legacy build, packaging and session commits. The festival uses the native prototype and its history. No remote `festival-showcase` branch existed at baseline.

The baseline contains the ASUS test-scope fix `86a7b39`, transactional fan backup and restore `c78cbe9`, case-insensitive fan matching and Manual Duty sizing `626bddc`, and Command Center integration `e8c1105`. The workspace began with a fresh remote clone. Unpublished changes on the development laptop were outside the audit.

## Runtime map

```mermaid
flowchart TD
  S[Oziro session] --> N[Niri compositor]
  S --> Q[Quickshell ShellRoot]
  N <-->|Wayland and IPC| Q
  Q --> P[Panel, wallpaper and dock per output]
  Q --> L[On-demand menus and windows]
  Q --> F[Local preferences]
  L --> D[Desktop entries and session services]
  L --> H[System services and hardware helpers]
  Q --> B[Private notification bus]
```

| Area | Source and responsibility |
| --- | --- |
| Entry points | `shell.qml` owns shared runtime state and output lifecycles. `nested-preview.sh` starts a windowed Niri with private D-Bus and temporary settings. `login-session.sh` starts the independent experimental login after logind and existing-session checks. |
| Shell and navigation | `TopBar`, `Dock`, `DockIcon`, `Launcher`, `ShellPopup`, `OziroTooltip` and `WallpaperSurface` use Quickshell windows and Niri events. `NiriBackend`, `WindowModel.js` and `DockMotion.js` keep state and geometry separate from delegates. |
| Settings and appearance | `Preferences` validates version 1 JSON and uses atomic `FileView` writes. `SettingsCenter`, `ThemeStudio`, `WallpaperCenter`, `ThemeIdentity.js` and `WallpaperPolicy.js` handle appearance, user preferences and local images. |
| Controls | `ControlCenter` and `SystemControls` connect to the default PipeWire node and bounded system queries. `WifiCenter` delegates NetworkManager operations to `wifi-manager.py` over D-Bus. `BluetoothCenter` uses the Quickshell BlueZ adapter. `TrayCenter` uses StatusNotifier items. |
| Power and ASUS | `EnergyEngine` and `EnergyPolicy.js` supply power source and rendering policy. `EnergyCenter`, `PowerCenter` and `LockCenter` expose diagnostics, logind actions and Hyprlock. `FanCenter`, `fan-status.py` and `asus-hardware.py` expose read-only sensors and guarded `asusctl` operations. |
| Productivity | `ShortcutCenter` and `shortcuts.py` own the Oziro-only Niri include. `WidgetCenter` uses `WidgetRegistry.js` and bounded declarative manifests. `NotificationBackend`, `NotificationCenter` and `NotificationToast` track freedesktop notifications in memory. Niri owns the screenshot shortcuts. |
| Shared controls and assets | `Chip`, `MenuRow`, `QuickToggle`, `StatusButton`, `PanelChip`, `AccentSlider` and `SectionLabel` take shared theme values. Wallpaper art, dock icons and the Oziro mark ship locally. |
| Deployment and verification | `install.sh`, `login-session-install.sh` and `live-update.sh` have distinct allowlists. `doctor.sh`, `preflight.sh`, `audit-check.sh`, `notification-test.sh`, `measure.sh`, `benchmark.sh` and `session-readiness.sh` provide checks and measurements. |

The React/TypeScript frontend and the Rust core/GTK host are the earlier architecture. The festival runtime needs the `native/` payload, Niri and Quickshell 0.3.2.

## Findings at baseline

- The user installer omitted the shortcut manager, and the login installer omitted `asus-hardware.py`, which Command Center invokes. The latter also made removal reject installations that had received the helper through live update.
- The launcher ranked apps alphabetically and offered search and dock pins. There was no category filter or recent list. Widget normalization always restored registry order.
- The panel clock opened Widgets. Its wallpaper could not receive a desktop context click. Niri already owned the working screenshot bindings, so an on-screen entry can reuse Niri.
- Quick settings queried both radios on open and after actions. The Bluetooth manager already had an event-driven adapter. Audio output had tracking but there was no microphone control. Power-source reconciliation started a CLI watcher even when native UPower events were available.
- Native audit passed at `580d4e5`. The helper checks yielded Wi-Fi 24/24, fan telemetry 17/17, ASUS 33/33 and shortcuts 17/17. `preflight.sh` reported missing Wayland, an IPC socket and Quickshell in the initial executor environment. `live-update.sh --check` reported no compatible installed copy.

## Festival changes to the runtime map

- Top bar and Control Center share Quickshell's native Wi-Fi and Bluetooth state. The PipeWire microphone tracker lives in the Control Center popup. Backlight and system profile queries use the bounded existing helper.
- UPower readiness and events drive the shared power state. A read-only D-Bus query is available when the native device is not ready. Linux desktop power permission remains with logind.
- The shell routes panel, dock, wallpaper and user-level `oziroMenu` IPC requests to the same menu loader. The focused workspace identifies the output for IPC requests. Niri receives typed workspace, window focus and area screenshot requests via its existing socket.
- The launcher model reads graphical desktop entry metadata and shares favorites with the dock's ordered pins. Preferences keep pin and widget order and Do Not Disturb using the original JSON version. Recent launches, window state and notifications stay in memory.
- System Monitor samples `/proc` while its window is visible and queries root storage and DRM inventory on open and refresh. Fan controls continue through `asusctl`; the runtime lock serializes bridge mutations across windows.

The provider APIs and screenshot options are described in [Quickshell's versioned type reference](https://quickshell.org/docs/v0.3.2/types/) and [Niri's IPC documentation](https://github.com/niri-wm/niri/wiki/IPC).
