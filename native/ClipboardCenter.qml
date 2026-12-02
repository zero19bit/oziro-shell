import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

ShellPopup {
    id: win
    readonly property var history: prefs.clipboardHistory
    readonly property var matches: history.entries.filter(entry =>
        !query.text || entry.text.toLowerCase().includes(query.text.toLowerCase()))
    menuWidth: 520
    menuHeight: 470

    Rectangle {
        palette: OziroPalette { prefs: win.prefs }
        x: win.bodyX; y: win.bodyY; width: win.bodyWidth; height: win.bodyHeight
        color: win.prefs.popupColor; border.color: win.prefs.outline; radius: 16
        focus: true
        Keys.onEscapePressed: win.dismiss()
        ColumnLayout {
            anchors.fill: parent; anchors.margins: 16; spacing: 10
            RowLayout {
                Text { Layout.fillWidth: true; text: qsTr("Clipboard"); color: win.prefs.foreground; font.pixelSize: 22; font.weight: Font.DemiBold }
                Chip { prefs: win.prefs; label: qsTr("Close"); onActivated: win.dismiss() }
            }
            Text {
                Layout.fillWidth: true; wrapMode: Text.WordWrap; color: win.prefs.muted
                text: qsTr("Collect up to 40 text items in this session. Apps can mark secrets as sensitive. Pause collection before copying unmarked private text.")
            }
            Flow {
                Layout.fillWidth: true; spacing: 6
                Chip {
                    prefs: win.prefs
                    label: win.history.collecting ? qsTr("Pause collection") : qsTr("Start collecting this session")
                    selected: win.history.collecting
                    onActivated: if (win.history.collecting) win.history.stop(); else win.history.start()
                }
                Chip {
                    prefs: win.prefs; label: qsTr("Clear history"); enabled: win.history.entries.length > 0
                    onActivated: { win.history.entries = []; win.history.message = ""; }
                }
            }
            Text { Layout.fillWidth: true; visible: text.length > 0; text: win.history.message; color: win.prefs.warning; wrapMode: Text.WordWrap }
            TextField {
                id: query
                Layout.fillWidth: true
                placeholderText: qsTr("Search clipboard history")
                Accessible.name: placeholderText
                maximumLength: 80
            }
            Text { visible: !win.matches.length; text: qsTr("No matching text"); color: win.prefs.muted }
            ListView {
                Layout.fillWidth: true; Layout.fillHeight: true
                clip: true; spacing: 3
                model: win.matches
                ScrollBar.vertical: ScrollBar {}
                delegate: RowLayout {
                    id: entry
                    required property var modelData
                    width: ListView.view.width - 8
                    MenuRow {
                        prefs: win.prefs
                        Layout.fillWidth: true
                        label: entry.modelData.text.replace(/[\r\n\t]/g, " ").slice(0, 120)
                        trailing: qsTr("Copy")
                        onActivated: { win.history.copy(entry.modelData.text); win.dismiss(); }
                    }
                    Chip {
                        prefs: win.prefs; label: entry.modelData.pinned ? qsTr("Unpin") : qsTr("Pin")
                        selected: entry.modelData.pinned
                        onActivated: win.history.pin(entry.modelData.text)
                    }
                }
            }
        }
    }
}
