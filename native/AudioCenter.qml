import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell.Services.Pipewire

ShellPopup {
    id: win
    readonly property var audioNodes: Pipewire.ready ? Pipewire.nodes.values.filter(node => node.audio !== null) : []
    readonly property var outputs: audioNodes.filter(node => !node.isStream && node.isSink)
    readonly property var inputs: audioNodes.filter(node => !node.isStream && !node.isSink)
    readonly property var streams: audioNodes.filter(node => node.isStream)
    property var requestedNode: null
    property string message: ""
    menuWidth: 520
    menuHeight: 520

    PwObjectTracker { objects: win.audioNodes }

    function selectDevice(node) {
        if (prefs.nestedPreview || !Pipewire.ready || !audioNodes.includes(node)) return;
        if (node.isSink) Pipewire.preferredDefaultAudioSink = node;
        else Pipewire.preferredDefaultAudioSource = node;
        requestedNode = node;
        message = qsTr("Checking active device…");
        verify.restart();
    }

    Timer {
        id: verify
        interval: 1800
        onTriggered: {
            win.message = win.requestedNode &&
                (Pipewire.defaultAudioSink === win.requestedNode || Pipewire.defaultAudioSource === win.requestedNode)
                ? qsTr("Device is active") : qsTr("PipeWire has not switched to the requested device");
            win.requestedNode = null;
        }
    }

    Rectangle {
        palette: OziroPalette { prefs: win.prefs }
        x: win.bodyX; y: win.bodyY; width: win.bodyWidth; height: win.bodyHeight
        color: win.prefs.popupColor; border.color: win.prefs.outline; radius: 16
        focus: true
        Keys.onEscapePressed: win.dismiss()
        ColumnLayout {
            anchors.fill: parent; anchors.margins: 16; spacing: 10
            RowLayout {
                Text { Layout.fillWidth: true; text: qsTr("Audio devices"); color: win.prefs.foreground; font.pixelSize: 22; font.weight: Font.DemiBold }
                Chip { prefs: win.prefs; label: qsTr("Close"); onActivated: win.dismiss() }
            }
            Text {
                visible: !Pipewire.ready || win.prefs.nestedPreview || win.message !== ""
                Layout.fillWidth: true
                text: !Pipewire.ready ? qsTr("PipeWire is unavailable")
                    : win.prefs.nestedPreview ? qsTr("The preview displays audio state only") : win.message
                color: win.prefs.muted; wrapMode: Text.WordWrap
            }
            ScrollView {
                id: scroll
                Layout.fillWidth: true; Layout.fillHeight: true; contentWidth: availableWidth
                clip: true
                ColumnLayout {
                    width: scroll.availableWidth; spacing: 8
                    Repeater {
                        model: [
                            {label: qsTr("OUTPUT"), nodes: win.outputs},
                            {label: qsTr("INPUT"), nodes: win.inputs},
                            {label: qsTr("APPLICATION AUDIO"), nodes: win.streams}
                        ]
                        delegate: ColumnLayout {
                            id: group
                            required property var modelData
                            Layout.fillWidth: true; spacing: 5
                            SectionLabel { prefs: win.prefs; label: group.modelData.label }
                            Text { visible: !group.modelData.nodes.length; text: qsTr("No nodes reported"); color: win.prefs.muted }
                            Repeater {
                                model: group.modelData.nodes
                                delegate: ColumnLayout {
                                    id: device
                                    required property var modelData
                                    Layout.fillWidth: true
                                    readonly property bool activeDevice: Pipewire.defaultAudioSink === modelData || Pipewire.defaultAudioSource === modelData
                                    RowLayout {
                                        Layout.fillWidth: true
                                        Text {
                                            Layout.fillWidth: true; textFormat: Text.PlainText; elide: Text.ElideRight
                                            text: device.modelData.description || device.modelData.name
                                            color: win.prefs.foreground
                                        }
                                        Chip {
                                            visible: !device.modelData.isStream
                                            prefs: win.prefs; label: device.activeDevice ? qsTr("Active") : qsTr("Use device")
                                            selected: device.activeDevice
                                            enabled: !win.prefs.nestedPreview && !device.activeDevice && !verify.running
                                            onActivated: win.selectDevice(device.modelData)
                                        }
                                    }
                                    RowLayout {
                                        visible: device.modelData.audio !== null
                                        Layout.fillWidth: true
                                        AccentSlider {
                                            prefs: win.prefs
                                            Layout.fillWidth: true
                                            Accessible.name: qsTr("Volume for %1").arg(device.modelData.description || device.modelData.name)
                                            from: 0; to: 1
                                            value: device.modelData.audio ? Math.min(1, device.modelData.audio.volume) : 0
                                            enabled: !win.prefs.nestedPreview && device.modelData.audio !== null
                                            onMoved: if (enabled && device.modelData.audio) device.modelData.audio.volume = value
                                        }
                                        Chip {
                                            prefs: win.prefs; label: device.modelData.audio && device.modelData.audio.muted ? qsTr("Unmute") : qsTr("Mute")
                                            enabled: !win.prefs.nestedPreview && device.modelData.audio !== null
                                            onActivated: if (enabled && device.modelData.audio) device.modelData.audio.muted = !device.modelData.audio.muted
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
