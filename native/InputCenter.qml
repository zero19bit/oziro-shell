import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import Quickshell.Io

ShellPopup {
    id: win
    property var profile: null
    property var defaults: null
    property bool canChange: false
    property bool managed: true
    property bool saved: false
    property string message: ""
    menuWidth: 500
    menuHeight: 535

    function run(action) {
        if (worker.running) return;
        saved = action === "save";
        worker.command = ["python3", "-I", Quickshell.shellPath("input-profile.py"), action];
        if (saved) worker.command = worker.command.concat([JSON.stringify(profile)]);
        worker.running = true;
    }

    function setValue(name, value) {
        if (!canChange || !profile) return;
        const changes = {};
        changes[name] = value;
        profile = Object.assign({}, profile, changes);
    }

    Component.onCompleted: run("status")
    Process {
        id: worker
        stdout: SplitParser {
            onRead: line => {
                try {
                    const state = JSON.parse(line);
                    if (state.error) { win.message = state.error; return; }
                    win.profile = state.profile;
                    win.defaults = state.defaults;
                    win.managed = state.managed;
                    win.canChange = state.canChange;
                    win.message = win.saved ? qsTr("Input settings saved for the Oziro session") : "";
                } catch (_) { win.message = qsTr("Input configuration could not be read"); }
            }
        }
        stderr: StdioCollector {}
    }

    Rectangle {
        palette {
            base: win.prefs.cardColor
            button: win.prefs.cardColor
            buttonText: win.prefs.foreground
            text: win.prefs.foreground
            highlight: win.prefs.accent
            disabled.base: win.prefs.popupColor
            disabled.button: win.prefs.popupColor
            disabled.text: win.prefs.muted
            disabled.buttonText: win.prefs.muted
        }
        x: win.bodyX; y: win.bodyY; width: win.bodyWidth; height: win.bodyHeight
        color: win.prefs.popupColor; border.color: win.prefs.outline; radius: 16
        focus: true
        Keys.onEscapePressed: win.dismiss()
        ColumnLayout {
            anchors.fill: parent; anchors.margins: 16; spacing: 9
            RowLayout {
                Text { Layout.fillWidth: true; text: qsTr("Keyboard and pointing devices"); color: win.prefs.foreground; font.pixelSize: 20; font.weight: Font.DemiBold }
                Chip { prefs: win.prefs; label: qsTr("Close"); onActivated: win.dismiss() }
            }
            Text {
                Layout.fillWidth: true; color: win.prefs.muted; wrapMode: Text.WordWrap
                text: !win.managed ? qsTr("The current input include is managed outside Oziro.")
                    : win.canChange ? qsTr("This profile is stored in the Oziro Niri session.")
                    : qsTr("Sign in to the independent Oziro session to apply input settings.")
            }
            ScrollView {
                id: scroll
                Layout.fillWidth: true; Layout.fillHeight: true; contentWidth: availableWidth
                clip: true
                ColumnLayout {
                    width: scroll.availableWidth; spacing: 6
                    enabled: win.canChange && !worker.running
                    SectionLabel { prefs: win.prefs; label: qsTr("KEYBOARD") }
                    OziroSelect {
                        prefs: win.prefs
                        Accessible.name: qsTr("Keyboard layout")
                        Layout.fillWidth: true
                        model: [
                            {name: qsTr("System layout"), value: ""}, {name: qsTr("English (US)"), value: "us"},
                            {name: "فارسی", value: "ir"}, {name: qsTr("English and Persian · Alt+Shift"), value: "us,ir"},
                            {name: "Deutsch", value: "de"}
                        ]
                        textRole: "name"; valueRole: "value"
                        currentIndex: win.profile ? indexOfValue(win.profile.layout) : 0
                        onActivated: win.setValue("layout", currentValue)
                    }
                    RowLayout {
                        Layout.fillWidth: true
                        Text { Layout.fillWidth: true; color: win.prefs.foreground; text: qsTr("Repeat delay · ms") }
                        SpinBox {
                            Accessible.name: qsTr("Repeat delay in milliseconds")
                            from: 100; to: 1500; stepSize: 25; editable: true
                            value: win.profile ? win.profile.repeatDelay : 600
                            onValueModified: win.setValue("repeatDelay", value)
                        }
                    }
                    RowLayout {
                        Layout.fillWidth: true
                        Text { Layout.fillWidth: true; color: win.prefs.foreground; text: qsTr("Repeat rate · keys/s") }
                        SpinBox {
                            Accessible.name: qsTr("Repeat rate")
                            from: 5; to: 65; editable: true
                            value: win.profile ? win.profile.repeatRate : 25
                            onValueModified: win.setValue("repeatRate", value)
                        }
                    }
                    SectionLabel { prefs: win.prefs; label: qsTr("TOUCHPAD") }
                    Repeater {
                        model: [["tap", qsTr("Tap to click")], ["natural", qsTr("Natural scrolling")], ["dwt", qsTr("Disable while typing")]]
                        RowLayout {
                            id: setting
                            required property var modelData
                            Layout.fillWidth: true
                            Text { Layout.fillWidth: true; text: setting.modelData[1]; color: win.prefs.foreground }
                            Switch {
                                Accessible.name: setting.modelData[1]
                                checked: !!(win.profile && win.profile[setting.modelData[0]])
                                onToggled: win.setValue(setting.modelData[0], checked)
                            }
                        }
                    }
                    Repeater {
                        model: [["touchpadSpeed", qsTr("Touchpad speed")], ["mouseSpeed", qsTr("Mouse speed")]]
                        RowLayout {
                            id: speed
                            required property var modelData
                            Layout.fillWidth: true
                            Text { Layout.preferredWidth: 110; text: speed.modelData[1]; color: win.prefs.foreground }
                            AccentSlider {
                                Layout.fillWidth: true; prefs: win.prefs; Accessible.name: speed.modelData[1]
                                from: -1; to: 1; stepSize: 0.1
                                value: win.profile ? win.profile[speed.modelData[0]] : 0
                                onMoved: win.setValue(speed.modelData[0], Math.round(value * 100) / 100)
                            }
                        }
                    }
                }
            }
            Text { Layout.fillWidth: true; text: win.message; textFormat: Text.PlainText; wrapMode: Text.WordWrap; color: win.prefs.muted }
            RowLayout {
                Item { Layout.fillWidth: true }
                Chip { prefs: win.prefs; label: qsTr("Reset draft"); enabled: win.canChange && !worker.running; onActivated: win.profile = win.defaults }
                Chip { prefs: win.prefs; label: qsTr("Apply"); enabled: win.canChange && !worker.running; onActivated: win.run("save") }
            }
        }
    }
}
