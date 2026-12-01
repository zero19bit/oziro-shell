# Oziro Festival Showcase

Oziro is a native Wayland desktop shell for the University of Tabriz Harekat Festival. The festival branch keeps the existing Niri and Quickshell architecture, Oziro theme packs, and ASUS Command Center. The supported demonstration route is the nested preview on Arch Linux.

## Run from an existing Wayland desktop

Use Niri 26.04, Quickshell 0.3.2 and Qt 6 Wayland support. The test runner used matching Qt 6.12.0 packages. Bash, D-Bus and Python 3 are required for the preview and the bundled helpers. `foot` or `kitty` with a visible graphical desktop entry is useful for showing application launch. `libnotify` supplies `notify-send` for the private-bus demo.

```bash
git clone --branch festival-showcase https://github.com/zero19bit/oziro-shell.git oziro-festival
cd oziro-festival
bash native/audit-check.sh
bash native/nested-preview.sh --notifications
```

Close the outer Niri window to leave the preview. Theme, widget and pin changes in the preview are temporary. Captures go to the preview clipboard. By default, `bash native/nested-preview.sh` leaves the preview notification provider disabled.

From a terminal within the same session, `quickshell -p "$PWD/native" ipc call oziroMenu open launcher` opens the launcher on the focused output. `controls`, `settings`, `monitor` and the other standard menus use the same command.

## Installed copy and device integrations

`bash native/install.sh` creates a separate user-owned copy when its destination is unused. It refuses to overwrite an existing installation. To start that copy in a Wayland session, use the path printed by the installer. Launch arguments support `quickshell -n -p <path>` to avoid a duplicate instance of the same configuration. `bash native/preflight.sh` checks the source inventory and a running compositor environment. Run it from inside the session being checked.

For live device capabilities the relevant providers are NetworkManager with `python-gobject` for the Wi-Fi manager, BlueZ, PipeWire with WirePlumber, UPower, `brightnessctl`, and `power-profiles-daemon`. ASUS curves and charge limits additionally require `asusctl`/`asusd` with support for the model. The shell reports missing providers on the relevant surface. [Feature inventory](FEATURES.md)

The existing independent-login tooling is experimental. `bash native/login-session-install.sh --check` inspects prerequisites without installing a session. `bash native/live-update.sh --check` requires an existing compatible installed copy. See the [security and recovery notes](SECURITY.md) before testing login or hardware changes.

## Festival material

| Deliverable | Document |
| --- | --- |
| Components, data flow and source audit | [Architecture](ARCHITECTURE.md) |
| Implemented workflows and provider limits | [Features](FEATURES.md) |
| Tests and screenshots | [Test report](TEST-REPORT.md) |
| Native desktop captures | [Screenshot gallery](screenshots/README.md) |
| Startup, memory and CPU | [Performance](PERFORMANCE.md) |
| Permissions, safety and recovery | [Security](SECURITY.md) |
| Live run and presentation outline | [Demo script](DEMO-SCRIPT.md) |
| Changes from the prototype | [Release notes](RELEASE-NOTES.md) |
