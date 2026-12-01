#!/usr/bin/env bash
# Installs an isolated user copy; never touches compositor configs or autostart.
set -euo pipefail
[[ $(id -u) -ne 0 ]] || { echo "Do not run as root." >&2; exit 1; }
src="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
data="${XDG_DATA_HOME:-$HOME/.local/share}"
[[ "$data" == /* ]] || { echo "XDG_DATA_HOME must be absolute" >&2; exit 1; }
dest="$data/oziro-shell/v2"
if [[ -e "$dest" || -L "$dest" ]]; then
  echo "Refusing to overwrite $dest. Use the source tree for testing or move the existing copy first." >&2
  exit 1
fi
command -v quickshell >/dev/null || { echo "Install quickshell from Arch Extra first." >&2; exit 1; }
umask 077
mkdir -p -- "$(dirname -- "$dest")"
mkdir -- "$dest"
for f in shell.qml Chip.qml MenuRow.qml StatusButton.qml OziroTooltip.qml ShellPopup.qml PanelChip.qml AccentSlider.qml SectionLabel.qml QuickToggle.qml Preferences.qml NiriBackend.qml WindowModel.js Dock.qml DockIcon.qml DockMotion.js LauncherModel.js dock-apps.svg dock-settings.svg TopBar.qml Launcher.qml CalendarCenter.qml DesktopMenu.qml ControlCenter.qml WifiCenter.qml wifi-manager.py BluetoothCenter.qml ThemeStudio.qml WallpaperPolicy.js ThemeIdentity.js oziro-mark.svg wallpaper-midnight.svg wallpaper-graphite.svg wallpaper-aurora.svg wallpaper-porcelain.svg WallpaperCenter.qml WallpaperSurface.qml EnergyEngine.qml EnergyPolicy.js EnergyCenter.qml FanCenter.qml fan-status.py asus-hardware.py WidgetRegistry.js WidgetCenter.qml SystemMonitor.qml system-monitor.py TrayCenter.qml SettingsCenter.qml ShortcutCenter.qml shortcuts.py PowerCenter.qml power-action.sh LockCenter.qml oziro-lock.conf lock-session.sh nested-preview.sh nested-preview.kdl session-readiness.sh session-candidate.kdl login-session.sh login-session-install.sh oziro-preview.desktop energy-status.sh power-sample.sh SystemControls.qml system-controls.sh NotificationBackend.qml NotificationCenter.qml NotificationToast.qml notification-test.sh doctor.sh benchmark.sh measure.sh preflight.sh; do
  install -m 600 -- "$src/$f" "$dest/$f"
done
printf 'Installed experimental user copy: %s\nRun: quickshell -p %q\n' "$dest" "$dest"
