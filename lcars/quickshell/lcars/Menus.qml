pragma Singleton

import Quickshell
import Quickshell.Io
import QtQuick
import "Run.js" as RunRows

// The frame's command menus, and which one is open on which screen. One menu is open at a time.
// A menu is { prompt, needs, ... } and gets its entries in one of three ways:
//   entries  a fixed list
//   lists    a command; each line it prints becomes an entry, read afresh every time the menu opens
//   reads    a file; each line of it becomes an entry, read the first time the menu opens
// and those two name, in `line`, the function here that makes an entry of a line.
// An entry is { id, name, genericName, icon, command }, the shape the launcher's list shows, and may
// add `glyph`, a character drawn in place of an icon, and `plain`, which shows the name as written
// and not in capitals. `needs` is a program, or a list of them: a menu that lacks one offers no
// entries, and says which. The check runs when the shell starts and again each time a menu opens.
// A menu may also carry `width` for its card, `empty` to say when it has no entries, and `strike`,
// where and how a conduit theme breaks its screen (see Launcher/LauncherPanel).
// `typed` names the function here that makes an entry of the typed text, or null for none: that
// entry comes first, above the entries the text narrows, so Enter takes the text as it is. `plain`
// shows the typed text as written, not in capitals.
// A chosen command runs a moment after the menu has closed, so a screenshot never shows the menu.
Singleton {
    id: root

    property string shown: ""        // the open menu's name, or ""
    property var screen: null        // the screen it is open on
    property var pending: []         // the chosen command, waiting for the menu to leave the screen
    property var fetched: ({})       // entries read for the menus that list or read theirs, by menu name
    property string listing: ""      // the menu whose `lists` command is running
    property string relist: ""       // the menu to list next, asked for while that command ran
    property string filing: ""       // the menu whose `reads` file is being read
    property string seed: ""         // text the next menu to open starts with, taken by its page

    readonly property string themeDir: Quickshell.env("HOME") + "/.config/themes/active/"
    readonly property string bin: themeDir + "bin/"
    readonly property var menus: ({
        "power": {
            "prompt": "POWER",
            "needs": "",
            "entries": [
                entry("LOCK", "Lock the screen", "system-lock-screen", [bin + "lcars-lockman.sh"]),
                entry("LOGOUT", "End the sway session", "system-log-out", ["swaymsg", "exit"]),
                entry("SUSPEND", "Sleep", "system-suspend", ["systemctl", "suspend"]),
                entry("REBOOT", "Restart", "system-reboot", ["systemctl", "reboot"]),
                entry("SHUTDOWN", "Power off", "system-shutdown", ["systemctl", "poweroff", "-i"])
            ],
            // The bottom right corner itself, small, under the last row's text.
            "strike": { "x": -6, "y": -4, "seed": 0.11, "size": 0.7 }
        },
        "screenshot": {
            "prompt": "SHOT",
            "needs": "grimshot",
            "entries": [
                shot("ACTIVE", "The focused window", "window"),
                shot("SCREEN", "Every output", "view-fullscreen"),
                shot("OUTPUT", "The focused output", "video-display"),
                shot("AREA", "An area you drag out", "image-crop"),
                shot("WINDOW", "A window you click", "focus-windows")
            ],
            // The top edge, over the empty middle of the entry line.
            "strike": { "x": -210, "y": 6, "seed": 0.83, "size": 0.75 }
        },
        "clipboard": {
            "prompt": "CLIP",
            "needs": ["cliphist", "wl-copy"],
            "lists": ["cliphist", "list"],
            "line": "clip",
            "empty": "NOTHING COPIED YET",
            "width": 760,
            // The top right corner itself, clear of the text, which fills these rows.
            "strike": { "x": -16, "y": 10, "seed": 0.37, "size": 0.7, "calmFrom": 1.2, "calmTo": 3.4 }
        },
        "emoji": {
            "prompt": "EMOJI",
            "needs": "wl-copy",
            "reads": themeDir + "emoji/emoji.tsv",
            "line": "emoji",
            "empty": "THE EMOJI LIST IS MISSING",
            // The bottom edge, in the gap between the names and the group names.
            "strike": { "x": -235, "y": -6, "seed": 0.94, "size": 0.85 }
        },
        "themes": {
            "prompt": "THEME",
            "needs": ["python3", "sway-themectl"],
            "lists": [bin + "lcars-themes", "list"],
            "line": "theme",
            "empty": "NO THEMES FOUND",
            // The bottom left corner itself, under the colours: its breaks run up the left edge and
            // along the bottom, across neither the colours nor the names.
            "strike": { "x": 6, "y": -4, "seed": 0.10, "size": 0.55, "calmFrom": 4.6, "calmTo": 6.3 }
        },
        "run": {
            "prompt": Theme.relabel("RUN"),
            "needs": "python3",
            "lists": [bin + "lcars-run", "list"],
            "line": "ran",
            "typed": "toRun",
            "plain": true,
            "empty": Theme.relabel("TYPE A COMMAND"),
            "width": 760,
            // The top left corner itself: its breaks run along the top and down the left edge, across
            // neither the prompt nor the commands.
            "strike": { "x": 8, "y": 8, "seed": 0.91, "size": 0.45, "calmFrom": 0.1, "calmTo": 1.47 }
        }
    })
    // Every program some menu needs, each once.
    readonly property var programs: {
        const all = [];
        for (const name of Object.keys(menus)) {
            for (const program of [].concat(menus[name].needs)) {
                if (program !== "" && !all.includes(program)) {
                    all.push(program);
                }
            }
        }
        return all;
    }

    function entry(name, genericName, icon, command) {
        return {
            "id": name,
            "name": name,
            "genericName": genericName,
            "icon": icon,
            "command": command
        };
    }

    // A grimshot entry: saves the target named by `name` and says where in a notification.
    function shot(name, genericName, icon) {
        return entry(name, genericName, icon, ["grimshot", "--notify", "save", name.toLowerCase()]);
    }

    // One line of `cliphist list`, "<id><tab><preview>": the entry copies that item back.
    function clip(line) {
        const tab = line.indexOf("\t");
        return {
            "id": tab < 0 ? line : line.slice(0, tab),
            "name": (tab < 0 ? line : line.slice(tab + 1)).replace(/\s+/g, " ").trim(),
            "genericName": "",
            "icon": "",
            "plain": true,
            "command": ["sh", "-c", 'printf "%s" "$1" | cliphist decode | wl-copy', "sh", line]
        };
    }

    // One line of the emoji list, "<emoji><tab><name><tab><group>": the entry copies the emoji.
    function emoji(line) {
        const parts = line.split("\t");
        return {
            "id": parts[0],
            "name": parts[1] ?? "",
            "genericName": parts[2] ?? "",
            "icon": "",
            "glyph": parts[0],
            "command": ["wl-copy", "--", parts[0]]
        };
    }

    // One line of `lcars-themes list`, a JSON object: the entry switches to that theme. `chips` are
    // its colours, up to the four `chipSlots` holds room for; a line that is not such an object
    // makes an entry that is never shown.
    function theme(line) {
        let told = null;
        try {
            told = JSON.parse(line);
        } catch (e) {
        }
        const ok = told !== null && typeof told.theme === "string";
        return {
            "id": ok ? told.theme : line,
            "name": ok ? told.name : "",
            "genericName": !ok ? "" : told.active ? "ACTIVE · " + told.set : told.set,
            "icon": "",
            "chips": ok && Array.isArray(told.colors) ? told.colors : [],
            "chipSlots": 4,
            "active": ok && told.active === true,
            "noDisplay": !ok,
            "command": ok ? [bin + "lcars-themes", "apply", told.theme] : []
        };
    }

    // One line of `lcars-run list`: a run still going, or an earlier one (Run.js).
    function ran(line) {
        return RunRows.entry(line, bin, word => Theme.relabel(word));
    }

    // The typed text as a command to run, or null (Run.js).
    function toRun(text) {
        return RunRows.typed(text, bin, word => Theme.relabel(word));
    }

    // The entries `name` has to offer now.
    function entriesOf(name) {
        return menus[name]?.entries ?? fetched[name] ?? [];
    }

    // The first program `menu` needs and lacks, or "" when it can offer its entries.
    function lacking(menu) {
        return [].concat(menu.needs).find(program => program !== "" && !checker.has(program)) ?? "";
    }

    function keep(name, entries) {
        const next = Object.assign({}, fetched);
        next[name] = entries;
        fetched = next;
    }

    // Whether `name`'s entries are being read just now.
    function busy(name) {
        return name !== "" && (listing === name || relist === name || filing === name);
    }

    // The lines of `text` that hold an entry of `name`, each made into one. A line that starts
    // with "# " is a comment; one that starts with "#" alone may be an emoji, the keycap #.
    function entriesFrom(name, text) {
        const make = root[menus[name]?.line];
        return make ? text.split("\n").filter(line => line.trim() !== "" && !line.startsWith("# ")).map(make) : [];
    }

    function list(name) {
        if (lister.running) {
            relist = name;      // one command at a time: this menu is listed when that one ends
            return;
        }
        listing = name;
        lister.command = menus[name].lists;
        lister.running = true;
    }

    // Opens `name` on `onScreen`, with `typed`, if given, in its entry field.
    function open(name, onScreen, typed) {
        const menu = menus[name];
        if (!menu || !onScreen) {
            return;
        }
        checker.check();
        if (menu.lists) {
            list(name);
        } else if (menu.reads && fetched[name] === undefined && filing === "") {
            filing = name;
            listFile.path = menu.reads;
        }
        screen = onScreen;
        shown = name;
        seed = typed ?? "";             // once shown: its page takes it (Modules/CommandMenu)
    }

    // Closes `name`, or whichever menu is open when no name is given.
    function close(name) {
        if (name === undefined || shown === name) {
            shown = "";
        }
    }

    function run(chosen) {
        close();
        pending = chosen.command;
        runLater.restart();
    }

    Timer {
        id: runLater

        interval: 150
        onTriggered: Quickshell.execDetached(root.pending)
    }

    ProgramCheck {
        id: checker

        programs: root.programs
        Component.onCompleted: check()
    }

    // What a menu's `lists` command prints. A command that fails lists nothing.
    Process {
        id: lister

        stdout: StdioCollector {
            onStreamFinished: root.keep(root.listing, root.entriesFrom(root.listing, text))
        }
        onExited: {
            root.listing = "";
            if (root.relist !== "") {
                const next = root.relist;
                root.relist = "";
                root.list(next);
            }
        }
    }

    // A menu's `reads` file: the emoji list. A file that cannot be read leaves the menu empty,
    // and it is tried again the next time the menu opens.
    FileView {
        id: listFile

        printErrors: false
        onLoaded: {
            root.keep(root.filing, root.entriesFrom(root.filing, text()));
            root.filing = "";
        }
        onLoadFailed: {
            root.filing = "";
            path = "";
        }
    }
}
