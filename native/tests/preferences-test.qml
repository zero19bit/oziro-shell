import QtQuick
import Quickshell

ShellRoot {
    Preferences { id: preferences }
    Timer {
        interval: 50
        running: true
        onTriggered: {
            if (Quickshell.env("OZIRO_TEST_PREFS_PHASE") === "write") {
                preferences.theme = "cyber";
                preferences.pinnedApps = ["org.example.Editor", "foot"];
                preferences.dockEdge = "right";
                preferences.quietNotifications = true;
                preferences.interfaceLanguage = "fa";
                preferences.appearanceFont = "serif";
                preferences.componentStyle = "compact";
                preferences.setWidgetConfig([], ["memory", "clock"]);
                if (preferences.status !== "Settings saved") { console.error(preferences.status); Qt.exit(3); return; }
            } else if (preferences.theme !== "cyber" || preferences.enabledWidgets.join(",") !== "memory,clock"
                    || preferences.pinnedApps.join(",") !== "org.example.Editor,foot" || !preferences.quietNotifications
                    || preferences.dockEdge !== "right"
                    || preferences.interfaceLanguage !== "fa" || preferences.appearanceFont !== "serif"
                    || preferences.componentStyle !== "compact") {
                console.error("Preferences did not round-trip", preferences.status);
                Qt.exit(4);
                return;
            }
            console.info("PASS: preferences", Quickshell.env("OZIRO_TEST_PREFS_PHASE"));
            Qt.quit();
        }
    }
}
