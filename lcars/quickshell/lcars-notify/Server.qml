import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Notifications

// Owns every tracked notification and the do-not-disturb flag.
// Publishes {"count": <unread>, "dnd": <bool>, "critical": <epoch ms of the last critical notification>}
// to statePath on every change.
// The entries outlive the process: up to historySize of them are written to historyPath, text and
// all, in a file and a directory only their owner can read, and the next start brings them back,
// read or unread as they stood. What comes back has no actions, since those died with the
// sender's connection, and no more than the first 2000 characters of its body. A transient
// notification is never written, nor is one injected by hand (the `notifs test` commands).
// When another daemon holds org.freedesktop.Notifications this server stays passive
// and takes the name over when it is released; injected notifications still work.
Scope {
    id: root

    readonly property string stateDir: Quickshell.env("HOME") + "/.local/state/lcars"
    readonly property string statePath: stateDir + "/notify.json"
    readonly property string historyPath: stateDir + "/notify-history.json"
    // The `notifications.history` token: how many entries the file keeps. 0 keeps none.
    readonly property int historySize: Math.max(0, Math.floor(Number(Theme.lookup("notifications", "history", 100)) || 0))
    readonly property int maxPopups: 5

    property bool dnd: false
    property var entries: []      // newest first
    property var popups: []       // entries currently shown as popups, newest first, capped at maxPopups
    property int unread: 0
    property real criticalAt: 0

    property bool stateRestored: false
    property bool stateDirReady: false
    property string lastWritten: ""
    property bool historyRestored: false
    property string lastHistory: ""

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

    function wire(entry) {
        entry.closeRequested.connect(() => root.remove(entry));
        entry.popupChanged.connect(root.refreshPopups);
        entry.readChanged.connect(root.recount);
    }

    function add(entry, restored) {
        wire(entry);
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
        historyTimer.restart();
    }

    // What the file holds of one entry. A picture the sender passed as data lives only in this
    // process, so only a file or an icon name is kept. `live` marks an entry the sender still
    // owns, which Quickshell itself hands back after a reload of this configuration.
    function kept(entry) {
        const image = entry.image;
        return {
            "appName": entry.appName,
            "appIcon": entry.appIcon,
            "image": image.startsWith("/") || image.startsWith("file://") || image.startsWith("image://icon/") ? image : "",
            "summary": entry.summary,
            "body": entry.body.slice(0, 2000),
            "urgency": entry.urgency,
            "read": entry.read,
            "live": entry.source !== null
        };
    }

    // Names this run of the server: the machine's boot and the process. A reload keeps it; a new
    // process has another, even one that was given the same process id after a reboot. "" when
    // the boot cannot be read, which no saved name matches.
    function instance() {
        const boot = bootFile.text().trim();
        return boot === "" ? "" : boot + ":" + Quickshell.processId;
    }

    function saveHistory() {
        if (!historyRestored || !stateDirReady) {
            return;
        }
        const keep = entries.filter(e => (e.source !== null || e.fake.kept === true) && !e.ephemeral);
        const text = JSON.stringify({
            "instance": instance(),
            "entries": keep.slice(0, historySize).map(kept)
        });
        if (text === lastHistory) {
            return;
        }
        lastHistory = text;
        historyFile.setText(text + "\n");
    }

    // Brings back the entries `text` holds, behind whatever has arrived since the start. After a
    // reload in the same run of the server only the entries no sender owns come from the file:
    // Quickshell gives the others back itself.
    function restoreHistory(text) {
        if (historyRestored) {
            return;
        }
        let saved = {};
        try {
            saved = text.trim() === "" ? {} : JSON.parse(text);
        } catch (e) {
            console.warn("lcars-notify: ignoring unreadable " + historyPath + ": " + e);
        }
        if (saved === null || typeof saved !== "object") {
            saved = {};
        }
        const sameProcess = typeof saved.instance === "string" && saved.instance !== "" && saved.instance === instance();
        const list = (Array.isArray(saved.entries) ? saved.entries : []).filter(f => f !== null && typeof f === "object" && !(sameProcess && f.live === true));
        const old = list.slice(0, historySize).map(f => {
            const entry = entryComponent.createObject(root, {
                "fake": {
                    "appName": String(f.appName ?? ""),
                    "appIcon": String(f.appIcon ?? ""),
                    "image": String(f.image ?? ""),
                    "summary": String(f.summary ?? ""),
                    "body": String(f.body ?? ""),
                    "urgency": [NotificationUrgency.Low, NotificationUrgency.Normal, NotificationUrgency.Critical].includes(f.urgency) ? f.urgency : NotificationUrgency.Normal,
                    "kept": true
                }
            });
            wire(entry);
            entry.read = f.read !== false;
            return entry;
        });
        entries = [...entries, ...old];
        historyRestored = true;
        recount();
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
    onStateDirReadyChanged: {
        writeState();
        historyTimer.restart();
    }
    onHistorySizeChanged: historyTimer.restart()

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

    // The directory and the history's file, both for their owner alone before any text goes in,
    // whoever made them and with whatever mode.
    Process {
        command: ["sh", "-c", 'umask 077; mkdir -p "$1" && chmod 700 "$1" && { [ -e "$2" ] || : > "$2"; } && chmod 600 "$2"', "sh", root.stateDir, root.historyPath]
        running: true
        onExited: root.stateDirReady = true
    }

    FileView {
        id: bootFile

        path: "/proc/sys/kernel/random/boot_id"
        blockLoading: true
        printErrors: false
    }

    Timer {
        id: historyTimer

        interval: 250
        onTriggered: root.saveHistory()
    }

    FileView {
        id: historyFile

        path: root.historyPath
        atomicWrites: true
        printErrors: false
        onLoaded: root.restoreHistory(text())
        // No file means nothing was saved yet. A file that is there and cannot be read is left
        // as it is: nothing is saved over it for this run.
        onLoadFailed: error => {
            if (error === FileViewError.FileNotFound) {
                root.historyRestored = true;
                historyTimer.restart();
            } else {
                console.warn("lcars-notify: cannot read " + root.historyPath + "; the history is not saved until that is put right");
            }
        }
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
