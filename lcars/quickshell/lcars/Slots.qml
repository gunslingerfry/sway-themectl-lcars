pragma Singleton

import Quickshell
import Quickshell.Io
import QtQuick

// Which modules each sidebar shows, in what order: the defaults below, overlaid per layout by the
// active theme's modules.json, ~/.config/themes/active/modules.json, which a sway-themectl overlay
// provides. It is watched, so edits apply live, and read again when the theme changes. Entries are
// module names with a small notation: a leading "-" hides the module but keeps its place, a
// trailing "?" lets the height fit drop it, and ":arg" passes a parameter (Cascade's mode, or the
// name of a readout). A missing or unreadable file changes nothing.
//
// toggle() and order() save to that file, through its link into the overlay. When the active theme
// has none, they save to ~/.config/sway-themectl/lcars/modules.json, the overlay of the lcars theme,
// which every LCARS theme reads after the next sway-themectl apply.
//
// IPC target "slots": get(), toggle(layout, name), order(layout, "a,b,c"), fit(layout).
Singleton {
    id: root

    readonly property string path: Quickshell.env("HOME") + "/.config/themes/active/modules.json"
    readonly property string overlayDir: Quickshell.env("HOME") + "/.config/sway-themectl/lcars"
    readonly property var layouts: ["left", "right", "away"]
    readonly property var defaults: ({
        "left": ["meters", "net", "weather", "todo", "cascade:procs"],
        "right": ["notify", "tray", "actions", "disks", "audio", "spectrum?", "cascade:counters"],
        "away": ["battery", "notify", "audio", "meters", "net", "tray?", "actions?", "weather?", "disks?", "todo?", "cascade:procs?"]
    })
    property var overrides: ({})
    property var reports: ({})   // layout -> the last fit report from its SideStack
    property string lastWritten: ""
    property bool present: false    // the active theme has a modules.json
    property bool unseen: false     // a change was saved to the overlay that the active theme does not show yet

    // Entry strings of a layout, the file's list when it has one.
    function list(layout) {
        const custom = overrides[layout];
        return Array.isArray(custom) ? custom : (defaults[layout] ?? []);
    }

    // Parsed entries of a layout: [{name, hidden, optional, arg}].
    function entries(layout) {
        return list(layout).map(parse);
    }

    function parse(text) {
        let s = String(text).trim();
        const hidden = s.startsWith("-");
        if (hidden) {
            s = s.slice(1);
        }
        const optional = s.endsWith("?");
        if (optional) {
            s = s.slice(0, -1);
        }
        const colon = s.indexOf(":");
        return {
            "name": colon < 0 ? s : s.slice(0, colon),
            "hidden": hidden,
            "optional": optional,
            "arg": colon < 0 ? "" : s.slice(colon + 1)
        };
    }

    function format(entry) {
        return (entry.hidden ? "-" : "") + entry.name + (entry.arg ? ":" + entry.arg : "") + (entry.optional ? "?" : "");
    }

    // JSON of every layout's effective list.
    function snapshot() {
        const all = {};
        layouts.forEach(l => all[l] = list(l));
        return JSON.stringify(all);
    }

    // Flips a module's hidden flag. `name` may carry its argument, as in "readout:load"; without
    // one it names the first module of that name. Returns "" on success, else the reason it was
    // refused.
    function toggle(layout, name) {
        if (!layouts.includes(layout)) {
            return "unknown layout '" + layout + "'";
        }
        const parsed = entries(layout);
        const wanted = parse(name);
        const hit = parsed.find(e => e.name === wanted.name && (wanted.arg === "" || e.arg === wanted.arg));
        if (!hit) {
            return "no module '" + name + "' in " + layout;
        }
        hit.hidden = !hit.hidden;
        commit(layout, parsed.map(format));
        return "";
    }

    // Replaces a layout's list from comma-separated entries. Returns "" on success, else the reason.
    function order(layout, text) {
        if (!layouts.includes(layout)) {
            return "unknown layout '" + layout + "'";
        }
        const items = String(text).split(",").map(s => s.trim()).filter(s => s !== "");
        if (items.length === 0) {
            return "empty list";
        }
        commit(layout, items);
        return "";
    }

    function commit(layout, items) {
        const next = Object.assign({}, overrides);
        next[layout] = items;
        overrides = next;
        lastWritten = JSON.stringify(overrides, null, 2) + "\n";
        if (present) {
            file.setText(lastWritten);
            return;
        }
        unseen = true;
        Quickshell.execDetached(["sh", "-c", 'mkdir -p "$1" && printf "%s" "$2" > "$1/modules.json.new" && mv -f "$1/modules.json.new" "$1/modules.json"',
            "sh", overlayDir, lastWritten]);
    }

    function report(layout, data) {
        const next = Object.assign({}, reports);
        next[layout] = data;
        reports = next;
    }

    FileView {
        id: file

        path: root.path
        atomicWrites: true
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoadFailed: {
            root.present = false;
            if (!root.unseen) {
                root.overrides = ({});
            }
        }
        onLoaded: {
            root.present = true;
            root.unseen = false;
            if (text() === root.lastWritten) {
                return;
            }
            try {
                const parsed = JSON.parse(text());
                root.overrides = parsed && typeof parsed === "object" ? parsed : {};
            } catch (e) {
                console.warn("Slots: invalid " + root.path + ": " + e);
                root.overrides = {};
            }
        }
    }

    // A theme switch retargets `active`, which the file watch does not see.
    Connections {
        target: Theme

        function onRevisionChanged() {
            file.reload();
        }
    }

    IpcHandler {
        target: "slots"

        function get(): string {
            return root.snapshot();
        }

        function toggle(layout: string, name: string): string {
            return root.toggle(layout, name);
        }

        function order(layout: string, list: string): string {
            return root.order(layout, list);
        }

        function fit(layout: string): string {
            return JSON.stringify(root.reports[layout] ?? null);
        }
    }
}
