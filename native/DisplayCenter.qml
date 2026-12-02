import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import Quickshell.Io

ShellPopup {
    id: win
    property var outputs: []
    readonly property var current: output.currentIndex >= 0 ? outputs[output.currentIndex] : null
    property string message: ""
    property string token: ""
    property int remaining: 0
    property bool canChange: false
    property string operation: "list"
    menuWidth: 560
    menuHeight: 505

    function run(action, args) {
        if (worker.running) return;
        operation = action;
        worker.command = ["python3", "-I", Quickshell.shellPath("display-trial.py"), action].concat(args || []);
        worker.running = true;
    }

    function apply(field, value) {
        if (canChange && current && !token) run("apply", [current.name, field, value]);
    }

    Timer {
        interval: 1000
        repeat: true
        running: win.token.length > 0 && win.remaining > 0
        onTriggered: {
            win.remaining--;
            if (win.remaining === 0) win.run("list");
        }
    }
    Connections {
        target: Quickshell
        function onScreensChanged() { if (!win.token) win.run("list"); }
    }
    Process {
        id: worker
        stdout: SplitParser {
            onRead: text => {
                try {
                    const state = JSON.parse(text);
                    if (state.error) { win.message = state.error; return; }
                    if (state.outputs) {
                        const name = win.current && win.current.name;
                        win.outputs = state.outputs;
                        if (name) output.currentIndex = Math.max(0, win.outputs.findIndex(item => item.name === name));
                        win.canChange = state.canChange === true;
                    }
                    win.token = state.token || "";
                    win.remaining = state.remaining || 0;
                    if (state.message) win.message = state.message;
                } catch (_) { win.message = qsTr("Unreadable Niri response"); }
            }
        }
        stderr: StdioCollector {}
        onExited: code => { if (win.operation !== "list") Qt.callLater(() => win.run("list")); }
    }
    Component.onCompleted: run("list")

    Rectangle {
        x: win.bodyX; y: win.bodyY; width: win.bodyWidth; height: win.bodyHeight
        color: win.prefs.popupColor; border.color: win.prefs.outline; radius: 16
        focus: true
        Keys.onEscapePressed: win.dismiss()
        ColumnLayout {
            anchors.fill: parent; anchors.margins: 16; spacing: 9
            RowLayout {
                Text { Layout.fillWidth: true; text: qsTr("Displays"); color: win.prefs.foreground; font.pixelSize: 22; font.weight: Font.DemiBold }
                Chip { prefs: win.prefs; label: qsTr("Refresh"); enabled: !worker.running; onActivated: win.run("list") }
                Chip { prefs: win.prefs; label: qsTr("Close"); onActivated: win.dismiss() }
            }
            ComboBox {
                id: output
                palette: OziroPalette { prefs: win.prefs }
                Accessible.name: qsTr("Display")
                Layout.fillWidth: true; model: win.outputs; textRole: "name"
                enabled: !win.token
            }
            Text {
                Layout.fillWidth: true; textFormat: Text.PlainText
                text: win.current ? qsTr("%1 × %2 logical px · %3× · %4, %5")
                    .arg(win.current.logical.width).arg(win.current.logical.height).arg(win.current.logical.scale)
                    .arg(win.current.logical.x).arg(win.current.logical.y) : qsTr("No active Niri output")
                color: win.prefs.foreground
            }
            Text {
                Layout.fillWidth: true; wrapMode: Text.WordWrap
                text: win.canChange ? qsTr("Try one setting at a time. Changes expire after 20 seconds unless you keep them. Kept changes last for this session.")
                    : qsTr("Displays are read-only outside an independent Oziro session.")
                color: win.prefs.muted
            }
            GridLayout {
                visible: !!win.current
                Layout.fillWidth: true; columns: 3; columnSpacing: 8; rowSpacing: 5
                enabled: win.canChange && !win.token && !worker.running
                Text { text: qsTr("Mode"); color: win.prefs.muted }
                ComboBox {
                    id: modes
                    palette: OziroPalette { prefs: win.prefs }
                    Accessible.name: qsTr("Resolution and refresh rate")
                    Layout.fillWidth: true
                    model: win.current ? win.current.modes : []
                    currentIndex: win.current ? win.current.currentMode : -1
                }
                Chip { prefs: win.prefs; label: qsTr("Try"); enabled: !!(win.current && win.current.standardMode) && modes.currentIndex >= 0; onActivated: win.apply("mode", modes.currentText) }
                Text { text: qsTr("Scale"); color: win.prefs.muted }
                ComboBox {
                    id: scale
                    palette: OziroPalette { prefs: win.prefs }
                    Accessible.name: qsTr("Scale")
                    Layout.fillWidth: true
                    model: ["1", "1.25", "1.5", "1.75", "2", "2.5", "3"]
                    currentIndex: win.current ? find(String(win.current.logical.scale)) : -1
                }
                Chip { prefs: win.prefs; label: qsTr("Try"); enabled: scale.currentIndex >= 0; onActivated: win.apply("scale", scale.currentText) }
                Text { text: qsTr("Rotation"); color: win.prefs.muted }
                ComboBox {
                    id: rotation
                    palette: OziroPalette { prefs: win.prefs }
                    Accessible.name: qsTr("Rotation")
                    Layout.fillWidth: true
                    model: [
                        {label: qsTr("Normal"), value: "normal"}, {label: "90°", value: "90"},
                        {label: "180°", value: "180"}, {label: "270°", value: "270"},
                        {label: qsTr("Reflected"), value: "flipped"},
                        {label: qsTr("Reflected 90°"), value: "flipped-90"},
                        {label: qsTr("Reflected 180°"), value: "flipped-180"},
                        {label: qsTr("Reflected 270°"), value: "flipped-270"}
                    ]
                    textRole: "label"; valueRole: "value"
                    currentIndex: win.current ? indexOfValue(win.current.rotation) : -1
                }
                Chip { prefs: win.prefs; label: qsTr("Try"); enabled: rotation.currentIndex >= 0; onActivated: win.apply("transform", rotation.currentValue) }
                Text { text: qsTr("Position"); color: win.prefs.muted }
                RowLayout {
                    Layout.fillWidth: true
                    TextField {
                        id: posX
                        palette: OziroPalette { prefs: win.prefs }
                        Layout.fillWidth: true; Accessible.name: qsTr("Logical X")
                        text: win.current ? win.current.logical.x.toString() : ""
                        validator: IntValidator { bottom: -32768; top: 32768 }
                    }
                    TextField {
                        id: posY
                        palette: OziroPalette { prefs: win.prefs }
                        Layout.fillWidth: true; Accessible.name: qsTr("Logical Y")
                        text: win.current ? win.current.logical.y.toString() : ""
                        validator: IntValidator { bottom: -32768; top: 32768 }
                    }
                }
                Chip { prefs: win.prefs; label: qsTr("Try"); enabled: posX.acceptableInput && posY.acceptableInput; onActivated: win.apply("position", posX.text + "," + posY.text) }
            }
            Flow {
                Layout.fillWidth: true; spacing: 7
                visible: !!win.token
                Chip { prefs: win.prefs; label: qsTr("Keep · %1 s").arg(win.remaining); enabled: !worker.running && win.remaining > 0; onActivated: win.run("keep", [win.token]) }
                Chip { prefs: win.prefs; label: qsTr("Revert"); enabled: !worker.running; onActivated: win.run("undo", [win.token]) }
            }
            Text { Layout.fillWidth: true; text: win.message; textFormat: Text.PlainText; wrapMode: Text.WordWrap; color: win.prefs.warning }
            Item { Layout.fillHeight: true }
        }
    }
}
