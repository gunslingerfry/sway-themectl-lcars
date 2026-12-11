pragma Singleton

import Quickshell
import Quickshell.Io
import QtQuick
import "Frame/Rows.js" as Rows

// Which modules each sidebar shows, in what order: the defaults below, overlaid per layout by the
// active theme's modules.json, ~/.config/themes/active/modules.json, and over that by yours: the
// active theme's modules.json in the sway-themectl overlay when there is one, else lcars/'s. Yours
// is read from the overlay itself, since a theme that ships its own file (hairline) hides lcars/'s
// from `active`. Each file is watched, so edits apply live, and read again when the theme changes.
// Entries are module names with a small notation (Frame/Rows.js): a leading "-" hides the module
// but keeps its place, a trailing "?" lets the height fit drop it, ":arg" passes a parameter
// (Cascade's mode, the metric of meters, or the name of a readout), and a list of names, or names
// joined by "+", is a row of blocks side by side. A missing or unreadable file changes nothing.
// A trailing "~" leaves a module out while it is quiet (Frame/SideStack.qml).
//
// toggle() and order() save to your file. When you have none they create one: lcars/'s, which every
// LCARS theme reads at once, or, under a theme that ships layouts of its own, that theme's, holding
// all its layouts as they stand, so the change stays with the theme.
//
// IPC target "slots": get(), toggle(layout, name), order(layout, "a,b+c"), fit(layout).
Singleton {
    id: root

    readonly property string path: Quickshell.env("HOME") + "/.config/themes/active/modules.json"
    readonly property string overlayDir: Quickshell.env("HOME") + "/.config/sway-themectl/lcars"
    readonly property string themeOverlayDir: Quickshell.env("HOME") + "/.config/sway-themectl/" + (Theme.tokens.name || "lcars")
    readonly property var layouts: ["left", "right", "away"]
    readonly property var defaults: ({
        "left": ["meters", "net", "weather", "todo", "cascade:procs"],
        "right": ["notify", "privacy", "tray", "actions", "disks", "audio", "spectrum?", "cascade:counters"],
        "away": ["battery", "notify", "privacy", "audio", "meters", "net", "tray?", "actions?", "weather?", "disks?", "todo?", "cascade:procs?"]
    })
    property var reports: ({})   // layout -> the last fit report from its SideStack
    property string lastWritten: ""

    // The active theme ships layouts of its own: its file shows through `active` and is not lcars/'s.
    readonly property bool shipsOwn: themeOwn.path !== lcarsOwn.path && themeFile.present
        && JSON.stringify(themeFile.lists) !== JSON.stringify(lcarsOwn.lists)

    // Your file: the active theme's own in the overlay when there is one, else lcars/'s.
    function own() {
        return (themeOwn.present || themeOwn.pending) && themeOwn.path !== lcarsOwn.path ? themeOwn : lcarsOwn;
    }

    // The file a change is saved to: yours, or the one to create when you have none.
    function target() {
        return own() === lcarsOwn && shipsOwn ? themeOwn : own();
    }

    // Items of a layout as its file holds them, strings and lists: yours, else the theme's, else
    // the default.
    function list(layout) {
        for (const lists of [own().lists, themeFile.lists]) {
            if (Array.isArray(lists[layout])) {
                return lists[layout];
            }
        }
        return defaults[layout] ?? [];
    }

    // Parsed entries of a layout: [{members: [{name, hidden, optional, hush, arg}]}].
    function entries(layout) {
        return Rows.entries(list(layout));
    }

    // JSON of every layout's effective list, a row written a+b.
    function snapshot() {
        const all = {};
        layouts.forEach(l => all[l] = entries(l).map(Rows.format));
        return JSON.stringify(all);
    }

    // Flips a module's hidden flag, a module in a row included. `name` may carry its argument, as
    // in "readout:load"; without one it names the first module of that name. Returns "" on success,
    // else the reason it was refused.
    function toggle(layout, name) {
        if (!layouts.includes(layout)) {
            return "unknown layout '" + layout + "'";
        }
        const result = Rows.toggle(list(layout), name);
        if (result.error === "missing") {
            return "no module '" + name + "' in " + layout;
        }
        if (result.error === "row") {
            return "'" + name + "' is a row: toggle one module of it";
        }
        commit(layout, result.list);
        return "";
    }

    // Replaces a layout's list from comma-separated entries, a row written a+b. Returns "" on
    // success, else the reason.
    function order(layout, text) {
        if (!layouts.includes(layout)) {
            return "unknown layout '" + layout + "'";
        }
        const result = Rows.order(text);
        if (result.error) {
            return result.error;
        }
        commit(layout, result.list);
        return "";
    }

    function commit(layout, items) {
        const file = target();
        const next = Object.assign({}, file.lists);
        if (file !== own()) {
            layouts.forEach(l => next[l] = list(l));    // a new file for this theme starts as what the theme shows now
        }
        next[layout] = items;
        file.lists = next;
        lastWritten = JSON.stringify(next, null, 2) + "\n";
        if (file.present) {
            file.setText(lastWritten);
            return;
        }
        file.pending = true;
        Quickshell.execDetached(["sh", "-c", 'mkdir -p "$1" && printf "%s" "$2" > "$1/modules.json.new" && mv -f "$1/modules.json.new" "$1/modules.json"',
            "sh", file === themeOwn ? themeOverlayDir : overlayDir, lastWritten]);
    }

    function report(layout, data) {
        const next = Object.assign({}, reports);
        next[layout] = data;
        reports = next;
    }

    // One modules.json, parsed. `pending` while a list saved to it by the shell has not been read back.
    component Layouts: FileView {
        property var lists: ({})
        property bool present: false
        property bool pending: false

        atomicWrites: true
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoadFailed: {
            present = false;
            if (!pending) {
                lists = ({});
            }
        }
        onLoaded: {
            present = true;
            pending = false;
            if (text() === root.lastWritten) {
                return;
            }
            try {
                const parsed = JSON.parse(text());
                lists = parsed && typeof parsed === "object" ? parsed : {};
            } catch (e) {
                console.warn("Slots: invalid " + path + ": " + e);
                lists = {};
            }
        }
    }

    Layouts {
        id: themeFile

        path: root.path
    }

    Layouts {
        id: lcarsOwn

        path: root.overlayDir + "/modules.json"
    }

    Layouts {
        id: themeOwn

        path: root.themeOverlayDir + "/modules.json"
    }

    // A theme switch retargets `active`, which the file watch does not see.
    Connections {
        target: Theme

        function onRevisionChanged() {
            themeFile.reload();
            lcarsOwn.reload();
            themeOwn.reload();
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
