import QtQuick
import QtQuick.Layouts

ShellPopup {
    id: win
    signal openLauncher()
    signal openSettings()
    signal openWallpaper()
    signal openWidgets()
    signal openAppearance()
    signal openDisplay()
    signal openWorkspaces()
    signal openScreenshots()
    signal reloadShell()
    signal captureArea()
    menuWidth: 250
    menuHeight: 382

    Rectangle {
        x: win.bodyX; y: win.bodyY; width: win.bodyWidth; height: win.bodyHeight
        color: win.prefs.popupColor; border.color: win.prefs.outline; radius: 14
        focus: true
        Keys.onEscapePressed: win.dismiss()
        ColumnLayout {
            anchors.fill: parent; anchors.margins: 8; spacing: 3
            MenuRow { Layout.fillWidth: true; prefs: win.prefs; label: "Applications"; onActivated: win.openLauncher() }
            MenuRow { Layout.fillWidth: true; prefs: win.prefs; label: "Change wallpaper"; onActivated: win.openWallpaper() }
            MenuRow { Layout.fillWidth: true; prefs: win.prefs; label: "Widgets"; onActivated: win.openWidgets() }
            MenuRow { Layout.fillWidth: true; prefs: win.prefs; label: "Capture area"; enabled: win.prefs.canCapture; onActivated: win.captureArea() }
            MenuRow { Layout.fillWidth: true; prefs: win.prefs; label: "System settings"; onActivated: win.openSettings() }
            MenuRow { Layout.fillWidth: true; prefs: win.prefs; label: "Display settings"; onActivated: win.openDisplay() }
            MenuRow { Layout.fillWidth: true; prefs: win.prefs; label: "Theme Studio"; onActivated: win.openAppearance() }
            MenuRow { Layout.fillWidth: true; prefs: win.prefs; label: "Workspaces"; enabled: win.prefs.compositorReady; onActivated: win.openWorkspaces() }
            MenuRow { Layout.fillWidth: true; prefs: win.prefs; label: "Screenshot Center"; onActivated: win.openScreenshots() }
            MenuRow { Layout.fillWidth: true; prefs: win.prefs; label: "Reload shell"; onActivated: win.reloadShell() }
            Item { Layout.fillHeight: true }
        }
    }
}
