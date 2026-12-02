import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import Quickshell.Io

FloatingWindow {
    id: win
    required property var prefs
    signal dismiss()
    title: "Keyboard Shortcuts"
    implicitWidth: 760
    implicitHeight: 620
    minimumSize: Qt.size(560, 460)
    color: prefs.popupColor
    onClosed: dismiss()
    property var shortcuts: []
    property string status: "Loading shortcuts…"
    property string operation: ""
    property bool responseReceived: false
    readonly property bool busy: worker.running
    readonly property bool canEdit: Quickshell.env("OZIRO_LOGIN_SESSION") === "1"
        && Quickshell.env("OZIRO_NESTED_PREVIEW") !== "1"

    function load() {
        if (busy) return;
        operation = "list";
        responseReceived = false;
        status = "Loading shortcuts…";
        worker.command = ["/usr/bin/python", "-I", Quickshell.shellPath("shortcuts.py"), "list"];
        worker.running = true;
    }
    function persist(next) {
        if (busy) return;
        if (!canEdit) {
            status = "Changes are available only in the independent Oziro login.";
            return;
        }
        operation = "save";
        responseReceived = false;
        status = "Validating shortcut conflicts and Niri configuration…";
        worker.command = ["/usr/bin/python", "-I", Quickshell.shellPath("shortcuts.py"), "save", JSON.stringify(next)];
        worker.running = true;
    }
    function receive(line) {
        let data;
        try { data = JSON.parse(line); } catch (e) { return; }
        if (!data || typeof data.ok !== "boolean") return;
        responseReceived = true;
        if (!data.ok) {
            status = data.error || "Shortcut operation failed";
            return;
        }
        shortcuts = Array.isArray(data.shortcuts) ? data.shortcuts : [];
        status = operation === "save"
            ? "Saved and validated · Niri reloads the included shortcuts automatically"
            : (shortcuts.length ? "Your Oziro shortcuts" : "No custom shortcuts yet");
        if (operation === "save") {
            comboField.text = "";
            programField.text = "";
            argsField.text = "";
        }
    }
    function addShortcut() {
        const key = comboField.text.trim();
        const program = programField.text.trim();
        if (!key || !program) {
            status = "Enter a key combination and an application command.";
            return;
        }
        persist(shortcuts.concat([{key: key, program: program, argsText: argsField.text}]));
    }

    Process {
        id: worker
        stdout: SplitParser { onRead: line => win.receive(line) }
        stderr: StdioCollector {}
        onExited: (code, exitStatus) => {
            if (!win.responseReceived)
                win.status = "Shortcut helper stopped or returned no response.";
        }
    }
    Component.onCompleted: Qt.callLater(load)

    Rectangle {
        palette: OziroPalette { prefs: win.prefs }
        anchors.fill: parent
        color: win.prefs.popupColor
        radius: 16
        border.color: win.prefs.outline
        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 20
            spacing: 12
            RowLayout {
                Layout.fillWidth: true
                Text {
                    Layout.fillWidth: true
                    text: "Keyboard shortcuts"
                    color: win.prefs.foreground
                    font.pixelSize: 24
                    font.weight: Font.DemiBold
                }
                Chip { prefs: win.prefs; label: "↻"; enabled: !win.busy; Accessible.name: "Refresh shortcuts"; onActivated: win.load() }
                Chip { prefs: win.prefs; label: "×"; enabled: !win.busy; Accessible.name: "Close shortcuts"; onActivated: win.dismiss() }
            }
            Text {
                Layout.fillWidth: true
                wrapMode: Text.WordWrap
                color: win.prefs.muted
                font.pixelSize: 12
                text: "Add app-launch shortcuts for Oziro's independent Niri session. Commands are started directly with arguments; Oziro does not invoke a shell. Existing system shortcuts are protected from accidental conflicts."
            }
            Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: win.prefs.outline }
            Text { Layout.fillWidth: true; text: "CUSTOM SHORTCUTS"; color: win.prefs.muted; font.pixelSize: 11; font.weight: Font.DemiBold }
            ListView {
                id: shortcutList
                Layout.fillWidth: true
                Layout.preferredHeight: 180
                clip: true
                spacing: 6
                model: win.shortcuts
                delegate: Rectangle {
                    required property var modelData
                    required property int index
                    width: ListView.view.width
                    height: 54
                    radius: 10
                    color: win.prefs.cardColor
                    border.color: win.prefs.outline
                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 12
                        anchors.rightMargin: 8
                        spacing: 10
                        Text { Layout.preferredWidth: 150; text: modelData.key; color: win.prefs.foreground; font.weight: Font.DemiBold; elide: Text.ElideRight }
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 2
                            Text { Layout.fillWidth: true; text: modelData.program; color: win.prefs.foreground; elide: Text.ElideRight }
                            Text { Layout.fillWidth: true; text: modelData.args.length ? modelData.args.join(" ") : "No arguments"; color: win.prefs.muted; font.pixelSize: 11; elide: Text.ElideRight }
                        }
                        Chip {
                            prefs: win.prefs
                            label: "×"
                            enabled: win.canEdit && !win.busy
                            Accessible.name: "Remove " + modelData.key
                            onActivated: win.persist(win.shortcuts.filter((entry, i) => i !== index))
                        }
                    }
                }
            }
            Text {
                Layout.fillWidth: true
                visible: win.shortcuts.length === 0
                text: "Nothing here yet. Add your first app shortcut below."
                color: win.prefs.muted
                font.pixelSize: 12
                horizontalAlignment: Text.AlignHCenter
            }
            Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: win.prefs.outline }
            Text { Layout.fillWidth: true; text: "ADD APPLICATION SHORTCUT"; color: win.prefs.muted; font.pixelSize: 11; font.weight: Font.DemiBold }
            RowLayout {
                Layout.fillWidth: true
                TextField { id: comboField; Layout.preferredWidth: 190; placeholderText: "Mod+Shift+T"; enabled: win.canEdit && !win.busy; selectByMouse: true }
                TextField { id: programField; Layout.fillWidth: true; placeholderText: "Application (e.g. kitty)"; enabled: win.canEdit && !win.busy; selectByMouse: true }
            }
            TextField { id: argsField; Layout.fillWidth: true; placeholderText: "Arguments (optional, e.g. -e htop)"; enabled: win.canEdit && !win.busy; selectByMouse: true }
            RowLayout {
                Layout.fillWidth: true
                Text { Layout.fillWidth: true; text: win.status; color: win.prefs.muted; font.pixelSize: 11; wrapMode: Text.WordWrap }
                Chip { prefs: win.prefs; label: win.busy ? "Working…" : "Add shortcut"; enabled: win.canEdit && !win.busy; onActivated: win.addShortcut() }
            }
            Text {
                Layout.fillWidth: true
                text: win.canEdit ? "Up to 24 shortcuts · Niri validates every change before it is saved." : "Read-only here · Open Keyboard Shortcuts from the independent Oziro login to make changes."
                color: win.prefs.muted
                font.pixelSize: 10
                wrapMode: Text.WordWrap
            }
        }
    }
}