import QtQuick
import Quickshell
import Quickshell.Services.Notifications

Scope {
    id: backend
    required property bool quiet
    readonly property var entries: server.trackedNotifications.values
    readonly property int count: entries.filter(n => !n.transient).length
    property int latestId: -1
    readonly property var latest: entries.find(n => n.id === latestId) || null
    onQuietChanged: { if (quiet) hideToast(); }
    function hideToast() {
        const old = latest;
        latestId = -1;
        if (old && old.transient) old.expire();
    }
    function clear() {
        const copy = entries.slice();
        latestId = -1;
        for (const n of copy) n.dismiss();
    }
    NotificationServer {
        id: server
        keepOnReload: true
        persistenceSupported: true
        bodySupported: true
        bodyMarkupSupported: false
        actionsSupported: false
        imageSupported: false
        onNotification: n => {
            if (n.lastGeneration) { if (!n.transient) n.tracked=true; return; }
            backend.hideToast();
            if (backend.quiet && n.transient) return;
            const old = backend.entries.filter(item => item.id !== n.id);
            while (old.length >= 40) old.shift().expire();
            n.tracked = true;
            if (backend.quiet) return;
            backend.latestId = n.id;
            toastTimeout.restart();
        }
    }
    Timer {
        id: toastTimeout
        interval: 5000
        repeat: false
        onTriggered: backend.hideToast()
    }
}
