import QtQuick
import Quickshell
import Quickshell.Io

Scope {
    id: sys
    property int brightness: -1
    property var power: null
    readonly property string profile: power && power.ppd && power.ppd.profile || qsTr("Unavailable")
    readonly property var profiles: power && power.allowedProfiles || []
    readonly property string profilePolicy: {
        if (!power) return qsTr("Checking power providers…");
        switch (power.policy) {
        case "conflict": return qsTr("ASUS and PPD services are both active. Profile controls are read-only.");
        case "ppd": return qsTr("Profile changes use the active PPD-compatible service.");
        case "asus-read-only": return qsTr("ASUS platform policy is available for inspection.");
        case "bus-unavailable": return qsTr("The system bus is unavailable.");
        default: return qsTr("No controllable power profile provider was detected.");
        }
    }
    property string message: "Reading system state"
    property string actionError: ""
    readonly property bool busy: runner.running
    function request(action, value) {
        if (busy) return;
        if (Quickshell.env("OZIRO_NESTED_PREVIEW") === "1" && action !== "status") { message = "Hardware changes disabled in nested preview"; return; }
        actionError = "";
        message = action === "status" ? "Refreshing…" : "Applying…";
        runner.command = ["bash", Quickshell.shellPath("system-controls.sh"), action, action === "status" ? "levels" : value || ""];
        runner.running = true;
    }
    function consume(line) {
        const eq = line.indexOf("=");
        if (eq < 0) return;
        const key = line.slice(0,eq), value = line.slice(eq+1).trim();
        if (key === "brightness") {
            brightness = /^\d{1,3}$/.test(value) && Number(value) <= 100 ? Number(value) : -1;
        } else if (key === "power") {
            try {
                power = JSON.parse(value);
                actionError = power.error || "";
            } catch (_) {
                power = null;
                actionError = qsTr("Power status could not be read.");
            }
        } else if (key === "result") {
            message = actionError || (value === "ok" ? qsTr("System state refreshed") : qsTr("The provider rejected the action."));
        }
    }
    Process {
        id: runner
        stdout: SplitParser { onRead: data => sys.consume(data) }
        stderr: StdioCollector {}
        onExited: (code, status) => {
            if (code !== 0) sys.message = sys.actionError || qsTr("The provider request failed.");
        }
    }
    Component.onCompleted: request("status", "")
}
