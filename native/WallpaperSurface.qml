import QtQuick
import Quickshell
import Quickshell.Wayland

PanelWindow {
    id: win
    required property var prefs
    signal openMenu(point position)
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: win.prefs.wallpaper.layer === "bottom" ? WlrLayer.Bottom : WlrLayer.Background
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    WlrLayershell.namespace: "oziro-wallpaper"
    color: win.prefs.wallpaper.color
    TapHandler {
        acceptedButtons: Qt.RightButton
        onTapped: eventPoint => win.openMenu(eventPoint.position)
    }
    Image {
        anchors.fill: parent
        visible: status === Image.Ready
        source: win.prefs.wallpaperUrl
        asynchronous: true
        cache: false
        sourceSize.width: 1920
        sourceSize.height: 1080
        fillMode: win.prefs.wallpaper.fit === "contain" ? Image.PreserveAspectFit : Image.PreserveAspectCrop
        onStatusChanged: if (status === Image.Error) console.warn("Oziro wallpaper: local image could not be loaded; using solid color")
    }
}
