import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

ShellPopup {
    id: win
    signal openWidgets()
    property date monthDate: prefs.today
    menuWidth: 330
    menuHeight: 356

    function moveMonth(offset) {
        monthDate = new Date(monthDate.getFullYear(), monthDate.getMonth() + offset, 1);
    }

    Rectangle {
        x: win.bodyX; y: win.bodyY; width: win.bodyWidth; height: win.bodyHeight
        color: win.prefs.popupColor; border.color: win.prefs.outline; radius: 16
        focus: true
        Keys.onEscapePressed: win.dismiss()
        ColumnLayout {
            anchors.fill: parent; anchors.margins: 14; spacing: 8
            RowLayout {
                Chip { prefs: win.prefs; label: "‹"; Accessible.name: "Previous month"; onActivated: win.moveMonth(-1) }
                Text {
                    Layout.fillWidth: true; color: win.prefs.foreground; horizontalAlignment: Text.AlignHCenter
                    text: Qt.formatDate(win.monthDate, "MMMM yyyy"); font.weight: Font.DemiBold; elide: Text.ElideRight
                }
                Chip { prefs: win.prefs; label: "›"; Accessible.name: "Next month"; onActivated: win.moveMonth(1) }
            }
            DayOfWeekRow {
                Layout.fillWidth: true
                delegate: Text {
                    required property var model
                    text: model.shortName; color: win.prefs.muted; font.pixelSize: 11
                    horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
                }
            }
            MonthGrid {
                id: grid
                Layout.fillWidth: true; Layout.fillHeight: true
                month: win.monthDate.getMonth(); year: win.monthDate.getFullYear()
                delegate: Rectangle {
                    required property var model
                    color: model.today ? win.prefs.accent : "transparent"; radius: 6
                    Text {
                        anchors.centerIn: parent; text: parent.model.day
                        color: parent.model.today ? win.prefs.selectedText
                            : parent.model.month === grid.month ? win.prefs.foreground : win.prefs.muted
                        opacity: parent.model.month === grid.month ? 1 : 0.65
                    }
                }
            }
            RowLayout {
                Chip { prefs: win.prefs; label: "Today"; onActivated: win.monthDate = win.prefs.today }
                Item { Layout.fillWidth: true }
                Chip { prefs: win.prefs; label: "Widgets"; onActivated: win.openWidgets() }
                Chip { prefs: win.prefs; label: "Close"; onActivated: win.dismiss() }
            }
        }
    }
}
