pragma Singleton

import Quickshell
import Quickshell.Io
import QtQuick
import "Frame/Rows.js" as Rows
import "Frame/Blocks.js" as Blocks

// Which modules each sidebar and each strip shows, in what order: the defaults below, overlaid per
// layout by the active theme's modules.json, ~/.config/themes/active/modules.json, and over that by
// yours: the active theme's modules.json in the sway-themectl overlay when there is one, else lcars/'s. Yours
// is read from the overlay itself, since a theme that ships its own file (hairline) hides lcars/'s
// from `active`. Each file is watched, so edits apply live, and read again when the theme changes.
// Entries are module names with a small notation (Frame/Rows.js): a leading "-" hides the module
// but keeps its place, a trailing "?" lets the height fit drop it, ":arg" passes a parameter
// (Cascade's mode, the metric of meters, or the name of a readout), and a list of names, or names
// joined by "+", is a row of blocks side by side. A missing or unreadable file changes nothing.
// A trailing "~" leaves a module out while it is quiet (Frame/BlockLoader.qml).
// Each screen has two strip layouts besides its sidebar, named for the screen and the edge, as
// "left-top" and "left-bottom": left, right, and away as for the sidebars, middle for a screen
// between the leftmost and the rightmost. Every strip layout is empty unless a file lists it.
//
// toggle(), order(), and move() save to your file. When you have none they create one: lcars/'s,
// which every LCARS theme reads at once, or, under a theme that ships layouts of its own, that
// theme's, holding all its layouts as they stand, so the change stays with the theme. A saved file
// holds a strip layout only while it lists something, and order() and move() may empty one, so a
// strip layout that your file lacks is empty. A move changes its layouts in one write, and every
// other key of the file is kept.
//
// IPC target "slots": get(), toggle(layout, name), order(layout, "a,b+c"), fit(layout), and
// move(name, from, to, place), with `place` an entry's index or "" for the end. get() leaves out
// the strip layouts that are empty.
Singleton {
    id: root

    readonly property string path: Quickshell.env("HOME") + "/.config/themes/active/modules.json"
    readonly property string overlayDir: Quickshell.env("HOME") + "/.config/sway-themectl/lcars"
    readonly property string themeOverlayDir: Quickshell.env("HOME") + "/.config/sway-themectl/" + (Theme.tokens.name || "lcars")
    readonly property var sides: ["left", "right", "away"]
    readonly property var strips: ["left-top", "left-bottom", "right-top", "right-bottom", "middle-top", "middle-bottom", "away-top", "away-bottom"]
    readonly property var layouts: sides.concat(strips)
    readonly property var defaults: ({
        "left": ["meters", "net", "weather", "todo", "cascade:procs"],
        "right": ["notify", "privacy", "tray", "actions", "disks", "audio", "spectrum?", "cascade:counters"],
        "away": ["battery", "notify", "privacy", "audio", "meters", "net", "tray?", "actions?", "weather?", "disks?", "todo?", "cascade:procs?"]
    })
    property var reports: ({})   // layout -> the last fit report from its SideStack or StripStack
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
    // the default. A strip's that your file lacks is empty, as a saved file leaves out a strip
    // emptied there.
    function list(layout) {
        const mine = own();
        if (Array.isArray(mine.lists[layout])) {
            return mine.lists[layout];
        }
        if (Array.isArray(themeFile.lists[layout]) && !(Rows.isStrip(layout) && (mine.present || mine.pending))) {
            return themeFile.lists[layout];
        }
        return defaults[layout] ?? [];
    }

    // Every layout's list, by name.
    function lists() {
        const all = {};
        layouts.forEach(l => all[l] = list(l));
        return all;
    }

    // Parsed entries of a layout: [{members: [{name, hidden, optional, hush, arg}]}].
    function entries(layout) {
        return Rows.entries(list(layout));
    }

    // JSON of every layout's effective list, a row written a+b, but for the strips that are empty.
    function snapshot() {
        return JSON.stringify(Rows.printed(lists()));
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

    // Replaces a layout's list from comma-separated entries, a row written a+b; a strip's may be
    // left empty. Returns "" on success, else the reason.
    function order(layout, text) {
        if (!layouts.includes(layout)) {
            return "unknown layout '" + layout + "'";
        }
        const result = Rows.order(text, layout);
        if (result.error) {
            return result.error;
        }
        commit(layout, result.list);
        return "";
    }

    // Moves the block `name` from layout `from` to layout `to`, before the entry at `place` there,
    // counted as `to` stands before the move, or to its end when `place` is not a number of 0 or
    // more (Rows.move()). `name` names a block as for toggle(). Returns "" on success, else the reason
    // it was refused.
    function move(name, from, to, place) {
        if (!layouts.includes(from)) {
            return "unknown layout '" + from + "'";
        }
        const at = Rows.locate(list(from), name);
        if (at === null) {
            return "no module '" + name + "' in " + from;
        }
        return moveAt(from, at, to, place);
    }

    // As move(), for the block at `at` ({ entry, member }, Rows.locate()) of `from`. A strip takes no
    // block not made for a strip, from elsewhere none while it is full (full()), and none that its
    // screen's sidebar would still list. The move takes the block's other entries off the strips
    // of the screens it leaves a sidebar of and goes to (Rows.move()).
    function moveAt(from, at, to, place) {
        if (!layouts.includes(from) || !layouts.includes(to)) {
            return "unknown layout '" + (layouts.includes(from) ? to : from) + "'";
        }
        const member = Rows.entries(list(from))[at.entry]?.members[at.member];
        if (!member) {
            return "no such module in " + from;
        }
        if (strips.includes(to) && Blocks.stripless().includes(member.name)) {
            return "'" + member.name + "' is not made for a strip";
        }
        if (to !== from && full(to)) {
            return to + " is full";
        }
        const all = lists();
        const result = Rows.move(all, from, at, to, place);
        if (result.error === "sidebar") {
            return "'" + Rows.formatMember(member) + "' stays in the sidebar " + Rows.stripSide(to) + ", which lists it";
        }
        if (Object.keys(result.lists).some(l => JSON.stringify(result.lists[l]) !== JSON.stringify(all[l]))) {
            save(result.lists);
        }
        return "";
    }

    // Whether the strip `layout` has no room for one more block, by its last fit report. A strip no
    // screen shows has room.
    function full(layout) {
        const report = reports[layout];
        if (!strips.includes(layout) || !report || report.room === undefined) {
            return false;
        }
        return Rows.stripFull(report.modules.filter(block => block.shown).length, report.room, Theme.geometry("W") + Theme.geometry("g"));
    }

    function commit(layout, items) {
        const changes = {};
        changes[layout] = items;
        save(changes);
    }

    // Writes `changes`, lists by layout, to the file a change is saved to, in one write.
    function save(changes) {
        const file = target();
        const held = Object.assign({}, file.lists);
        if (file !== own()) {
            layouts.forEach(l => held[l] = list(l));    // a new file for this theme starts as what the theme shows now
        }
        const next = Rows.merge(held, changes);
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

        function move(name: string, from: string, to: string, place: string): string {
            if (place.trim() !== "" && !/^\s*\d+\s*$/.test(place)) {
                return "place '" + place + "' is not an entry's index";
            }
            return root.move(name, from, to, place.trim() === "" ? -1 : Number(place));
        }
    }
}
