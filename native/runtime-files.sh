#!/usr/bin/env bash
# Common payload for source installs, the live updater and package builds.
# Keep shell.qml last so file watchers observe it after its dependencies.
oziro_runtime_files=(
    Chip.qml MenuRow.qml StatusButton.qml OziroTooltip.qml ShellPopup.qml PanelChip.qml
    AccentSlider.qml SectionLabel.qml QuickToggle.qml Preferences.qml NiriBackend.qml
    WindowModel.js Dock.qml DockIcon.qml DockMotion.js LauncherModel.js dock-apps.svg
    dock-settings.svg TopBar.qml Launcher.qml CalendarCenter.qml DesktopMenu.qml
    ControlCenter.qml WifiCenter.qml wifi-manager.py BluetoothCenter.qml ThemeStudio.qml
    WallpaperPolicy.js ThemeIdentity.js oziro-mark.svg wallpaper-midnight.svg
    wallpaper-graphite.svg wallpaper-aurora.svg wallpaper-porcelain.svg WallpaperCenter.qml
    WallpaperSurface.qml EnergyEngine.qml EnergyPolicy.js EnergyCenter.qml FanCenter.qml
    fan-status.py asus-hardware.py WidgetRegistry.js WidgetCenter.qml SystemMonitor.qml
    system-monitor.py TrayCenter.qml SettingsCenter.qml ShortcutCenter.qml shortcuts.py
    PowerCenter.qml power-action.sh LockCenter.qml oziro-lock.conf lock-session.sh
    energy-status.sh power-sample.sh SystemControls.qml system-controls.sh power-provider.py
    PowerDetails.qml WorkspacesCenter.qml ActivityGraph.qml MonitorModel.js SettingsDirectory.js
    AudioCenter.qml session-supervisor.sh ScreenshotCenter.qml screenshot-capture.py
    WelcomeCenter.qml ClipboardCenter.qml ClipboardBackend.qml clipboard-ingress.py AppearanceProfile.js
    ApplicationsCenter.qml package-browser.py DisplayCenter.qml display-trial.py InputCenter.qml input-profile.py
    OziroPalette.qml OziroSelect.qml OziroTextField.qml
    NotificationBackend.qml NotificationCenter.qml NotificationToast.qml session-candidate.kdl
    runtime-files.sh shell.qml
)
oziro_user_tools=(
    nested-preview.sh nested-preview.kdl session-readiness.sh login-session.sh
    login-session-install.sh oziro-preview.desktop notification-test.sh doctor.sh benchmark.sh
    measure.sh preflight.sh
)
