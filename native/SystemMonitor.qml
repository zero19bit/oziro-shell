import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import Quickshell.Io

FloatingWindow {
    id: win
    required property var prefs
    signal dismiss()
    title: "System Monitor"
    implicitWidth: 650
    implicitHeight: 448
    minimumSize: Qt.size(420, 330)
    color: prefs.popupColor
    onClosed: dismiss()

    property var cpu: null
    property real cpuPercent: -1
    property var memory: null
    property var storage: null
    property var gpus: []
    property bool receivedSample: false
    property string message: "Reading system metrics…"

    function read(inventory) {
        if (worker.running) return;
        receivedSample = false;
        const command = ["python3", "-I", Quickshell.shellPath("system-monitor.py")];
        if (inventory) command.push("--inventory");
        worker.command = command;
        worker.running = true;
    }

    function consume(line) {
        try {
            const next = JSON.parse(line);
            if (!next || next.cpu === undefined || next.memory === undefined) return;
            const total = cpu && next.cpu ? next.cpu.total - cpu.total : 0;
            const idle = cpu && next.cpu ? next.cpu.idle - cpu.idle : -1;
            cpuPercent = total > 0 && idle >= 0 && idle <= total ? 100 * (total - idle) / total : -1;
            cpu = next.cpu;
            memory = next.memory;
            if (next.gpus !== undefined) {
                storage = next.storage;
                gpus = next.gpus;
            }
            receivedSample = true;
            message = "CPU and RAM update every 3 seconds while open";
        } catch (error) {
            console.warn("Oziro System Monitor: unreadable sample");
        }
    }

    function sizeText(bytes) { return (bytes / (1024 * 1024 * 1024)).toFixed(1) + " GiB"; }
    function usageText(value) { return value ? sizeText(value.used) + " / " + sizeText(value.total) : "Unavailable"; }

    Process {
        id: worker
        stdout: SplitParser { onRead: data => win.consume(data) }
        stderr: StdioCollector {}
        onExited: code => {
            if (code === 0 && win.receivedSample) return;
            win.cpu = null;
            win.cpuPercent = -1;
            win.memory = null;
            win.message = "System sample unavailable";
        }
    }
    Timer { interval: 3000; repeat: true; running: win.visible; onTriggered: win.read(false) }
    Component.onCompleted: read(true)

    ColumnLayout {
        anchors.fill: parent; anchors.margins: 18; spacing: 12
        RowLayout {
            Text { Layout.fillWidth: true; text: win.title; color: win.prefs.foreground; font.pixelSize: 23; font.weight: Font.DemiBold }
            Chip { prefs: win.prefs; label: "Refresh"; enabled: !worker.running; onActivated: win.read(true) }
            Chip { prefs: win.prefs; label: "Close"; onActivated: win.dismiss() }
        }
        ScrollView {
            id: scroll
            Layout.fillWidth: true; Layout.fillHeight: true; contentWidth: availableWidth; clip: true
            ScrollBar.horizontal.policy: ScrollBar.AlwaysOff
            ColumnLayout {
                width: scroll.availableWidth; spacing: 8
                Repeater {
                    model: [
                        {name: "CPU", reading: win.cpuPercent >= 0 ? win.cpuPercent.toFixed(1) + "%" : win.cpu ? "Sampling…" : "Unavailable",
                            detail: win.cpu && win.cpu.cores > 0 ? win.cpu.cores + " logical processors" : "Aggregate processor usage",
                            fraction: win.cpuPercent / 100},
                        {name: "Memory", reading: win.usageText(win.memory), detail: "Used / total RAM",
                            fraction: win.memory ? win.memory.used / win.memory.total : -1},
                        {name: "Root filesystem", reading: win.usageText(win.storage), detail: "Used / capacity · snapshot",
                            fraction: win.storage ? win.storage.used / win.storage.total : -1}
                    ]
                    delegate: Rectangle {
                        id: resource
                        required property var modelData
                        Layout.fillWidth: true; implicitHeight: body.implicitHeight + 20
                        color: win.prefs.cardColor; border.color: win.prefs.outline; radius: 10
                        ColumnLayout {
                            id: body
                            anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top; anchors.margins: 10
                            RowLayout {
                                Text { Layout.fillWidth: true; text: resource.modelData.name; color: win.prefs.foreground; font.weight: Font.DemiBold }
                                Text { text: resource.modelData.reading; color: win.prefs.foreground }
                            }
                            Text { text: resource.modelData.detail; color: win.prefs.muted; font.pixelSize: 12 }
                            Rectangle {
                                visible: resource.modelData.fraction >= 0
                                Layout.fillWidth: true; implicitHeight: 5; radius: 2; color: win.prefs.outline
                                Rectangle { width: parent.width * Math.max(0, Math.min(1, resource.modelData.fraction)); height: parent.height; radius: 2; color: win.prefs.accent }
                            }
                        }
                    }
                }
                SectionLabel { prefs: win.prefs; label: "GRAPHICS" }
                Text { visible: !win.gpus.length; text: "No DRM GPU telemetry available"; color: win.prefs.muted }
                Repeater {
                    model: win.gpus
                    delegate: Text {
                        required property var modelData
                        Layout.fillWidth: true; wrapMode: Text.WordWrap; textFormat: Text.PlainText; color: win.prefs.foreground
                        text: modelData.vendor + " · " + modelData.card + (modelData.pciDevice ? " · " + modelData.pciDevice : "")
                            + "\n" + (modelData.vram ? "VRAM " + win.usageText(modelData.vram) : "VRAM telemetry unavailable")
                    }
                }
            }
        }
        Text { Layout.fillWidth: true; text: win.message; color: win.prefs.muted; wrapMode: Text.WordWrap; font.pixelSize: 12 }
    }
}
