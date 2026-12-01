# 0.9.26-festival.1

The festival edition builds on `580d4e5` in the native v2 history. It keeps the existing Oziro visual identity and Niri session foundation.

- The panel opens a calendar and the StatusNotifier tray. The wallpaper opens a desktop context menu with Niri area capture.
- The launcher groups graphical desktop entries, links Favorites to dock pins and remembers recent launches for the running shell. Pins can be reordered by dragging when the dock fits on screen.
- Control Center observes Wi-Fi and Bluetooth service state and controls microphone mute via the default PipeWire source. Power source uses native UPower events whenever the provider is ready.
- Settings gains notification preferences and a festival About page. Widgets preserve user order. Notification history includes category hints, and Do Not Disturb suppresses pending toasts.
- System Monitor reads Linux CPU, memory, storage and supported DRM data on demand.
- Install and preflight inventories cover the shortcut and ASUS helpers. The ASUS mutation path serializes operations, verifies recovery data and lets in-flight work finish when the window closes.
- The Arch runner exercises the nested Niri shell with the native Quickshell package. See the [test report](TEST-REPORT.md) for the verification scope and the [demo script](DEMO-SCRIPT.md) for the stage run.

## Runtime and assets

The tested runtime uses Niri 26.04, Quickshell 0.3.2 and Qt 6.12.0. The edition uses the existing Oziro icon and wallpaper assets checked into `native/`. The gallery contains screenshots from the native test session. Platform tools come from the corresponding Arch packages.
