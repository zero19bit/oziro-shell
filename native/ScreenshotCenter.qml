import QtQuick
import QtQuick.Controls
import QtQuick.Dialogs
import QtQuick.Layouts
import Quickshell
import Quickshell.Io

FloatingWindow {
    id: win
    required property var prefs
    title: qsTr("Screenshot Center")
    color: prefs.popupColor
    implicitWidth: 700
    implicitHeight: 535
    minimumSize: Qt.size(445, 330)
    visible: !capturePending
    signal dismiss()
    onClosed: dismiss()
    readonly property bool dismissBlocked: worker.running || captureDelay.running
    property bool capturePending: false
    property string operation: "capabilities"
    property string mode: "screen"
    property string message: ""
    property string selection: ""
    property var preview: null
    property var tools: ({})
    property bool received: false
    readonly property var monitors: [{name: qsTr("All monitors"), value: ""}].concat(
        Array.from(Quickshell.screens).map(screen => ({name: screen.name, value: screen.name})))
    readonly property var windows: prefs.compositor.windows.map(window => ({
        name: window.title || window.app_id || qsTr("Untitled window"), value: String(window.id)
    }))

    function run(action, args) {
        if (worker.running) return;
        operation = action;
        received = false;
        worker.command = ["python3", "-I", Quickshell.shellPath("screenshot-capture.py"), action].concat(args || []);
        worker.running = true;
    }

    function clearPreview() {
        if (!preview) return;
        Quickshell.execDetached(["python3", "-I", Quickshell.shellPath("screenshot-capture.py"), "discard", preview.directory]);
        preview = null;
    }

    function take() {
        if (worker.running || capturePending) return;
        selection = mode === "region" ? "" : choice.currentValue || "";
        clearPreview();
        capturePending = true;
        message = "";
        captureDelay.start();
    }

    Component.onCompleted: run("capabilities")
    Component.onDestruction: clearPreview()
    Timer {
        id: captureDelay
        interval: 220
        onTriggered: win.run("capture", [win.mode, win.selection])
    }
    Process {
        id: worker
        stdout: SplitParser {
            onRead: line => {
                try {
                    const result = JSON.parse(line);
                    win.received = true;
                    if (result.error) { win.message = result.error; return; }
                    if (win.operation === "capabilities") win.tools = result;
                    else if (win.operation === "capture") {
                        win.preview = result;
                        win.message = result.width + " × " + result.height + " px";
                    } else if (result.saved) win.message = qsTr("Image saved");
                } catch (_) { win.message = qsTr("Screenshot response was unreadable"); }
            }
        }
        stderr: StdioCollector {}
        onExited: {
            win.capturePending = false;
            if (!win.received) win.message = qsTr("Screenshot helper unavailable");
        }
    }
    FileDialog {
        id: saveDialog
        title: qsTr("Save screenshot")
        fileMode: FileDialog.SaveFile
        nameFilters: [qsTr("PNG images (*.png)")]
        defaultSuffix: "png"
        onAccepted: if (win.preview) win.run("save", [win.preview.directory, selectedFile.toString()])
    }

    ColumnLayout {
        palette: OziroPalette { prefs: win.prefs }
        anchors.fill: parent; anchors.margins: 18; spacing: 12
        RowLayout {
            Text { Layout.fillWidth: true; text: win.title; color: win.prefs.foreground; font.pixelSize: 23; font.weight: Font.DemiBold }
            Chip { prefs: win.prefs; label: qsTr("Close"); enabled: !win.dismissBlocked; onActivated: win.dismiss() }
        }
        Flow {
            Layout.fillWidth: true; spacing: 7
            Repeater {
                model: [
                    ["screen", qsTr("Screen"), !!win.tools.grim],
                    ["window", qsTr("Window"), !!win.tools.niri && win.prefs.compositorReady],
                    ["region", qsTr("Region"), !!win.tools.grim && !!win.tools.slurp]
                ]
                Chip {
                    required property var modelData
                    prefs: win.prefs; label: modelData[1]
                    enabled: modelData[2]; selected: win.mode === modelData[0]
                    onActivated: win.mode = modelData[0]
                }
            }
        }
        RowLayout {
            Layout.fillWidth: true
            ComboBox {
                id: choice
                Accessible.name: win.mode === "screen" ? qsTr("Monitor") : qsTr("Window to capture")
                Layout.fillWidth: true; visible: win.mode !== "region"
                model: win.mode === "screen" ? win.monitors : win.windows
                textRole: "name"; valueRole: "value"
            }
            Item { Layout.fillWidth: true; visible: win.mode === "region" }
            Chip {
                prefs: win.prefs; label: qsTr("Capture")
                enabled: !win.dismissBlocked && !!(win.mode === "window"
                    ? win.tools.niri && win.prefs.compositorReady && choice.currentIndex >= 0
                    : win.tools.grim && (win.mode !== "region" || win.tools.slurp))
                onActivated: win.take()
            }
        }
        Rectangle {
            Layout.fillWidth: true; Layout.fillHeight: true
            radius: 12; color: win.prefs.cardColor; border.color: win.prefs.outline
            Image {
                anchors.fill: parent; anchors.margins: 8
                visible: !!win.preview
                source: win.preview ? win.preview.image : ""
                fillMode: Image.PreserveAspectFit; asynchronous: true; cache: false
                sourceSize.width: 1440; sourceSize.height: 900
            }
            Text {
                anchors.centerIn: parent; visible: !win.preview
                text: !win.tools.grim && !win.tools.niri ? qsTr("Screenshot tools unavailable") : qsTr("Your capture will appear here")
                color: win.prefs.muted
            }
        }
        RowLayout {
            Text { Layout.fillWidth: true; text: win.message; textFormat: Text.PlainText; color: win.prefs.muted; wrapMode: Text.WordWrap }
            Chip { prefs: win.prefs; label: qsTr("Discard"); enabled: !!win.preview && !worker.running; onActivated: { win.clearPreview(); win.message = ""; } }
            Chip { prefs: win.prefs; label: qsTr("Save as…"); enabled: !!win.preview && !worker.running; onActivated: saveDialog.open() }
        }
    }
}
