import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import "AppearanceProfile.js" as Appearance

ShellPopup {
    id: win
    signal openWallpaper()
    signal openSettings()
    property bool sharing: false
    property string profileStatus: ""
    menuWidth: Math.min(540, screen ? Math.max(1,screen.width-24) : 540)
    menuHeight: Math.min(760, screen ? Math.max(1,screen.height-win.prefs.popupMargin-36) : 760)
    Rectangle {
        palette: OziroPalette { prefs: win.prefs }
        focus: true
        Keys.onEscapePressed: { if (!win.dismissBlocked) win.dismiss(); }
        x: win.bodyX; y: win.bodyY; width: win.bodyWidth; height: win.bodyHeight
        radius: 20
        color: win.prefs.popupColor
        border.color: win.prefs.outline
        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 16
            spacing: 12
            RowLayout {
                Text { Layout.fillWidth: true; text: "OZIRO / Theme Studio"; font.pixelSize: 20; font.bold: true; color: win.prefs.foreground }
                Chip { prefs: win.prefs; label: "Settings"; onActivated: win.openSettings() }
                Chip { prefs: win.prefs; label: "Close"; onActivated: win.dismiss() }
            }
            ScrollView {
                id: scroll
                Layout.fillWidth: true
                Layout.fillHeight: true
                rightPadding: 12
                clip: true
                contentWidth: availableWidth
                ScrollBar.horizontal.policy: ScrollBar.AlwaysOff
                ScrollBar.vertical.policy: ScrollBar.AsNeeded
                ColumnLayout {
                    width: scroll.availableWidth
                    spacing: 12
                    SectionLabel { prefs: win.prefs; label: "LIVE PREVIEW" }
                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 114
                        radius: 14
                        color: win.prefs.cardColor
                        border.color: win.prefs.outline
                        Rectangle {
                            anchors { left: parent.left; right: parent.right; top: win.prefs.layoutMode === "bottom" ? undefined : parent.top; bottom: win.prefs.layoutMode === "bottom" ? parent.bottom : undefined; margins: 10 }
                            height: win.prefs.panelHeight * 0.65
                            radius: win.prefs.layoutMode === "floating" ? 10 : 0
                            color: win.prefs.surfaceColor
                            Row {
                                anchors.centerIn: parent; spacing: 6
                                Rectangle { width: 44; height: 20; radius: 6; color: win.prefs.accent
                                    Text { anchors.centerIn: parent; text: "OZIRO"; color: win.prefs.selectedText; font.pixelSize: 9; font.bold: true }
                                }
                                Text { anchors.verticalCenter: parent.verticalCenter; text: win.prefs.clock24Hour ? "14:30" : "2:30 PM"; color: win.prefs.foreground }
                            }
                        }
                        Row {
                            anchors { horizontalCenter: parent.horizontalCenter; bottom: win.prefs.layoutMode === "bottom" ? undefined : parent.bottom; top: win.prefs.layoutMode === "bottom" ? parent.top : undefined; margins: 10 }
                            visible: win.prefs.dockEnabled && !win.prefs.dockSuspended
                            spacing: 5
                            Repeater {
                                model: 4
                                Rectangle {
                                    required property int index
                                    width: win.prefs.dockIconSize * 0.55; height: width; radius: 6
                                    color: index === 0 ? win.prefs.accent : win.prefs.surfaceColor
                                }
                            }
                        }
                    }
                    Chip { prefs: win.prefs; label: "Wallpaper"; onActivated: win.openWallpaper() }
                    SectionLabel { prefs: win.prefs; label: "DESIGN PRESET" }
                    Flow {
                        Layout.fillWidth: true; spacing: 7
                        Repeater {
                            model: win.prefs.themeCatalog
                            Chip {
                                required property var modelData
                                prefs: win.prefs; label: modelData.name; selected: win.prefs.theme === modelData.id
                                onActivated: win.prefs.useThemePack(modelData.id)
                            }
                        }
                    }
                    Text { text: "Accent color"; color: win.prefs.foreground; font.bold: true }
                    Flow {
                        Layout.fillWidth: true; spacing: 8
                        Repeater {
                            model: ["#93d9e9","#a78bfa","#34d399","#fbbf24","#fb7185","#60a5fa","#e2e8f0","#64748b"]
                            Button {
                                id: swatch
                                required property string modelData
                                width: 34; height: 34
                                Accessible.name: "Accent " + modelData
                                onClicked: win.prefs.setAccent(modelData)
                                background: Rectangle {
                                    radius: 10; color: swatch.modelData
                                    border.width: win.prefs.customAccent === swatch.modelData || swatch.activeFocus ? 3 : 1
                                    border.color: win.prefs.foreground
                                }
                            }
                        }
                    }
                    RowLayout {
                        Layout.fillWidth: true
                        TextField {
                            id: hex
                            Layout.fillWidth: true
                            maximumLength: 7
                            placeholderText: "#RRGGBB"
                            text: win.prefs.customAccent
                            color: win.prefs.foreground
                            background: Rectangle { color: win.prefs.cardColor; radius: 8; border.color: win.prefs.outline }
                            onAccepted: { if (/^#[0-9a-fA-F]{6}$/.test(text)) win.prefs.setAccent(text); }
                        }
                        Chip { prefs: win.prefs; label: "Apply"; enabled: /^#[0-9a-fA-F]{6}$/.test(hex.text); onActivated: win.prefs.setAccent(hex.text) }
                        Chip { prefs: win.prefs; label: "Default"; onActivated: { win.prefs.setAccent(""); hex.text = ""; } }
                    }
                    SectionLabel { prefs: win.prefs; label: "PANEL PLACEMENT" }
                    Flow {
                        Layout.fillWidth: true; spacing: 6
                        Repeater {
                            model: ["floating","top","bottom"]
                            Chip { required property string modelData; prefs: win.prefs; label: modelData; selected: win.prefs.layoutMode === modelData; onActivated: win.prefs.layoutMode = modelData }
                        }
                    }
                    Text { text: "Panel height · " + Math.round(panelSize.value) + " px"; color: win.prefs.foreground }
                    AccentSlider {
                        prefs: win.prefs
                        id: panelSize
                        Layout.fillWidth: true
                        from: 30; to: 68; stepSize: 2
                        value: win.prefs.panelHeight
                        onPressedChanged: { if (!pressed) win.prefs.panelHeight = Math.round(value); }
                        Keys.onLeftPressed: { win.prefs.panelHeight = Math.max(30, win.prefs.panelHeight-2); }
                        Keys.onRightPressed: { win.prefs.panelHeight = Math.min(68, win.prefs.panelHeight+2); }
                    }
                    Text { text: "Dock size · " + Math.round(dockSize.value) + " px"; color: win.prefs.foreground }
                    AccentSlider {
                        prefs: win.prefs
                        id: dockSize
                        Layout.fillWidth: true
                        from: 36; to: 64; stepSize: 2
                        value: win.prefs.dockIconSize
                        onPressedChanged: { if (!pressed) win.prefs.dockIconSize = Math.round(value); }
                        Keys.onLeftPressed: { win.prefs.dockIconSize = Math.max(36, win.prefs.dockIconSize-2); }
                        Keys.onRightPressed: { win.prefs.dockIconSize = Math.min(64, win.prefs.dockIconSize+2); }
                    }
                    Flow {
                        Layout.fillWidth: true; spacing: 6
                        Chip { prefs: win.prefs; label: "24-hour clock"; selected: win.prefs.clock24Hour; onActivated: win.prefs.clock24Hour = !win.prefs.clock24Hour }
                        Chip { prefs: win.prefs; label: "Dock"; selected: win.prefs.dockEnabled; onActivated: win.prefs.dockEnabled = !win.prefs.dockEnabled }
                        Chip { prefs: win.prefs; label: "Reduce effects"; selected: win.prefs.eco; onActivated: win.prefs.selectEnergyMode(win.prefs.eco ? "balanced" : "eco") }
                    }
                    SectionLabel { prefs: win.prefs; label: qsTr("TYPOGRAPHY AND COMPONENTS") }
                    Flow {
                        Layout.fillWidth: true; spacing: 6
                        Repeater {
                            model: [["system", qsTr("System font")], ["sans", qsTr("Sans")], ["serif", qsTr("Serif")], ["mono", qsTr("Monospace")]]
                            Chip {
                                required property var modelData
                                prefs: win.prefs; label: modelData[1]
                                selected: win.prefs.appearanceFont === modelData[0]
                                onActivated: win.prefs.appearanceFont = modelData[0]
                            }
                        }
                    }
                    Flow {
                        Layout.fillWidth: true; spacing: 6
                        Chip { prefs: win.prefs; label: qsTr("Rounded controls"); selected: win.prefs.componentStyle === "rounded"; onActivated: win.prefs.componentStyle = "rounded" }
                        Chip { prefs: win.prefs; label: qsTr("Tighter corners"); selected: win.prefs.componentStyle === "compact"; onActivated: win.prefs.componentStyle = "compact" }
                    }
                    SectionLabel { prefs: win.prefs; label: qsTr("SHARE THEME") }
                    Flow {
                        Layout.fillWidth: true; spacing: 6
                        Chip {
                            prefs: win.prefs; label: qsTr("Export JSON")
                            onActivated: {
                                profile.text = Appearance.encode(win.prefs.theme, win.prefs.customAccent,
                                    win.prefs.appearanceFont, win.prefs.componentStyle, win.prefs.wallpaper);
                                win.sharing = true;
                                win.profileStatus = qsTr("The exported theme uses only bundled or solid backgrounds.");
                            }
                        }
                        Chip {
                            prefs: win.prefs; label: qsTr("Paste or edit JSON")
                            onActivated: { win.sharing = true; profile.forceActiveFocus(); }
                        }
                        Chip {
                            prefs: win.prefs; label: qsTr("Copy JSON")
                            enabled: win.sharing && Appearance.parse(profile.text) !== null
                            onActivated: { Quickshell.clipboardText = profile.text; win.profileStatus = qsTr("Theme copied"); }
                        }
                    }
                    TextArea {
                        id: profile
                        visible: win.sharing
                        Layout.fillWidth: true
                        Layout.preferredHeight: 116
                        placeholderText: qsTr("Paste a version 1 Oziro theme")
                        Accessible.name: placeholderText
                        selectByMouse: true
                        wrapMode: TextArea.WrapAnywhere
                        color: win.prefs.foreground
                        font.family: "Monospace"
                        onTextChanged: if (length > 4096) remove(4096, length)
                        background: Rectangle { radius: 7; color: win.prefs.cardColor; border.color: win.prefs.outline }
                    }
                    RowLayout {
                        visible: win.sharing
                        Layout.fillWidth: true
                        Text { Layout.fillWidth: true; text: win.profileStatus; wrapMode: Text.WordWrap; color: win.prefs.muted; font.pixelSize: 12 }
                        Chip {
                            prefs: win.prefs; label: qsTr("Apply theme")
                            enabled: profile.length > 0
                            onActivated: win.profileStatus = win.prefs.importAppearance(profile.text)
                                ? qsTr("Theme applied") : qsTr("This theme contains unsupported values")
                        }
                    }
                }
            }
            Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: win.prefs.outline }
            RowLayout {
                Layout.fillWidth: true
                Text { Layout.fillWidth: true; text: win.prefs.settingsStatus; color: win.prefs.muted; elide: Text.ElideRight; font.pixelSize: 11 }
                Chip { prefs: win.prefs; label: "Reset appearance"; onActivated: { win.prefs.resetAppearance(); hex.text = ""; panelSize.value = win.prefs.panelHeight; dockSize.value = win.prefs.dockIconSize; } }
            }
        }
    }
}
