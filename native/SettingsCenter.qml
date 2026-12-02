import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import "SettingsDirectory.js" as Directory

FloatingWindow {
    id: win
    required property var prefs
    signal dismiss()
    signal openAppearance()
    signal openWallpaper()
    signal openEnergy()
    signal openFans()
    signal openControls()
    signal openWifi()
    signal openBluetooth()
    signal openAudio()
    signal openShortcuts()
    signal openWidgets()
    signal openTray()
    signal openLock()
    signal openPower()
    signal openNotifications()
    signal openLauncher()
    signal openMonitor()
    signal openWorkspaces()
    signal openScreenshots()
    signal openWelcome()
    signal openClipboard()
    signal openApplications()
    signal openDisplayControls()
    signal openInput()
    property string fileMessage: ""
    signal captureArea()
    property string section: "Appearance"
    readonly property bool persian: prefs.persianInterface
    function local(english, farsi) { return persian ? farsi : english; }
    title: local("System Settings", "تنظیمات سیستم")
    implicitWidth: 840
    implicitHeight: 570
    minimumSize: Qt.size(620,420)
    color: win.prefs.popupColor
    onVisibleChanged: { if (!visible) Qt.callLater(win.dismiss); }
    RowLayout {
        palette: OziroPalette { prefs: win.prefs }
        anchors.fill: parent; spacing: 0
        LayoutMirroring.enabled: win.persian
        LayoutMirroring.childrenInherit: true
        Rectangle {
            Layout.preferredWidth: 205; Layout.fillHeight: true; color: win.prefs.cardColor
            ColumnLayout {
                anchors.fill: parent; anchors.margins: 14; spacing: 5
                RowLayout {
                    Image { source: Qt.resolvedUrl("oziro-mark.svg"); Layout.preferredWidth: 24; Layout.preferredHeight: 24; sourceSize.width: 32; sourceSize.height: 32 }
                    Text { Layout.fillWidth: true; text: win.title; color: win.prefs.foreground; font.pixelSize: 17; font.weight: Font.DemiBold }
                }
                TextField {
                    id: search
                    palette: OziroPalette { prefs: win.prefs }
                    Layout.fillWidth: true
                    placeholderText: win.local("Search settings", "جست‌وجوی تنظیمات")
                    Accessible.name: placeholderText
                    maximumLength: 80
                    onTextChanged: nav.currentIndex = 0
                    Keys.onDownPressed: if (nav.count) nav.incrementCurrentIndex()
                    Keys.onUpPressed: if (nav.count) nav.decrementCurrentIndex()
                    onAccepted: if (nav.currentItem) win.section = nav.currentItem.modelData[0]
                }
                Shortcut { sequences: [StandardKey.Find]; onActivated: search.forceActiveFocus() }
                Text { visible: nav.count === 0; Layout.fillWidth: true; text: win.local("No matching sections", "بخشی پیدا نشد"); color: win.prefs.muted; wrapMode: Text.WordWrap }
                ListView {
                    id: nav
                    Layout.fillWidth: true; Layout.fillHeight: true
                    model: Directory.filter(search.text)
                    clip: true
                    ScrollBar.vertical: ScrollBar {}
                    delegate: MenuRow {
                        required property var modelData
                        width: ListView.view.width - 6
                        prefs: win.prefs
                        label: modelData[win.persian ? 1 : 0]
                        selected: win.section === modelData[0]
                            || (search.activeFocus && ListView.isCurrentItem)
                        onActivated: win.section = modelData[0]
                    }
                }
                Text { text: win.prefs.revision; color: win.prefs.muted; font.pixelSize: 11 }
            }
        }
        Rectangle { Layout.fillHeight: true; Layout.preferredWidth: 1; color: win.prefs.outline }
        ColumnLayout {
            Layout.fillWidth: true; Layout.fillHeight: true; Layout.margins: 22; spacing: 16
            RowLayout {
                Text { Layout.fillWidth: true; text: Directory.title(win.section, win.persian); color: win.prefs.foreground; font.pixelSize: 23; font.weight: Font.DemiBold }
                Chip { prefs: win.prefs; label: win.local("Close", "بستن"); onActivated: win.dismiss() }
            }
            ScrollView {
                id: scroll; Layout.fillWidth: true; Layout.fillHeight: true; clip: true; contentWidth: availableWidth
                ScrollBar.horizontal.policy: ScrollBar.AlwaysOff
                ColumnLayout {
                    width: scroll.availableWidth; spacing: 14
                    ColumnLayout {
                        visible: win.section === "Overview"; Layout.fillWidth: true; spacing: 9
                        Text { Layout.fillWidth: true; wrapMode: Text.WordWrap; text: win.local("Make this desktop yours", "میزکار را برای خودتان تنظیم کنید"); color: win.prefs.foreground; font.pixelSize: 24 }
                        MenuRow { Layout.fillWidth: true; prefs: win.prefs; label: win.local("Welcome guide", "راهنمای شروع"); trailing: "›"; onActivated: win.openWelcome() }
                        MenuRow { Layout.fillWidth: true; prefs: win.prefs; label: win.local("Appearance and wallpaper", "ظاهر و پس‌زمینه"); trailing: "›"; onActivated: win.section = "Appearance" }
                        MenuRow { Layout.fillWidth: true; prefs: win.prefs; label: win.local("Control Center", "مرکز کنترل"); trailing: "›"; onActivated: win.openControls() }
                        MenuRow { Layout.fillWidth: true; prefs: win.prefs; label: win.local("Keyboard shortcuts", "میان‌برهای صفحه‌کلید"); trailing: "›"; onActivated: win.section = "Keyboard" }
                    }
                    ColumnLayout {
                        visible: win.section==="Appearance"; Layout.fillWidth: true; spacing: 12
                        Text { text: win.local("Theme and matching wallpaper", "پوسته و پس‌زمینهٔ هماهنگ"); color: win.prefs.muted; font.pixelSize: 12 }
                        GridLayout {
                            Layout.fillWidth: true; columns: 2; columnSpacing: 10; rowSpacing: 10
                            Repeater {
                                model: win.prefs.themeCatalog
                                AbstractButton {
                                    id: tile
                                    required property var modelData
                                    Layout.fillWidth: true; implicitHeight: 116
                                    Accessible.name: modelData.name
                                    onClicked: win.prefs.useThemePack(modelData.id)
                                    background: Rectangle { radius: 7; color: "transparent"; border.width: win.prefs.theme===tile.modelData.id || tile.activeFocus ? 2 : 1; border.color: win.prefs.theme===tile.modelData.id || tile.activeFocus ? win.prefs.accent : win.prefs.outline }
                                    contentItem: ColumnLayout {
                                        spacing: 5
                                        Rectangle {
                                            Layout.fillWidth: true; Layout.preferredHeight: 76; radius: 4; color: tile.modelData.bg; clip: true
                                            Image { anchors.fill: parent; source: win.prefs.themeWallpaper(tile.modelData.id); sourceSize.width: 320; sourceSize.height: 180; fillMode: Image.PreserveAspectCrop; asynchronous: true }
                                            Rectangle { anchors.left: parent.left; anchors.right: parent.right; height: 6; color: tile.modelData.surface }
                                            Rectangle { anchors.centerIn: parent; width: parent.width*0.55; height: 24; radius: 3; color: tile.modelData.surface }
                                        }
                                        Text { Layout.alignment: Qt.AlignHCenter; text: tile.modelData.name; color: win.prefs.foreground; font.pixelSize: 12 }
                                    }
                                }
                            }
                        }
                        Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: win.prefs.outline }
                        MenuRow { Layout.fillWidth: true; prefs: win.prefs; label: win.local("Accent color and advanced appearance", "رنگ تأکیدی و تنظیمات پیشرفتهٔ ظاهر"); trailing: "›"; onActivated: win.openAppearance() }
                    }
                    ColumnLayout {
                        visible: win.section === "Themes"; Layout.fillWidth: true; spacing: 9
                        MenuRow { Layout.fillWidth: true; prefs: win.prefs; label: win.local("Open Theme Studio", "باز کردن استودیوی پوسته"); trailing: "›"; onActivated: win.openAppearance() }
                        MenuRow { Layout.fillWidth: true; prefs: win.prefs; label: win.local("Browse preset themes", "دیدن پوسته‌های آماده"); trailing: "›"; onActivated: win.section = "Appearance" }
                    }
                    ColumnLayout {
                        visible: win.section==="Dock"; Layout.fillWidth: true; spacing: 12
                        RowLayout { Layout.fillWidth: true; Text { Layout.fillWidth: true; text: win.local("Show Dock", "نمایش داک"); color: win.prefs.foreground } Switch { Accessible.name: win.local("Show Dock", "نمایش داک"); checked: win.prefs.dockEnabled; onToggled: win.prefs.dockEnabled=checked } }
                        RowLayout { Layout.fillWidth: true; Text { Layout.fillWidth: true; text: win.local("Dock magnification", "بزرگ‌نمایی داک"); color: win.prefs.foreground } Switch { Accessible.name: win.local("Dock magnification", "بزرگ‌نمایی داک"); checked: win.prefs.dockMagnification; onToggled: win.prefs.dockMagnification=checked } }
                        Text { text: win.local("Dock position", "موقعیت داک"); color: win.prefs.muted }
                        Flow {
                            Layout.fillWidth: true; spacing: 6
                            Repeater {
                                model: [["auto", win.local("Opposite panel", "مقابل نوار")], ["left", win.local("Left", "چپ")], ["right", win.local("Right", "راست")]]
                                Chip {
                                    required property var modelData
                                    prefs: win.prefs; label: modelData[1]; selected: win.prefs.dockEdge === modelData[0]
                                    onActivated: win.prefs.dockEdge = modelData[0]
                                }
                            }
                        }
                        Text { Layout.fillWidth: true; wrapMode: Text.WordWrap; text: win.local("Drag pinned icons to reorder them when the Dock fits on screen.", "اگر داک در نمایشگر جا می‌شود، برای تغییر ترتیب آیکون‌ها آن‌ها را بکشید."); color: win.prefs.muted; font.pixelSize: 12 }
                        Text { Layout.fillWidth: true; visible: win.prefs.eco; wrapMode: Text.WordWrap; text: "Magnification paused · " + win.prefs.energyReason; color: win.prefs.muted; font.pixelSize: 12 }
                        MenuRow { Layout.fillWidth: true; visible: win.prefs.eco; prefs: win.prefs; label: "Use Balanced energy mode"; trailing: "›"; onActivated: win.prefs.selectEnergyMode("balanced") }
                        MenuRow { Layout.fillWidth: true; prefs: win.prefs; label: win.local("Dock icon size", "اندازهٔ آیکون‌های داک"); trailing: "›"; onActivated: win.openAppearance() }
                    }
                    ColumnLayout {
                        visible: win.section === "Panel"; Layout.fillWidth: true; spacing: 12
                        RowLayout { Layout.fillWidth: true; Text { Layout.fillWidth: true; text: win.local("24-hour clock", "ساعت ۲۴ ساعته"); color: win.prefs.foreground } Switch { Accessible.name: win.local("24-hour clock", "ساعت ۲۴ ساعته"); checked: win.prefs.clock24Hour; onToggled: win.prefs.clock24Hour=checked } }
                        Text { text: win.local("Menu bar position", "موقعیت نوار"); color: win.prefs.muted; font.pixelSize: 12 }
                        Flow { Layout.fillWidth: true; spacing: 6; Repeater { model: ["top","floating","bottom"]; Chip { required property string modelData; prefs: win.prefs; label: modelData; selected: win.prefs.layoutMode===modelData; onActivated: win.prefs.layoutMode=modelData } } }
                        MenuRow { Layout.fillWidth: true; prefs: win.prefs; label: win.local("Panel height", "ارتفاع نوار"); trailing: "›"; onActivated: win.openAppearance() }
                        MenuRow { Layout.fillWidth: true; prefs: win.prefs; label: win.local("System tray", "سینی سیستم"); trailing: "›"; onActivated: win.openTray() }
                    }
                    ColumnLayout {
                        visible: win.section === "Workspaces"; Layout.fillWidth: true; spacing: 9
                        MenuRow { Layout.fillWidth: true; prefs: win.prefs; label: win.local("Manage workspaces and windows", "مدیریت فضاهای کاری و پنجره‌ها"); trailing: "›"; enabled: win.prefs.compositorReady; onActivated: win.openWorkspaces() }
                        Text { Layout.fillWidth: true; visible: !win.prefs.compositorReady; color: win.prefs.muted; wrapMode: Text.WordWrap; text: win.local("Niri IPC unavailable", "ارتباط با Niri برقرار نیست") }
                    }
                    ColumnLayout {
                        visible: win.section==="Wallpapers"; Layout.fillWidth: true; spacing: 12
                        Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 140; radius: 8; color: win.prefs.wallpaper.color; clip: true
                            Image { anchors.fill: parent; source: win.prefs.wallpaperUrl; fillMode: Image.PreserveAspectCrop; sourceSize.width: 480; sourceSize.height: 270; asynchronous: true; cache: false }
                        }
                        RowLayout { Layout.fillWidth: true; Text { Layout.fillWidth: true; text: win.local("Show wallpaper", "نمایش پس‌زمینه"); color: win.prefs.foreground } Switch { Accessible.name: win.local("Show wallpaper", "نمایش پس‌زمینه"); checked: win.prefs.wallpaper.enabled; onToggled: win.prefs.updateWallpaper("enabled",checked) } }
                        MenuRow { Layout.fillWidth: true; prefs: win.prefs; label: win.local("Choose wallpaper", "انتخاب پس‌زمینه"); trailing: "›"; onActivated: win.openWallpaper() }
                    }
                    ColumnLayout {
                        visible: ["Network","Bluetooth","Audio"].includes(win.section); Layout.fillWidth: true; spacing: 12
                        Text { visible: win.section === "Network"; Layout.fillWidth: true; text: win.local("Wi-Fi", "وای‌فای") + " · " + win.prefs.wifiStatus; color: win.prefs.foreground }
                        Text { visible: win.section === "Network"; Layout.fillWidth: true; text: win.local("Ethernet", "اترنت") + " · " + win.prefs.wiredStatus; color: win.prefs.foreground }
                        Repeater {
                            model: win.section === "Network" ? win.prefs.wiredDevices.slice(0, 8) : []
                            Text {
                                required property var modelData
                                Layout.fillWidth: true; textFormat: Text.PlainText
                                text: modelData.name + " · " + (modelData.connected
                                    ? win.local("Connected", "متصل") : win.local("Disconnected", "قطع"))
                                color: win.prefs.muted
                            }
                        }
                        MenuRow { visible: win.section === "Network"; Layout.fillWidth: true; prefs: win.prefs; label: win.local("Wi-Fi networks", "شبکه‌های وای‌فای"); trailing: "›"; onActivated: win.openWifi() }
                        Text { visible: win.section === "Bluetooth"; Layout.fillWidth: true; text: win.local("Bluetooth", "بلوتوث") + " · " + win.prefs.bluetoothStatus; color: win.prefs.foreground }
                        MenuRow { visible: win.section === "Bluetooth"; Layout.fillWidth: true; prefs: win.prefs; label: win.local("Bluetooth devices", "دستگاه‌های بلوتوث"); trailing: "›"; onActivated: win.openBluetooth() }
                        MenuRow { visible: win.section === "Audio"; Layout.fillWidth: true; prefs: win.prefs; label: win.local("Audio devices and streams", "دستگاه‌ها و جریان‌های صدا"); trailing: "›"; onActivated: win.openAudio() }
                    }
                    ColumnLayout {
                        visible: win.section === "Display"; Layout.fillWidth: true; spacing: 12
                        Repeater {
                            model: win.section === "Display" ? Quickshell.screens : []
                            Text {
                                required property var modelData
                                Layout.fillWidth: true; wrapMode: Text.WordWrap; textFormat: Text.PlainText
                                text: modelData.name + " · " + modelData.width + " × " + modelData.height + win.local(" logical px", " پیکسل منطقی")
                                color: win.prefs.foreground
                            }
                        }
                        MenuRow { Layout.fillWidth: true; prefs: win.prefs; label: win.local("Backlight in Control Center", "روشنایی در مرکز کنترل"); trailing: "›"; onActivated: win.openControls() }
                        MenuRow { Layout.fillWidth: true; prefs: win.prefs; label: win.local("Display modes and arrangement", "حالت و چیدمان نمایشگرها"); trailing: "›"; enabled: win.prefs.compositorReady; onActivated: win.openDisplayControls() }
                    }
                    ColumnLayout {
                        visible: win.section === "Keyboard"; Layout.fillWidth: true; spacing: 12
                        Text { Layout.fillWidth: true; text: "Screenshot shortcuts (Oziro login)"; color: win.prefs.foreground; font.weight: Font.Medium }
                        Text { Layout.fillWidth: true; text: "Print / Super+Shift+S  ·  Select area\nCtrl+Print / Super+Shift+3  ·  Focused screen\nAlt+Print / Super+Shift+4  ·  Focused window"; color: win.prefs.muted; wrapMode: Text.WordWrap }
                        MenuRow { Layout.fillWidth: true; prefs: win.prefs; label: "Capture an area"; enabled: win.prefs.canCapture; trailing: "›"; onActivated: win.captureArea() }
                        MenuRow { Layout.fillWidth: true; prefs: win.prefs; label: win.local("Screenshot Center", "مرکز تصویربرداری"); trailing: "›"; onActivated: win.openScreenshots() }
                        MenuRow { Layout.fillWidth: true; prefs: win.prefs; label: "Manage keyboard shortcuts"; trailing: "›"; onActivated: win.openShortcuts() }
                        MenuRow { Layout.fillWidth: true; prefs: win.prefs; label: win.local("Keyboard layout and repeat", "چیدمان و تکرار کلید"); trailing: "›"; onActivated: win.openInput() }
                        Text { Layout.fillWidth: true; wrapMode: Text.WordWrap; text: "Custom app shortcuts are stored in Oziro's own configuration and do not modify the host desktop."; color: win.prefs.muted }
                    }
                    ColumnLayout {
                        visible: win.section === "Mouse and Touchpad"; Layout.fillWidth: true; spacing: 12
                        MenuRow { Layout.fillWidth: true; prefs: win.prefs; label: win.local("Pointer speed and touchpad gestures", "سرعت نشانگر و تنظیمات تاچ‌پد"); trailing: "›"; onActivated: win.openInput() }
                    }
                    ColumnLayout {
                        visible: win.section==="Power"; Layout.fillWidth: true; spacing: 12
                        Text { text: "Energy mode"; color: win.prefs.muted; font.pixelSize: 12 }
                        Flow { Layout.fillWidth: true; spacing: 6; Repeater { model: ["adaptive","balanced","eco"]; Chip { required property string modelData; prefs: win.prefs; label: modelData; selected: win.prefs.energyMode===modelData; onActivated: win.prefs.selectEnergyMode(modelData) } } }
                        MenuRow { Layout.fillWidth: true; prefs: win.prefs; label: "Battery and energy"; trailing: "›"; onActivated: win.openEnergy() }
                        MenuRow { Layout.fillWidth: true; prefs: win.prefs; label: "Command Center"; trailing: "›"; onActivated: win.openFans() }
                        MenuRow { Layout.fillWidth: true; prefs: win.prefs; label: "Power menu"; trailing: "›"; onActivated: win.openPower() }
                    }
                    ColumnLayout {
                        visible: ["Applications", "Widgets"].includes(win.section); Layout.fillWidth: true; spacing: 8
                        MenuRow { visible: win.section === "Applications"; Layout.fillWidth: true; prefs: win.prefs; label: win.local("Application launcher and favorites", "اجراکنندهٔ برنامه‌ها و علاقه‌مندی‌ها"); trailing: "›"; onActivated: win.openLauncher() }
                        MenuRow { visible: win.section === "Applications"; Layout.fillWidth: true; prefs: win.prefs; label: win.local("Software and Updates", "نرم‌افزار و به‌روزرسانی‌ها"); trailing: "›"; onActivated: win.openApplications() }
                        MenuRow {
                            visible: win.section === "Applications"
                            Layout.fillWidth: true; prefs: win.prefs; label: win.local("Open home folder", "باز کردن پوشهٔ خانه"); trailing: "›"
                            onActivated: {
                                const home = Quickshell.env("HOME");
                                const opened = home && Qt.openUrlExternally("file://" + home.split("/").map(encodeURIComponent).join("/"));
                                win.fileMessage = opened ? "" : win.local("No file manager is available", "مدیر پرونده در دسترس نیست");
                            }
                        }
                        Text { Layout.fillWidth: true; visible: win.section === "Applications" && text.length > 0; text: win.fileMessage; wrapMode: Text.WordWrap; color: win.prefs.warning }
                        MenuRow { visible: win.section === "Widgets"; Layout.fillWidth: true; prefs: win.prefs; label: win.local("Manage widgets", "مدیریت ابزارک‌ها"); trailing: "›"; onActivated: win.openWidgets() }
                    }
                    ColumnLayout {
                        visible: win.section === "Notifications"; Layout.fillWidth: true; spacing: 10
                        RowLayout {
                            Text { Layout.fillWidth: true; text: "Do not disturb"; color: win.prefs.foreground }
                            Switch { Accessible.name: "Do not disturb"; enabled: !!win.prefs.notificationBackend; checked: win.prefs.quietNotifications; onToggled: win.prefs.quietNotifications = checked }
                        }
                        Text { Layout.fillWidth: true; wrapMode: Text.WordWrap; text: win.prefs.notificationBackend ? "History is kept in this session's memory." : "Notification service unavailable in this session."; color: win.prefs.muted }
                        MenuRow { Layout.fillWidth: true; prefs: win.prefs; label: "Open Notification Center"; trailing: "›"; onActivated: win.openNotifications() }
                    }
                    ColumnLayout {
                        visible: win.section === "Security"; Layout.fillWidth: true; spacing: 10
                        MenuRow { Layout.fillWidth: true; prefs: win.prefs; label: win.local("Lock Screen", "قفل صفحه"); trailing: "›"; enabled: !win.prefs.nestedPreview; onActivated: win.openLock() }
                        Text { Layout.fillWidth: true; wrapMode: Text.WordWrap; text: win.local("Manual locking uses Hyprlock. The preview disables the lock action.", "قفل دستی با Hyprlock انجام می‌شود. در پیش‌نمایش، قفل غیرفعال است."); color: win.prefs.muted }
                    }
                    ColumnLayout {
                        visible: win.section === "Privacy"; Layout.fillWidth: true; spacing: 10
                        Text { Layout.fillWidth: true; wrapMode: Text.WordWrap; text: win.local("Notification history is stored in this session’s memory. You can dismiss messages individually or clear the history.", "تاریخچهٔ اعلان‌ها در حافظهٔ همین نشست می‌ماند. می‌توانید هر اعلان یا کل تاریخچه را پاک کنید."); color: win.prefs.muted }
                        MenuRow { Layout.fillWidth: true; prefs: win.prefs; label: win.local("Notification history", "تاریخچهٔ اعلان‌ها"); trailing: "›"; onActivated: win.openNotifications() }
                        MenuRow { Layout.fillWidth: true; prefs: win.prefs; label: win.local("Clipboard privacy and history", "حریم خصوصی و تاریخچهٔ کلیپ‌بورد"); trailing: "›"; onActivated: win.openClipboard() }
                    }
                    ColumnLayout {
                        visible: win.section === "Accessibility"; Layout.fillWidth: true; spacing: 10
                        SectionLabel { prefs: win.prefs; label: win.local("SETTINGS LANGUAGE", "زبان تنظیمات") }
                        Flow {
                            Layout.fillWidth: true; spacing: 6
                            Repeater {
                                model: [["system", win.local("System", "زبان سیستم")], ["en", "English"], ["fa", "فارسی"]]
                                Chip {
                                    required property var modelData
                                    prefs: win.prefs; label: modelData[1]
                                    selected: win.prefs.interfaceLanguage === modelData[0]
                                    onActivated: win.prefs.interfaceLanguage = modelData[0]
                                }
                            }
                        }
                        RowLayout {
                            Layout.fillWidth: true
                            Text { Layout.fillWidth: true; text: win.local("Reduce effects", "کاهش جلوه‌ها"); color: win.prefs.foreground }
                            Switch { Accessible.name: win.local("Reduce effects", "کاهش جلوه‌ها"); checked: win.prefs.reduceEffects; onToggled: win.prefs.reduceEffects = checked }
                        }
                    }
                    ColumnLayout {
                        visible: win.section === "Updates"; Layout.fillWidth: true; spacing: 10
                        Text { Layout.fillWidth: true; text: win.local("Installed revision", "نسخهٔ نصب‌شده") + " · " + win.prefs.revision; color: win.prefs.foreground }
                        MenuRow { Layout.fillWidth: true; prefs: win.prefs; label: win.local("Inspect available package updates", "بررسی به‌روزرسانی بسته‌ها"); trailing: "›"; onActivated: win.openApplications() }
                    }
                    ColumnLayout {
                        visible: win.section === "Developer Settings"; Layout.fillWidth: true; spacing: 10
                        Text { text: win.prefs.compositorReady ? "Niri IPC connected" : "Niri IPC unavailable"; color: win.prefs.foreground }
                        MenuRow { Layout.fillWidth: true; prefs: win.prefs; label: "Command Center"; trailing: "›"; onActivated: win.openFans() }
                        MenuRow { Layout.fillWidth: true; prefs: win.prefs; label: "System Monitor"; trailing: "›"; onActivated: win.openMonitor() }
                    }
                    ColumnLayout {
                        visible: win.section==="About Oziro"; Layout.fillWidth: true; spacing: 10
                        Text { text: "Oziro"; color: win.prefs.foreground; font.pixelSize: 32; font.weight: Font.DemiBold }
                        Text { text: win.local("Harekat Festival Edition", "نسخهٔ جشنوارهٔ حرکت") + " · " + win.prefs.revision; color: win.prefs.foreground; font.pixelSize: 16 }
                        Text { Layout.fillWidth: true; wrapMode: Text.WordWrap; text: win.prefs.loginSession ? "Independent experimental login" : win.prefs.nestedPreview ? "Development preview" : "Existing desktop session"; color: win.prefs.muted }
                        Text { text: "University of Tabriz · Harekat Festival"; color: win.prefs.muted }
                        SectionLabel { prefs: win.prefs; label: "SESSION" }
                        Text { text: win.prefs.compositorReady ? "Niri IPC connected" : "Niri IPC unavailable"; color: win.prefs.foreground }
                        Text { text: "QML · Quickshell · Wayland"; color: win.prefs.muted }
                        SectionLabel { prefs: win.prefs; label: "QUICK START" }
                        MenuRow { Layout.fillWidth: true; prefs: win.prefs; label: "Find and launch applications"; trailing: "›"; onActivated: win.openLauncher() }
                        MenuRow { Layout.fillWidth: true; prefs: win.prefs; label: "Choose your theme and accent"; trailing: "›"; onActivated: win.openAppearance() }
                    }
                }
            }
            Text { Layout.fillWidth: true; text: win.prefs.settingsStatus; color: win.prefs.muted; font.pixelSize: 11 }
        }
    }
}
