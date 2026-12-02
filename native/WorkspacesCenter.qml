import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

ShellPopup {
    id: win
    readonly property var backend: prefs.compositor
    readonly property var spaces: backend.workspaces.map(space => ({
        id: space.id,
        label: (space.name || qsTr("Workspace %1").arg(space.idx)) + " · " + (space.output || qsTr("No output"))
    }))
    property var selectedId: null
    readonly property var selected: backend.workspaces.find(space => space.id === selectedId)
        || backend.workspaces.find(space => space.is_active && win.screen && space.output === win.screen.name)
        || backend.workspaces.find(space => space.is_focused) || null
    readonly property var windows: selected ? backend.windows.filter(window => window.workspace_id === selected.id) : []
    readonly property var targets: selected ? spaces.filter(space => space.id !== selected.id) : []
    menuWidth: 590
    menuHeight: 470

    function focusWindow(id) {
        if (backend.actionPending) return;
        dismiss();
        backend.focusWindow(id);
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
                Text { Layout.fillWidth: true; text: qsTr("Workspaces"); color: win.prefs.foreground; font.pixelSize: 22; font.weight: Font.DemiBold }
                Chip { prefs: win.prefs; label: qsTr("Close"); onActivated: win.dismiss() }
            }
            RowLayout {
                Layout.fillWidth: true
                ComboBox {
                    Accessible.name: qsTr("Workspace")
                    Layout.fillWidth: true
                    model: win.spaces
                    textRole: "label"; valueRole: "id"
                    currentIndex: win.selected ? indexOfValue(win.selected.id) : -1
                    onActivated: win.selectedId = currentValue
                }
                Chip {
                    prefs: win.prefs; label: qsTr("Go to")
                    enabled: !!win.selected && !win.backend.actionPending
                    onActivated: { win.dismiss(); win.backend.activate(win.selected.id); }
                }
            }
            RowLayout {
                Layout.fillWidth: true
                TextField {
                    id: nameField
                    Layout.fillWidth: true
                    Accessible.name: qsTr("Workspace name")
                    placeholderText: win.selected && win.selected.name || qsTr("Name this workspace")
                    maximumLength: 40
                    enabled: !!win.selected
                    onAccepted: if (rename.enabled) rename.activated()
                }
                Chip {
                    id: rename
                    prefs: win.prefs; label: qsTr("Rename")
                    enabled: !!win.selected && nameField.text.trim().length > 0 && !win.backend.actionPending
                    onActivated: if (win.backend.renameWorkspace(win.selected.id, nameField.text)) nameField.clear()
                }
                Chip {
                    prefs: win.prefs; label: qsTr("Clear name")
                    enabled: !!(win.selected && win.selected.name) && !win.backend.actionPending
                    onActivated: win.backend.renameWorkspace(win.selected.id, "")
                }
            }
            Text {
                Layout.fillWidth: true
                visible: text.length > 0
                text: !win.backend.ready ? qsTr("Niri IPC unavailable") : win.backend.lastError
                textFormat: Text.PlainText
                wrapMode: Text.WordWrap
                color: win.prefs.warning
            }
            SectionLabel { prefs: win.prefs; label: qsTr("WINDOWS") }
            RowLayout {
                Layout.fillWidth: true
                Text { text: qsTr("Move to"); color: win.prefs.muted }
                ComboBox {
                    id: target
                    Accessible.name: qsTr("Destination workspace")
                    Layout.fillWidth: true
                    model: win.targets; textRole: "label"; valueRole: "id"
                    enabled: win.targets.length > 0
                }
            }
            Text { visible: win.windows.length === 0; text: qsTr("No windows in this workspace"); color: win.prefs.muted }
            ListView {
                Layout.fillWidth: true; Layout.fillHeight: true
                model: win.windows
                clip: true
                spacing: 5
                ScrollBar.vertical: ScrollBar {}
                delegate: RowLayout {
                    id: row
                    required property var modelData
                    width: ListView.view.width - 10
                    spacing: 5
                    MenuRow {
                        prefs: win.prefs
                        Layout.fillWidth: true
                        label: row.modelData.title || row.modelData.app_id || qsTr("Untitled window")
                        selected: row.modelData.is_focused
                        onActivated: win.focusWindow(row.modelData.id)
                    }
                    Chip {
                        prefs: win.prefs; label: row.modelData.is_floating ? qsTr("Tile") : qsTr("Float")
                        enabled: !win.backend.actionPending
                        onActivated: win.backend.arrangeWindow(row.modelData.id, "float")
                    }
                    Chip {
                        prefs: win.prefs; label: qsTr("Center")
                        enabled: !win.backend.actionPending
                        onActivated: win.backend.arrangeWindow(row.modelData.id, "center")
                    }
                    Chip {
                        prefs: win.prefs; label: qsTr("Move")
                        enabled: target.currentIndex >= 0 && !win.backend.actionPending
                        onActivated: win.backend.moveWindow(row.modelData.id, target.currentValue)
                    }
                }
            }
        }
    }
}
