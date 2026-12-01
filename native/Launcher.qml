import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import "LauncherModel.js" as Applications

ShellPopup {
    id: win
    signal openSettings()
    signal openPower()
    signal openControls()
    alignment: "center"
    menuWidth: Math.min(620, screen ? screen.width - 24 : 620)
    menuHeight: 510
    property string view: "All"
    readonly property var catalog: DesktopEntries.applications.values.filter(a => !a.noDisplay && !a.runInTerminal && a.command.length)
        .sort((a,b) => a.name.localeCompare(b.name))
    readonly property var categories: Applications.categories.filter(category =>
        catalog.some(entry => Applications.matchesCategory(entry, category)))
    readonly property var entries: {
        const shown = view === "All" ? catalog : Applications.orderById(catalog,
            view === "Favorites" ? prefs.pinnedApps : prefs.recentApps);
        const category = view === "All" ? categories[categoryPicker.currentIndex] : null;
        return Applications.filter(shown, search.text, category || Applications.categories[0]);
    }
    function launch(entry) {
        if (prefs.launchApplication(entry)) win.dismiss();
    }
    function selectView(name) {
        view = name;
        results.currentIndex = 0;
        search.forceActiveFocus();
    }
    Rectangle {
        focus: true
        Keys.onEscapePressed: { if (!win.dismissBlocked) win.dismiss(); }
        x: win.bodyX; y: win.bodyY; width: win.bodyWidth; height: win.bodyHeight
        color: win.prefs.popupColor
        border.color: win.prefs.outline
        radius: 12
        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 18
            spacing: 12
            RowLayout {
                ColumnLayout {
                    Layout.fillWidth: true; spacing: 2
                    Text { text: "Applications"; color: win.prefs.foreground; font.weight: Font.DemiBold; font.pixelSize: 18 }
                }
                Chip { prefs: win.prefs; label: "Close"; onActivated: win.dismiss() }
            }
            TextField {
                id: search
                Layout.fillWidth: true
                placeholderText: "Search applications…"
                implicitHeight: 44
                leftPadding: 12
                rightPadding: 12
                selectByMouse: true
                color: win.prefs.foreground
                placeholderTextColor: win.prefs.muted
                background: Rectangle { radius: 12; color: win.prefs.cardColor; border.color: search.activeFocus ? win.prefs.accent : win.prefs.outline }
                onTextChanged: results.currentIndex = 0
                Keys.onEscapePressed: win.dismiss()
                Keys.onDownPressed: results.incrementCurrentIndex()
                Keys.onUpPressed: results.decrementCurrentIndex()
                Keys.onReturnPressed: win.launch(win.entries[results.currentIndex])
                Component.onCompleted: forceActiveFocus()
            }
            Flow {
                Layout.fillWidth: true; spacing: 6
                Repeater {
                    model: ["All", "Favorites", "Recent"]
                    Chip {
                        required property string modelData
                        prefs: win.prefs; label: modelData; selected: win.view === modelData
                        onActivated: win.selectView(modelData)
                    }
                }
                ComboBox {
                    id: categoryPicker
                    visible: win.view === "All" && win.categories.length > 1
                    width: 154; height: 34
                    Accessible.name: "Application category"
                    model: win.categories.map(category => category.label)
                    palette.button: win.prefs.cardColor
                    palette.buttonText: win.prefs.foreground
                    palette.text: win.prefs.foreground
                    palette.base: win.prefs.popupColor
                    palette.highlight: win.prefs.accent
                    palette.highlightedText: win.prefs.selectedText
                    onActivated: { results.currentIndex = 0; search.forceActiveFocus(); }
                }
            }
            ListView {
                id: results
                Layout.fillWidth: true
                Layout.fillHeight: true
                model: win.entries
                clip: true
                spacing: 4
                currentIndex: 0
                cacheBuffer: 0
                delegate: ItemDelegate {
                    id: app
                    required property var modelData
                    required property int index
                    width: results.width
                    height: 52
                    highlighted: ListView.isCurrentItem
                    onClicked: win.launch(modelData)
                    background: Rectangle { radius: 11; color: app.highlighted || app.hovered ? win.prefs.hoverColor : "transparent"; border.width: app.highlighted ? 1 : 0; border.color: win.prefs.accent }
                    contentItem: RowLayout {
                        Image {
                            Layout.preferredWidth: 30; Layout.preferredHeight: 30
                            source: String(Quickshell.iconPath(app.modelData.icon, true)) || Qt.resolvedUrl("dock-apps.svg")
                            sourceSize: Qt.size(32, 32)
                        }
                        Text { text: app.modelData.name; textFormat: Text.PlainText; color: win.prefs.foreground; font.pixelSize: 15; elide: Text.ElideRight; Layout.fillWidth: true }
                        Chip {
                            prefs: win.prefs
                            label: win.prefs.pinnedApps.includes(app.modelData.id) ? "−" : "+"
                            Accessible.name: (win.prefs.pinnedApps.includes(app.modelData.id) ? "Unpin " : "Pin ") + app.modelData.name
                            enabled: win.prefs.pinnedApps.includes(app.modelData.id) || win.prefs.pinnedApps.length < 12
                            selected: win.prefs.pinnedApps.includes(app.modelData.id)
                            onActivated: win.prefs.togglePin(app.modelData.id)
                        }
                    }
                }
            }
            Text {
                text: win.entries.length ? win.entries.length + (win.entries.length === 1 ? " application" : " applications") + " · Enter to launch"
                    : search.text.trim() ? "No matching applications"
                    : win.view === "Recent" ? "Applications launched in this session appear here"
                    : win.view === "Favorites" ? "Pin an application to add it to Favorites"
                    : "No graphical applications in this category"
                color: win.prefs.muted; font.pixelSize: 12; Layout.fillWidth: true; elide: Text.ElideRight
            }
            Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: win.prefs.outline }
            Flow {
                Layout.fillWidth: true; spacing: 6
                Chip { prefs: win.prefs; label: "System settings"; onActivated: win.openSettings() }
                Chip { prefs: win.prefs; label: "Quick controls"; onActivated: win.openControls() }
                Chip { prefs: win.prefs; label: "Power"; onActivated: win.openPower() }
            }
        }
    }
}
