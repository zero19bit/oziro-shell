import QtQuick
import QtQuick.Controls
import Quickshell

FocusScope {
    id: icon
    required property var prefs
    required property string title
    required property string iconName
    property url customSource: ""
    property bool running: false
    property bool selected: false
    property bool inverted: false
    property bool vertical: false
    property real waveFactor: 0
    property real dragOffset: 0
    property bool reordering: false
    readonly property bool animated: prefs.dockMagnification && !prefs.eco
    readonly property real lift: (inverted ? 1 : -1) * (2 + waveFactor * 10)
    // Checked lookup returns an empty URL instead of Quickshell's missing texture.
    readonly property url fallbackSource: Qt.resolvedUrl("dock-apps.svg")
    readonly property string checkedIcon: iconName ? Quickshell.iconPath(iconName, true) : ""
    signal activated()
    width: prefs.dockIconSize; height: prefs.dockIconSize
    activeFocusOnTab: enabled
    z: reordering ? 2 : waveFactor
    Keys.onReturnPressed: { if (enabled) activated(); }
    Keys.onSpacePressed: { if (enabled) activated(); }
    Accessible.role: Accessible.Button
    Accessible.name: title
    Accessible.onPressAction: { if (enabled) activated(); }
    property bool tipReady: false
    readonly property bool wantsTip: hover.hovered && !reordering && enabled && icon.prefs.openMenuCount === 0
    onWantsTipChanged: {
        tipReady = false;
        if (wantsTip) tipDelay.restart(); else tipDelay.stop();
    }
    Timer { id: tipDelay; interval: 450; repeat: false; onTriggered: icon.tipReady = icon.wantsTip }
    Loader {
        active: icon.tipReady && icon.wantsTip
        sourceComponent: OziroTooltip {
            prefs: icon.prefs; targetItem: icon; hostWindow: icon.QsWindow.window
            label: icon.title; above: !icon.inverted; hostEdgeMargin: 8
            side: icon.vertical ? (icon.inverted ? "left" : "right") : ""
        }
    }
    Rectangle {
        anchors.fill: parent; radius: 10
        color: icon.activeFocus ? icon.prefs.hoverColor : "transparent"
        border.width: icon.activeFocus ? 1 : 0; border.color: icon.prefs.accent
    }
    Item {
        id: artwork
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.horizontalCenterOffset: icon.vertical ? icon.lift : icon.dragOffset
        anchors.verticalCenter: parent.verticalCenter
        anchors.verticalCenterOffset: icon.vertical ? icon.dragOffset : icon.lift
        width: Math.round(icon.width*0.80); height: width
        Image {
            id: primary
            anchors.fill: parent
            source: String(icon.customSource) !== "" ? icon.customSource : icon.checkedIcon
            sourceSize: Qt.size(Math.ceil(artwork.width*1.4), Math.ceil(artwork.width*1.4))
            fillMode: Image.PreserveAspectFit
            smooth: true
            visible: status === Image.Ready
        }
        // Local artwork cannot depend on an installed icon theme.
        Image {
            anchors.fill: parent
            source: primary.status === Image.Ready ? "" : icon.fallbackSource
            sourceSize: Qt.size(Math.ceil(artwork.width*1.4), Math.ceil(artwork.width*1.4))
            fillMode: Image.PreserveAspectFit
            smooth: true
            visible: primary.status !== Image.Ready
        }
        scale: 1 + icon.waveFactor*0.38
        Behavior on scale { enabled: icon.animated; NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
        Behavior on anchors.verticalCenterOffset { enabled: icon.animated && !icon.vertical; NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
        Behavior on anchors.horizontalCenterOffset { enabled: icon.animated && icon.vertical; NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
    }
    Rectangle {
        anchors.horizontalCenter: icon.vertical ? undefined : parent.horizontalCenter
        anchors.verticalCenter: icon.vertical ? parent.verticalCenter : undefined
        anchors.left: icon.vertical && icon.inverted ? parent.left : undefined
        anchors.right: icon.vertical && !icon.inverted ? parent.right : undefined
        anchors.bottom: !icon.vertical && !icon.inverted ? parent.bottom : undefined
        anchors.top: !icon.vertical && icon.inverted ? parent.top : undefined
        anchors.margins: 1
        visible: icon.running
        width: !icon.vertical && icon.selected ? 10 : 4
        height: icon.vertical && icon.selected ? 10 : 4
        radius: 2
        color: icon.selected ? icon.prefs.foreground : icon.prefs.muted
        Behavior on width { enabled: icon.animated; NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
        Behavior on height { enabled: icon.animated; NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
    }
    HoverHandler {
        id: hover
        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad | PointerDevice.Stylus
        blocking: false
        cursorShape: Qt.PointingHandCursor
    }
    TapHandler {
        enabled: icon.enabled
        gesturePolicy: TapHandler.DragThreshold
        acceptedButtons: Qt.LeftButton
        onTapped: icon.activated()
    }
}
