pragma Singleton

import Quickshell
import Quickshell.Io
import QtQuick

// Launch history shared by every launcher: { id: { count, last } } in ~/.local/state/lcars/launcher.json.
// A missing or unreadable file means no history. Writes are atomic and keep only the most recent entries.
Singleton {
    id: root

    readonly property string stateDir: Quickshell.env("HOME") + "/.local/state/lcars"
    readonly property string path: stateDir + "/launcher.json"
    readonly property int maxRecords: 200

    property var records: ({})
    property bool dirReady: false
    property bool loadSettled: false
    property bool pending: false
    property var queued: []
    property string lastWritten: ""

    // Counts one launch of the desktop entry `id` now. Launches made before the history has loaded wait for it.
    function record(id) {
        queued = queued.concat([id]);
        settle();
    }

    // Applies the queued launches once the state directory exists and the file has been read or found missing.
    function settle() {
        if (!dirReady || !loadSettled) {
            return;
        }
        queued.forEach(count);
        queued = [];
        flush();
    }

    function count(id) {
        const previous = records[id] ?? {
            "count": 0
        };
        const next = Object.assign({}, records, {
            [id]: {
                "count": previous.count + 1,
                "last": Date.now()
            }
        });
        records = prune(next);
        pending = true;
    }

    function prune(all) {
        const keep = Object.keys(all).sort((a, b) => all[b].last - all[a].last).slice(0, maxRecords);
        const kept = {};
        keep.forEach(id => kept[id] = all[id]);
        return kept;
    }

    function flush() {
        if (!dirReady || !pending) {
            return;
        }
        pending = false;
        lastWritten = JSON.stringify({
            "version": 1,
            "apps": records
        }, null, 2) + "\n";
        file.setText(lastWritten);
    }

    function accept(text) {
        try {
            const apps = JSON.parse(text).apps ?? {};
            const valid = {};
            Object.keys(apps).filter(id => Number.isFinite(apps[id]?.count) && Number.isFinite(apps[id]?.last)).forEach(id => valid[id] = apps[id]);
            records = valid;
        } catch (e) {
            console.warn("Frecency: invalid " + path + ": " + e);
            records = {};
        }
    }

    Process {
        command: ["mkdir", "-p", root.stateDir]
        running: true
        onExited: {
            root.dirReady = true;
            root.settle();
        }
    }

    FileView {
        id: file

        path: root.path
        atomicWrites: true
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoadFailed: {
            root.records = ({});
            root.loadSettled = true;
            root.settle();
        }
        onLoaded: {
            if (text() !== root.lastWritten) {
                root.accept(text());
            }
            root.loadSettled = true;
            root.settle();
        }
    }
}
