import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.UPower

Scope {
    id: engine
    property string fallbackSource: "unknown"
    readonly property bool monitorRunning: !!UPower.displayDevice && UPower.displayDevice.ready
    readonly property string source: monitorRunning ? (UPower.onBattery ? "battery" : "ac") : fallbackSource
    readonly property var battery: {
        const aggregate = UPower.displayDevice;
        if (aggregate && aggregate.ready && aggregate.isLaptopBattery && aggregate.isPresent) return aggregate;
        for (const device of UPower.devices.values)
            if (device.ready && device.isLaptopBattery && device.isPresent) return device;
        return null;
    }
    readonly property int percentage: battery && battery.percentage >= 0 && battery.percentage <= 1
        ? Math.round(battery.percentage * 100) : -1
    readonly property bool checking: snapshot.running
    function refresh() {
        if (!monitorRunning && !snapshot.running) snapshot.running = true;
    }
    onMonitorRunningChanged: {
        fallbackSource = "unknown";
        if (!monitorRunning) refresh();
    }
    Process {
        id: snapshot
        command: ["timeout","-k","1s","4s","busctl","--system","get-property","org.freedesktop.UPower","/org/freedesktop/UPower","org.freedesktop.UPower","OnBattery"]
        stdout: StdioCollector { id: reply }
        stderr: StdioCollector {}
        onExited: code => {
            const value = code === 0 ? reply.text.trim() : "";
            engine.fallbackSource = value === "b true" ? "battery" : value === "b false" ? "ac" : "unknown";
        }
    }
    // Reconcile only while an actual fallback source is available.
    Timer {
        interval: 30000
        repeat: true
        running: !engine.monitorRunning && engine.fallbackSource !== "unknown"
        onTriggered: engine.refresh()
    }
    Component.onCompleted: refresh()
}
