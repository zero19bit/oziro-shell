# Oziro native architecture

```mermaid
flowchart TD
    Entry["Session entry point"] --> Niri["Niri compositor"]
    Entry --> Bus["Private session D-Bus"]
    Niri <-->|Events and typed actions| Shell["Quickshell shell"]
    Shell --> Output["Panel, dock and wallpaper per output"]
    Shell --> Views["On-demand apps and menus"]
    Shell --> Prefs["Versioned XDG preferences"]
    Views --> Adapter["System and hardware adapters"]
    Bus --> Desktop["Notifications and activated desktop services"]
    Adapter --> Providers["NetworkManager, BlueZ, PipeWire, UPower, asusd, PPD"]
```

| Module | Interface | Lifecycle |
|---|---|---|
| `shell.qml` and `ShellPopup.qml` | Surface navigation, focus and per-screen lifetime | An output owns its panels and popup loader. The shell moves the active transient surface when another output opens one. |
| `NiriBackend.qml` and `WindowModel.js` | Typed Niri IPC and compact window/workspace objects | One event subscription with reconnect. A bounded request socket carries actions and replies. |
| `LauncherModel.js` and the dock | Desktop entry IDs, search, pins and recent launch IDs | Quickshell indexes Freedesktop desktop entries. Both surfaces use the same persistent pin list. |
| `Preferences.qml` | Version 1 JSON, validation and atomic save | Input, layout, hardware recovery and user preview-release state have their own stores. The nested preview has no preference path. |
| `ThemeIdentity.js` and `AppearanceProfile.js` | Stable theme IDs, design tokens and portable appearance profiles | Theme assets are local. Import validates a bounded document before committing the appearance state. |
| `SystemControls.qml` and the connectivity views | Quickshell provider bindings, explicit service writes and status | NetworkManager, BlueZ and PipeWire deliver live provider state. Audio tracks the additional device and application nodes while its own page is open. |
| `power-provider.py` | Typed system D-Bus reads, ASUS policy, kernel profile, EPP and charge thresholds | Snapshots run on demand. PPD writes bind to the answering bus owner and read back the active profile. Simultaneous ASUS and PPD ownership selects read-only control. |
| `asus-hardware.py` and `fan-status.py` | Read-only telemetry, vendor-controlled hardware changes and recovery | Fixed-duty changes preserve the original curve before any requested vendor write. Per-user runtime locking serializes changes. |
| `system-monitor.py` | Bounded Linux resource samples with per-device and per-process identity | Timer runs while the System Monitor is visible. Process enumeration is active on its process page. |
| `display-trial.py` | Niri output modes, position, scale and rotation | A separate unprivileged 20-second watchdog reverts an unconfirmed trial in the same compositor session. |
| `input-profile.py` and `shortcuts.py` | Validated Niri includes in the Oziro user configuration | User writes require independent Oziro login. Niri reads the includes and reloads them. |
| `ClipboardBackend.qml` and `NotificationBackend.qml` | Bounded session memory and event streams | Clipboard collection requires opt-in. Notification service ownership is session-local and history survives soft reload. |
| `runtime-files.sh` and `packaging/` | Shared source payload, package, preview store, live image | Arch builds consume a pinned Git tree. Unprivileged preview activation atomically switches a revision pointer. |

Power profiles, fan curves and Oziro rendering effects have distinct controls and state. Oziro delegates authorization to the owner of each system action. The private session environment publishes display variables on its own D-Bus transport so supported services can activate with access to the intended compositor. [Security boundaries](../festival-hybrid/SECURITY.md)

The legacy React and Rust runtime remains in the source tree. Its package and autostart target the legacy shell. Native releases use only the native payload and documented platform dependencies. [Repository audit](REPOSITORY-AUDIT.md)
