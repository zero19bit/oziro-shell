import QtQuick
import Quickshell
import Quickshell.Io

Scope {
    id: history
    property var entries: []
    readonly property bool collecting: listener.running
    property string message: ""
    property bool requested: false

    function start() {
        if (listener.running) return;
        requested = true;
        message = "";
        listener.running = true;
    }

    function stop() {
        requested = false;
        listener.running = false;
        message = "";
    }

    function insert(text) {
        if (!requested || typeof text !== "string" || text.length === 0 || text.length > 4096) return;
        const old = entries.find(entry => entry.text === text);
        const rest = entries.filter(entry => entry.text !== text);
        const next = [{text: text, pinned: !!(old && old.pinned)}].concat(rest);
        entries = next.filter(entry => entry.pinned).concat(next.filter(entry => !entry.pinned)).slice(0, 40);
    }

    function pin(text) {
        const match = entries.find(entry => entry.text === text);
        if (!match) return;
        if (!match.pinned && entries.filter(entry => entry.pinned).length >= 10) {
            message = qsTr("Unpin an entry before adding another");
            return;
        }
        const next = entries.map(entry => entry === match ? {text: text, pinned: !entry.pinned} : entry);
        entries = next.filter(entry => entry.pinned).concat(next.filter(entry => !entry.pinned));
        message = "";
    }

    function copy(text) {
        if (entries.some(entry => entry.text === text)) Quickshell.clipboardText = text;
    }

    Process {
        id: listener
        command: ["python3", "-I", Quickshell.shellPath("clipboard-ingress.py"), "watch"]
        stdout: SplitParser {
            onRead: line => {
                if (!history.requested || line.length > 24588) return;
                try { history.insert(JSON.parse(line).text); } catch (_) {}
            }
        }
        stderr: StdioCollector {}
        onExited: {
            if (history.requested) {
                history.requested = false;
                history.message = qsTr("Clipboard monitoring needs wl-clipboard 2.3+ and a supported Wayland compositor");
            }
        }
    }
}
