import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Notifications

// Owns every tracked notification and the do-not-disturb flag.
// Publishes {"count": <unread>, "dnd": <bool>, "critical": <epoch ms of the last critical notification>}
// to statePath on every change.
// When another daemon holds org.freedesktop.Notifications this server stays passive
// and takes the name over when it is released; injected notifications still work.
Scope {
    id: root

    readonly property string stateDir: Quickshell.env("HOME") + "/.local/state/lcars"
    readonly property string statePath: stateDir + "/notify.json"
    readonly property int maxPopups: 5

    property bool dnd: false
    property var entries: []      // newest first
    property var popups: []       // entries currently shown as popups, newest first, capped at maxPopups
    property int unread: 0
    property real criticalAt: 0

    property bool stateRestored: false
    property bool stateDirReady: false
    property string lastWritten: ""

    function toggleDnd() {
        dnd = !dnd;
    }

    function markAllRead() {
        entries.forEach(e => e.read = true);
        recount();
    }

    function dismissAll() {
        entries.slice().forEach(e => e.dismiss());
    }

    function dismissApp(appName) {
        entries.filter(e => e.appName === appName).forEach(e => e.dismiss());
    }

    function inject(fields) {
        add(entryComponent.createObject(root, {
            "fake": fields
        }), false);
    }

    function add(entry, restored) {
        entry.closeRequested.connect(() => root.remove(entry));
        entry.popupChanged.connect(root.refreshPopups);
        entry.readChanged.connect(root.recount);
        entry.read = restored || entry.ephemeral;
        entries = [entry, ...entries];
        if (!restored && (!dnd || entry.critical)) {
            entry.showPopup();
        }
        if (!restored && entry.critical) {
            criticalAt = Date.now();
        }
        recount();
    }

    function remove(entry) {
        if (!entries.includes(entry)) {
            return;
        }
        entries = entries.filter(e => e !== entry);
        entry.destroy();
        refreshPopups();
        recount();
    }

    function refreshPopups() {
        popups = entries.filter(e => e.popup).slice(0, maxPopups);
    }

    function recount() {
        unread = entries.filter(e => !e.read).length;
    }

    function receive(n) {
        n.tracked = true;
        const existing = entries.find(e => e.source === n);
        if (existing) {
            existing.read = false;
            if (!dnd || existing.critical) {
                existing.showPopup();
            }
            if (existing.critical) {
                criticalAt = Date.now();
            }
            recount();
            return;
        }
        const entry = entryComponent.createObject(root, {
            "source": n
        });
        n.closed.connect(() => root.remove(entry));
        add(entry, n.lastGeneration);
    }

    function writeState() {
        if (!stateRestored || !stateDirReady) {
            return;
        }
        const text = JSON.stringify({
            "count": unread,
            "dnd": dnd,
            "critical": criticalAt
        });
        if (text === lastWritten) {
            return;
        }
        lastWritten = text;
        stateFile.setText(text + "\n");
    }

    onUnreadChanged: writeState()
    onDndChanged: writeState()
    onCriticalAtChanged: writeState()
    onStateRestoredChanged: writeState()
    onStateDirReadyChanged: writeState()

    Component {
        id: entryComponent

        Entry {}
    }

    NotificationServer {
        keepOnReload: true
        persistenceSupported: true
        bodySupported: true
        bodyMarkupSupported: true
        bodyHyperlinksSupported: true
        bodyImagesSupported: false      // a body's img tags are dropped (Entry.qml), and all else a sender writes is plain text
        actionsSupported: true
        actionIconsSupported: true
        imageSupported: true
        inlineReplySupported: true
        onNotification: n => root.receive(n)
    }

    Process {
        command: ["mkdir", "-p", root.stateDir]
        running: true
        onExited: root.stateDirReady = true
    }

    FileView {
        id: stateFile

        path: root.statePath
        atomicWrites: true
        onLoaded: {
            try {
                const state = JSON.parse(text());
                root.dnd = state.dnd === true;
                root.criticalAt = state.critical ?? 0;
            } catch (e) {
                console.warn("lcars-notify: ignoring unreadable " + root.statePath + ": " + e);
            }
            root.stateRestored = true;
        }
        onLoadFailed: root.stateRestored = true
    }

    // Quickshell registers the name without the replace flag, so a running daemon keeps it.
    Timer {
        interval: 1500
        running: true
        onTriggered: busOwner.running = true
    }

    Process {
        id: busOwner

        command: ["sh", "-c", "command -v busctl > /dev/null || { echo unknown; exit 0; }; busctl --user status org.freedesktop.Notifications 2>&1 | grep -E '^(PID|Comm)='"]
        stdout: StdioCollector {
            onStreamFinished: {
                const pid = (text.match(/^PID=(\d+)/m) ?? [])[1];
                const comm = (text.match(/^Comm=(.*)$/m) ?? [])[1];
                if (text.trim() === "unknown") {
                    return;     // no busctl here to ask who holds the name
                }
                if (!pid) {
                    console.warn("lcars-notify: org.freedesktop.Notifications has no owner; this server could not register it");
                } else if (Number(pid) === Quickshell.processId) {
                    console.log("lcars-notify: this server owns org.freedesktop.Notifications");
                } else {
                    console.warn("lcars-notify: org.freedesktop.Notifications is held by '" + comm + "' (pid " + pid + "); this server is passive until the name is released");
                }
            }
        }
    }
}
