import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import "MonitorModel.js" as Metrics

FloatingWindow {
    id: win
    required property var prefs
    signal dismiss()
    title: "System Monitor"
    implicitWidth: 650
    implicitHeight: 520
    minimumSize: Qt.size(420, 330)
    color: prefs.popupColor
    onClosed: dismiss()

    property var cpu: null
    property real cpuPercent: -1
    property var memory: null
    property var storage: null
    property var gpus: []
    property var activity: null
    property var networkRate: null
    property var diskRate: null
    property var cpuHistory: []
    property var memoryHistory: []
    property var processRows: []
    property real processTime: 0
    property bool showProcesses: false
    readonly property var matchingProcesses: {
        const query = filter.text.trim().toLowerCase();
        return processRows.filter(row => !query || row.name.toLowerCase().includes(query) || String(row.pid).includes(query));
    }
    property bool receivedSample: false
    property string message: "Reading system metrics…"

    function read(inventory) {
        if (worker.running) return;
        receivedSample = false;
        const command = ["timeout", "2s", "python3", "-I", Quickshell.shellPath("system-monitor.py"), "--activity"];
        if (inventory) command.push("--inventory");
        if (showProcesses) command.push("--processes");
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
            if (cpuPercent >= 0) cpuHistory = cpuHistory.concat([cpuPercent / 100]).slice(-60);
            if (memory) memoryHistory = memoryHistory.concat([memory.used / memory.total]).slice(-60);
            const nextActivity = next.activity;
            networkRate = Metrics.rates(activity, nextActivity, "network");
            diskRate = Metrics.rates(activity, nextActivity, "disk");
            activity = nextActivity || null;
            if (showProcesses && Array.isArray(next.processes) && activity) {
                processRows = Metrics.processes(next.processes, processRows, activity.time - processTime, next.ticksPerSecond);
                processTime = activity.time;
            }
            if (next.gpus !== undefined) {
                storage = next.storage;
                gpus = next.gpus;
            }
            receivedSample = true;
            message = showProcesses ? qsTr("Up to 200 processes by resident memory. CPU is percentage of one core.")
                : qsTr("Activity samples every 3 seconds while the window is open");
        } catch (error) {
            console.warn("Oziro System Monitor: unreadable sample");
        }
    }

    function sizeText(bytes) { return (bytes / (1024 * 1024 * 1024)).toFixed(1) + " GiB"; }
    function usageText(value) { return value ? sizeText(value.used) + " / " + sizeText(value.total) : "Unavailable"; }
    function throughput(rate) {
        if (rate >= 1048576) return (rate / 1048576).toFixed(1) + " MiB/s";
        if (rate >= 1024) return (rate / 1024).toFixed(1) + " KiB/s";
        return Math.round(rate) + " B/s";
    }
    function ratesText(values) { return values ? throughput(values[0]) + " / " + throughput(values[1]) : qsTr("Unavailable or sampling"); }
    function uptimeText(seconds) {
        if (!Number.isFinite(seconds)) return qsTr("Unavailable");
        const minutes = Math.floor(seconds / 60);
        const hours = Math.floor(minutes / 60);
        return qsTr("%1 days, %2 h, %3 min").arg(Math.floor(hours / 24)).arg(hours % 24).arg(minutes % 60);
    }

    Process {
        id: worker
        stdout: SplitParser { onRead: data => win.consume(data) }
        stderr: StdioCollector {}
        onExited: code => {
            if (code === 0 && win.receivedSample) return;
            win.cpu = null;
            win.cpuPercent = -1;
            win.memory = null;
            win.activity = null;
            win.networkRate = null;
            win.diskRate = null;
            win.processRows = [];
            win.processTime = 0;
            win.message = "System sample unavailable";
        }
    }
    Timer { interval: 3000; repeat: true; running: win.visible; onTriggered: win.read(false) }
    Component.onCompleted: read(true)

    ColumnLayout {
        palette: OziroPalette { prefs: win.prefs }
        anchors.fill: parent; anchors.margins: 18; spacing: 12
        RowLayout {
            Text { Layout.fillWidth: true; text: win.title; color: win.prefs.foreground; font.pixelSize: 23; font.weight: Font.DemiBold }
            Chip { prefs: win.prefs; label: "Refresh"; enabled: !worker.running; onActivated: win.read(true) }
            Chip { prefs: win.prefs; label: "Close"; onActivated: win.dismiss() }
        }
        RowLayout {
            Chip { prefs: win.prefs; label: qsTr("Overview"); selected: !win.showProcesses; onActivated: { win.showProcesses = false; win.processRows = []; win.processTime = 0; } }
            Chip { prefs: win.prefs; label: qsTr("Processes"); selected: win.showProcesses; onActivated: { win.showProcesses = true; win.read(false); } }
            Item { Layout.fillWidth: true }
        }
        ScrollView {
            id: scroll
            visible: !win.showProcesses
            Layout.fillWidth: true; Layout.fillHeight: true; contentWidth: availableWidth; clip: true
            ScrollBar.horizontal.policy: ScrollBar.AlwaysOff
            ColumnLayout {
                width: scroll.availableWidth; spacing: 8
                Repeater {
                    model: [
                        {name: "CPU", reading: win.cpuPercent >= 0 ? win.cpuPercent.toFixed(1) + "%" : win.cpu ? "Sampling…" : "Unavailable",
                            detail: win.cpu && win.cpu.cores > 0 ? win.cpu.cores + " logical processors" : "Aggregate processor usage",
                            fraction: win.cpuPercent / 100, samples: win.cpuHistory},
                        {name: "Memory", reading: win.usageText(win.memory), detail: "Used / total RAM",
                            fraction: win.memory ? win.memory.used / win.memory.total : -1, samples: win.memoryHistory},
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
                            ActivityGraph {
                                visible: samples.length > 1
                                Layout.fillWidth: true
                                samples: resource.modelData.samples || []
                                ink: win.prefs.accent
                                grid: win.prefs.outline
                            }
                        }
                    }
                }
                SectionLabel { prefs: win.prefs; label: qsTr("ACTIVITY") }
                Repeater {
                    model: [
                        [qsTr("Network receive / send"), win.ratesText(win.networkRate)],
                        [qsTr("Disk read / write"), win.ratesText(win.diskRate)],
                        [qsTr("Uptime"), win.uptimeText(win.activity ? win.activity.uptime : null)]
                    ]
                    RowLayout {
                        required property var modelData
                        Layout.fillWidth: true
                        Text { Layout.fillWidth: true; text: modelData[0]; color: win.prefs.muted }
                        Text { text: modelData[1]; color: win.prefs.foreground }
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
                            + (win.activity && Object.prototype.hasOwnProperty.call(win.activity.gpu, modelData.card)
                               ? "\n" + qsTr("GPU utilization · %1%").arg(win.activity.gpu[modelData.card]) : "")
                    }
                }
            }
        }
        TextField {
            id: filter
            visible: win.showProcesses
            Layout.fillWidth: true
            placeholderText: qsTr("Search sampled processes by name or PID")
            Accessible.name: placeholderText
            maximumLength: 64
        }
        ListView {
            visible: win.showProcesses
            Layout.fillWidth: true; Layout.fillHeight: true
            clip: true
            model: win.matchingProcesses
            ScrollBar.vertical: ScrollBar {}
            delegate: RowLayout {
                required property var modelData
                width: ListView.view.width - 12
                height: 30
                Text { text: modelData.pid; color: win.prefs.muted; Layout.preferredWidth: 55 }
                Text { text: modelData.name; textFormat: Text.PlainText; color: win.prefs.foreground; Layout.fillWidth: true; elide: Text.ElideRight }
                Text { text: modelData.cpu >= 0 ? modelData.cpu.toFixed(1) + "%" : "—"; color: win.prefs.foreground; Layout.preferredWidth: 65 }
                Text { text: (modelData.rss / 1048576).toFixed(1) + " MiB"; color: win.prefs.muted; Layout.preferredWidth: 90 }
            }
        }
        Text {
            visible: win.showProcesses && win.matchingProcesses.length === 0
            text: filter.text ? qsTr("No matching processes") : qsTr("Waiting for a process sample")
            color: win.prefs.muted
        }
        Text { Layout.fillWidth: true; text: win.message; color: win.prefs.muted; wrapMode: Text.WordWrap; font.pixelSize: 12 }
    }
}
