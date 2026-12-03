pragma Singleton

import Quickshell
import Quickshell.Io
import QtQuick

// The to-do list that the Todo block counts and its window edits: a plain text file, one item per
// line, blank lines skipped. One item may be marked to show on the block: its line starts with
// "* ", and only the first such line counts. The file is the `todo.file` token (a leading ~ is the
// home directory), by default ~/.config/sway-themectl/todo.txt: beside the overlay, so it can be
// kept in version control with it. It is watched, so a line appended from a terminal shows at once.
//
// Nothing here ever replaces a file it has not read. Until the file has been read, or while there
// is none, add() appends its item to the file, making the file and its directory if need be, and
// then reads it; the other changes wait for that read. Once it has been read, every change
// rewrites it whole.
//
// done() takes an item off the list and remembers it; undo() puts the last one taken off back
// where it was, marked again if it was marked and nothing else is now. That memory lasts as long
// as the frame runs.
Singleton {
    id: root

    readonly property string home: Quickshell.env("HOME")
    readonly property string configured: String(Theme.tokens.todo?.file ?? "").trim()
    readonly property string path: configured === "" ? home + "/.config/sway-themectl/todo.txt"
        : configured === "~" || configured.startsWith("~/") ? home + configured.slice(1) : configured
    property var items: []
    property int marked: -1           // index of the item the block shows, -1 for none
    property bool defaulted: false    // the mark is on the top item only because the marked one was checked off
    readonly property string shown: marked >= 0 && marked < items.length ? items[marked] : ""
    property var removed: []          // [{text, index, marked}], the newest last
    property bool present: false      // the file exists and has been read
    property var waiting: []          // items to append to a file that has not been read
    readonly property int undoDepth: 50

    // {items, marked} of the file's text.
    function parse(text) {
        const list = [];
        let mark = -1;
        for (const raw of text.split("\n")) {
            let line = raw.trim();
            const starred = line === "*" || line.startsWith("* ");
            if (starred) {
                line = line.slice(1).trim();
            }
            if (line === "") {
                continue;
            }
            if (starred && mark < 0) {
                mark = list.length;
            }
            list.push(line);
        }
        return {
            "items": list,
            "marked": mark
        };
    }

    function serialise(list, mark) {
        return list.map((item, i) => (i === mark ? "* " : "") + item + "\n").join("");
    }

    // One line of text for an item: runs of white space become one space, and a leading star is
    // dropped, since at the head of a line that is the mark.
    function clean(text) {
        return String(text).replace(/\s+/g, " ").trim().replace(/^(\*( |$))+/, "").trim();
    }

    // Adds an item at the end. Returns false for text that is blank.
    function add(text) {
        const item = clean(text);
        if (item === "") {
            return false;
        }
        if (present) {
            commit(items.concat([item]), marked);
            return true;
        }
        items = items.concat([item]);       // shown at once; the read that follows the append settles it
        waiting = waiting.concat([item]);
        pump();
        return true;
    }

    // Checks off the item at `index`: it leaves the list and can be brought back with undo().
    // When it is the marked item, the mark passes to the item at the top of what is left, so the
    // block goes on showing something.
    function done(index) {
        if (!present || index < 0 || index >= items.length) {
            return;
        }
        const wasMarked = index === marked;
        removed = removed.concat([{
            "text": items[index],
            "index": index,
            "marked": wasMarked
        }]).slice(-undoDepth);
        const next = items.filter((item, i) => i !== index);
        if (wasMarked) {
            defaulted = next.length > 0;
        }
        commit(next, wasMarked ? (next.length > 0 ? 0 : -1) : index < marked ? marked - 1 : marked);
    }

    // Marks the item at `index` as the one the block shows, or clears the mark if it has it.
    function mark(index) {
        if (!present || index < 0 || index >= items.length) {
            return;
        }
        defaulted = false;
        commit(items, index === marked ? -1 : index);
    }

    // Puts the last item checked off back where it was. Returns false when there is none. If it
    // had the mark, it gets the mark back, unless you have marked another item since.
    function undo() {
        if (!present || removed.length === 0) {
            return false;
        }
        const last = removed[removed.length - 1];
        removed = removed.slice(0, -1);
        const next = items.slice();
        const at = Math.min(last.index, next.length);
        next.splice(at, 0, last.text);
        const reclaims = last.marked && (marked < 0 || defaulted);
        if (reclaims) {
            defaulted = false;
        }
        commit(next, reclaims ? at : marked < 0 ? -1 : at <= marked ? marked + 1 : marked);
        return true;
    }

    // Rewrites the file, which has been read, with the list as it now is.
    function commit(next, mark) {
        items = next;
        marked = mark;
        file.setText(serialise(next, mark));
    }

    // Appends the waiting items one at a time, then reads the file.
    function pump() {
        if (append.running) {
            return;
        }
        if (waiting.length === 0) {
            file.reload();
            return;
        }
        const item = waiting[0];
        waiting = waiting.slice(1);
        append.command = ["sh", "-c", 'mkdir -p "$(dirname "$1")" && printf "%s\\n" "$2" >> "$1"', "sh", path, item];
        append.running = true;
    }

    // Takes what the file holds. The list is replaced only when it differs, since a new list
    // makes the window lay its rows out again.
    function adopt(read) {
        if (JSON.stringify(read.items) !== JSON.stringify(items)) {
            items = read.items;
        }
        marked = read.marked;
    }

    FileView {
        id: file

        path: root.path
        atomicWrites: true
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: {
            // While items are being appended the file is not yet what the list should be: the
            // read that follows the last append is the one that counts.
            if (root.waiting.length === 0 && !append.running) {
                root.present = true;
                root.adopt(root.parse(text()));
            }
        }
        onLoadFailed: {
            root.present = false;
            if (root.waiting.length === 0 && !append.running) {
                root.adopt(root.parse(""));
            }
        }
    }

    Process {
        id: append

        onExited: root.pump()
    }
}
