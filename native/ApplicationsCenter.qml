import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import Quickshell.Io

FloatingWindow {
    id: win
    required property var prefs
    signal dismiss()
    title: qsTr("Software and Updates")
    color: prefs.popupColor
    implicitWidth: 700
    implicitHeight: 540
    minimumSize: Qt.size(485, 350)
    onClosed: dismiss()
    property var rows: []
    property var selected: null
    property string mode: "installed"
    property string notice: ""
    property string details: ""
    property bool canTransact: false
    property string pending: ""

    function run(action, args) {
        if (worker.running) return;
        worker.command = ["python3", "-I", Quickshell.shellPath("package-browser.py"), action].concat(args || []);
        worker.running = true;
    }

    function refresh(mode) {
        if (worker.running) return;
        win.mode = mode;
        canTransact = false;
        selected = null;
        pending = "";
        details = "";
        rows = [];
        notice = qsTr("Reading local package metadata…");
        run(mode, mode === "updates" ? [] : [query.text]);
    }

    Process {
        id: worker
        stdout: SplitParser {
            onRead: line => {
                try {
                    const state = JSON.parse(line);
                    if (state.error) { win.notice = state.error; return; }
                    if (state.details !== undefined) { win.details = state.details; return; }
                    if (state.rows) {
                        win.rows = state.rows;
                        win.canTransact = state.canTransact === true;
                        win.notice = state.updates !== undefined
                            ? qsTr("%1 pending using Pacman’s local sync databases").arg(state.updates)
                              + (state.oziroUpdate ? " · Oziro " + state.oziroUpdate : "")
                            : (win.rows.length ? qsTr("Select a package to see its dependencies") : qsTr("No matching packages"));
                    } else if (state.message) win.notice = state.message;
                } catch (_) { win.notice = qsTr("Package metadata is unreadable"); }
            }
        }
        stderr: StdioCollector {}
    }
    Component.onCompleted: refresh("installed")

    ColumnLayout {
        palette: OziroPalette { prefs: win.prefs }
        anchors.fill: parent; anchors.margins: 16; spacing: 10
        RowLayout {
            Text { Layout.fillWidth: true; text: win.title; color: win.prefs.foreground; font.pixelSize: 23; font.weight: Font.DemiBold }
            Chip { prefs: win.prefs; label: qsTr("Close"); onActivated: win.dismiss() }
        }
        RowLayout {
            TextField {
                id: query
                Accessible.name: placeholderText
                Layout.fillWidth: true
                placeholderText: qsTr("Package name")
                maximumLength: 64
                onAccepted: win.refresh(win.mode === "installed" ? "installed" : "search")
            }
            Chip { prefs: win.prefs; label: qsTr("Installed"); selected: win.mode === "installed"; enabled: !worker.running; onActivated: win.refresh("installed") }
            Chip { prefs: win.prefs; label: qsTr("Search"); selected: win.mode === "search"; enabled: !worker.running; onActivated: win.refresh("search") }
            Chip { prefs: win.prefs; label: qsTr("Updates"); selected: win.mode === "updates"; enabled: !worker.running; onActivated: win.refresh("updates") }
        }
        ListView {
            Layout.fillWidth: true; Layout.fillHeight: true
            clip: true
            model: win.rows
            ScrollBar.vertical: ScrollBar {}
            delegate: MenuRow {
                required property var modelData
                width: ListView.view.width - 8
                prefs: win.prefs
                label: modelData.name
                trailing: modelData.version
                selected: !!win.selected && win.selected.name === modelData.name
                enabled: !worker.running
                onActivated: {
                    win.selected = modelData;
                    win.details = modelData.description || "";
                    win.pending = "";
                    win.run("details", [modelData.installed ? "local" : "remote", modelData.name]);
                }
            }
        }
        Text { Layout.fillWidth: true; visible: text.length > 0; text: win.details; textFormat: Text.PlainText; wrapMode: Text.WordWrap; color: win.prefs.foreground; font.pixelSize: 12 }
        RowLayout {
            Layout.fillWidth: true; visible: win.selected !== null && win.canTransact
            Chip {
                prefs: win.prefs
                label: win.selected && win.selected.installed ? qsTr("Uninstall…") : qsTr("Install…")
                visible: !win.pending
                enabled: !worker.running
                onActivated: win.pending = win.selected.installed ? "remove" : "install"
            }
            Text {
                Layout.fillWidth: true; visible: win.pending.length > 0
                text: win.selected ? qsTr("Open Pacman confirmation for %1?").arg(win.selected.name) : ""
                textFormat: Text.PlainText; wrapMode: Text.WordWrap; color: win.prefs.warning
            }
            Chip { prefs: win.prefs; label: qsTr("Cancel"); visible: win.pending.length > 0; onActivated: win.pending = "" }
            Chip {
                prefs: win.prefs; label: qsTr("Open confirmation")
                visible: win.pending.length > 0; enabled: !worker.running
                onActivated: { win.run(win.pending, [win.selected.name]); win.pending = ""; }
            }
        }
        Text { Layout.fillWidth: true; text: win.notice; textFormat: Text.PlainText; color: win.prefs.muted; wrapMode: Text.WordWrap; font.pixelSize: 12 }
    }
}
