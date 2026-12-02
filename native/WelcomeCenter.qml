import QtQuick
import QtQuick.Layouts

ShellPopup {
    id: win
    signal openAppearance()
    signal openWallpaper()
    signal openShortcuts()
    signal openSettings()
    signal openControls()
    signal openPrivacy()
    menuWidth: 480
    menuHeight: 430
    alignment: "center"

    function local(english, farsi) { return prefs.persianInterface ? farsi : english; }
    function complete() {
        prefs.completedWelcome = true;
        dismiss();
    }

    Rectangle {
        palette: OziroPalette { prefs: win.prefs }
        x: win.bodyX; y: win.bodyY; width: win.bodyWidth; height: win.bodyHeight
        radius: 16; color: win.prefs.popupColor; border.color: win.prefs.outline
        focus: true
        Keys.onEscapePressed: win.complete()
        ColumnLayout {
            anchors.fill: parent; anchors.margins: 16; spacing: 8
            LayoutMirroring.enabled: win.prefs.persianInterface
            LayoutMirroring.childrenInherit: true
            RowLayout {
                Layout.fillWidth: true; spacing: 10
                Image {
                    source: Qt.resolvedUrl("oziro-mark.svg")
                    Layout.preferredWidth: 42; Layout.preferredHeight: 42
                    sourceSize.width: 64; sourceSize.height: 64
                }
                Text { Layout.fillWidth: true; wrapMode: Text.WordWrap; text: win.local("Welcome to Oziro", "به اوزیرو خوش آمدید"); color: win.prefs.foreground; font.pixelSize: 24; font.weight: Font.DemiBold }
            }
            Text {
                Layout.fillWidth: true; wrapMode: Text.WordWrap
                text: win.local("Use the panel to switch workspaces and the dock to reopen your apps. Right-click the wallpaper for desktop tools.",
                                "برای تغییر فضای کاری از نوار بالا و برای باز کردن دوبارهٔ برنامه‌ها از داک استفاده کنید. ابزارهای میزکار در منوی کلیک راستِ پس‌زمینه هستند.")
                color: win.prefs.muted
            }
            MenuRow { Layout.fillWidth: true; prefs: win.prefs; label: win.local("Choose a theme", "انتخاب پوسته"); trailing: "›"; onActivated: { win.prefs.completedWelcome = true; win.openAppearance(); } }
            MenuRow { Layout.fillWidth: true; prefs: win.prefs; label: win.local("Choose wallpaper", "انتخاب پس‌زمینه"); trailing: "›"; onActivated: { win.prefs.completedWelcome = true; win.openWallpaper(); } }
            MenuRow { Layout.fillWidth: true; prefs: win.prefs; label: win.local("Keyboard shortcuts", "میان‌برهای صفحه‌کلید"); trailing: "›"; onActivated: { win.prefs.completedWelcome = true; win.openShortcuts(); } }
            MenuRow { Layout.fillWidth: true; prefs: win.prefs; label: win.local("Control Center", "مرکز کنترل"); trailing: "›"; onActivated: { win.prefs.completedWelcome = true; win.openControls(); } }
            MenuRow { Layout.fillWidth: true; prefs: win.prefs; label: win.local("Privacy settings", "تنظیمات حریم خصوصی"); trailing: "›"; onActivated: { win.prefs.completedWelcome = true; win.openPrivacy(); } }
            Item { Layout.fillHeight: true }
            Text { Layout.fillWidth: true; text: win.local("University of Tabriz · Harekat Festival", "دانشگاه تبریز · جشنوارهٔ حرکت"); color: win.prefs.muted; font.pixelSize: 12 }
            Chip { Layout.alignment: Qt.AlignRight; prefs: win.prefs; label: win.local("Done", "پایان"); onActivated: win.complete() }
        }
    }
}
