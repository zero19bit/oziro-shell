import QtQuick
import Quickshell
import Quickshell.Io
import "WindowModel.js" as WindowModel

Scope {
    id: backend
    readonly property string socketPath: Quickshell.env("NIRI_SOCKET") || ""
    readonly property bool enabled: socketPath.length > 0
    property bool ready: false
    property var workspaces: []
    property var windows: []
    function publishWindows(next) {
        if (next !== windows) windows = next;
    }
    property string lastError: ""
    property var pendingAction: null
    readonly property bool actionPending: pendingAction !== null

    function consume(line) {
        try {
            const event = JSON.parse(line);
            if (event.WindowsChanged && Array.isArray(event.WindowsChanged.windows)) {
                publishWindows(WindowModel.snapshot(windows, event.WindowsChanged.windows));
            } else if (event.WindowOpenedOrChanged && event.WindowOpenedOrChanged.window) {
                publishWindows(WindowModel.update(windows, event.WindowOpenedOrChanged.window));
            } else if (event.WindowClosed) {
                publishWindows(WindowModel.remove(windows, event.WindowClosed.id));
            } else if (event.WindowFocusChanged) {
                publishWindows(WindowModel.focus(windows, event.WindowFocusChanged.id));
            } else if (event.WorkspacesChanged && Array.isArray(event.WorkspacesChanged.workspaces)) {
                workspaces = event.WorkspacesChanged.workspaces;
                ready = true;
            } else if (event.WorkspaceActivated && ready) {
                const activation = event.WorkspaceActivated;
                const target = workspaces.find(w => w.id === activation.id);
                if (!target) return;
                workspaces = workspaces.map(w => Object.assign({}, w, {
                    is_active: w.output === target.output ? w.id === target.id : w.is_active,
                    is_focused: activation.focused ? w.id === target.id : w.is_focused
                }));
            }
        } catch (e) { console.warn("Oziro Niri event parse:", e); }
    }

    function activate(id) {
        if (!ready || actionPending || !Number.isSafeInteger(id) ||
                !workspaces.some(w => w.id === id)) return;
        sendAction({FocusWorkspace: {reference: {Id: id}}});
    }

    function focusWindow(id) {
        if (!ready || actionPending || !Number.isSafeInteger(id) || !windows.some(w => w.id === id)) return;
        sendAction({FocusWindow: {id: id}});
    }

    function renameWorkspace(id, input) {
        const name = WindowModel.workspaceName(input);
        if (!workspaceExists(id) || name === null) return false;
        if (name && workspaces.some(w => w.id !== id && w.name && w.name.toLowerCase() === name.toLowerCase())) {
            lastError = qsTr("A workspace already has that name.");
            return false;
        }
        return name ? sendAction({SetWorkspaceName: {name: name, workspace: {Id: id}}})
            : sendAction({UnsetWorkspaceName: {reference: {Id: id}}});
    }

    function workspaceExists(id) {
        return Number.isSafeInteger(id) && workspaces.some(w => w.id === id);
    }

    function windowExists(id) {
        return Number.isSafeInteger(id) && windows.some(w => w.id === id);
    }

    function moveWindow(id, workspace) {
        if (!windowExists(id) || !workspaceExists(workspace)) return false;
        return sendAction({MoveWindowToWorkspace: {window_id: id, reference: {Id: workspace}, focus: false}});
    }

    function arrangeWindow(id, action) {
        if (!windowExists(id)) return false;
        if (action === "float") return sendAction({ToggleWindowFloating: {id: id}});
        if (action === "center") return sendAction({CenterWindow: {id: id}});
        return false;
    }

    function screenshotArea() {
        if (!ready || actionPending) return;
        sendAction({Screenshot: {show_pointer: true, path: null}});
    }

    function sendAction(action) {
        if (!ready || actionPending) return false;
        pendingAction = action;
        lastError = "";
        actionTimeout.restart();
        actionSocket.connected = true;
        return true;
    }

    function finishAction(error) {
        if (!actionPending) return;
        actionTimeout.stop();
        if (error) { lastError = error; console.warn("Oziro Niri action:", error); }
        pendingAction = null;
        actionSocket.connected = false;
    }

    Socket {
        id: events
        path: backend.socketPath
        onConnectedChanged: {
            if (connected) {
                retry.stop();
                write(JSON.stringify("EventStream") + "\n");
                flush();
            } else {
                backend.ready = false;
                backend.workspaces = [];
                backend.windows = [];
                if (backend.enabled) retry.restart();
            }
        }
        onError: {
            backend.ready = false;
            backend.workspaces = [];
            backend.windows = [];
            connected = false;
            if (backend.enabled) retry.restart();
        }
        parser: SplitParser { onRead: data => backend.consume(data) }
    }
    Timer {
        id: retry
        interval: 3000
        repeat: false
        onTriggered: { if (backend.enabled && !events.connected) events.connected = true; }
    }
    Component.onCompleted: { if (enabled) events.connected = true; }

    Socket {
        id: actionSocket
        path: backend.socketPath
        onConnectedChanged: {
            if (connected && backend.actionPending) {
                write(JSON.stringify({Action: backend.pendingAction}) + "\n");
                flush();
            }
        }
        onError: backend.finishAction("IPC connection failed")
        parser: SplitParser {
            onRead: data => {
                try {
                    const response = JSON.parse(data);
                    backend.finishAction(response && Object.prototype.hasOwnProperty.call(response,"Ok") ? "" : response && response.Err ? String(response.Err) : "Unexpected IPC reply");
                } catch (e) { backend.finishAction("Invalid reply"); }
            }
        }
    }
    Timer {
        id: actionTimeout
        interval: 3000
        onTriggered: backend.finishAction("IPC timeout")
    }
}
