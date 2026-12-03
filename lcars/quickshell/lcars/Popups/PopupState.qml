pragma Singleton

import QtQuick
import ".."

// Which header or sidebar card is open, and the blocks that open them.
// A block registers itself under a kind ("clock", "weather") and exposes `screen`; the popup of that
// kind on the same screen anchors to it. One card is open at a time, besides the pinned ones: a
// pinned kind stays open whatever else is shown, until it is unpinned or hide()n. The meter graph
// card ("meters") keeps its own open state but is pinned here like the rest. Nothing opens without
// an anchor.
QtObject {
    id: root

    property string shown: ""
    property var pinned: []
    // popups.pinned_layer: "overlay" puts a pinned card above fullscreen windows; anything else, the default "top", below them.
    readonly property bool pinnedOnOverlay: Theme.lookup("popups", "pinned_layer", "top") === "overlay"
    property var entries: []

    function register(kind, item) {
        entries = entries.filter(e => e.item !== item && alive(e.item)).concat([{
            "kind": kind,
            "item": item
        }]);
    }

    function unregister(item) {
        entries = entries.filter(e => e.item !== item);
    }

    // The newest live block of `kind` on `screen`, or null. Items are never unregistered on destruction
    // (mutating the registry during engine teardown re-lays out labels after Qt's font database is
    // gone and aborts the process), so destroyed entries are skipped here instead.
    function anchorOn(kind, screen) {
        for (let i = entries.length - 1; i >= 0; i--) {
            const e = entries[i];
            if (e.kind === kind && alive(e.item) && e.item.screen === screen) {
                return e.item;
            }
        }
        return null;
    }

    // Every live block of `kind`, the newest first.
    function blocks(kind) {
        return entries.filter(e => e.kind === kind && alive(e.item)).map(e => e.item).reverse();
    }

    function alive(item) {
        try {
            return item !== null && item !== undefined && item.screen !== undefined;
        } catch (e) {
            return false;
        }
    }

    function show(kind) {
        if (entries.some(e => e.kind === kind && alive(e.item))) {
            shown = kind;
        }
    }

    // Closes the card and unpins it.
    function hide(kind) {
        setPinned(kind, false);
        if (shown === kind) {
            shown = "";
        }
    }

    function isPinned(kind) {
        return pinned.indexOf(kind) >= 0;
    }

    function isOpen(kind) {
        return shown === kind || isPinned(kind);
    }

    function setPinned(kind, on) {
        if (isPinned(kind) !== on) {
            pinned = on ? pinned.concat([kind]) : pinned.filter(k => k !== kind);
        }
    }

    // Pins the card, opening it if it is not open. False when no block of `kind` can anchor it.
    function pin(kind) {
        if (!entries.some(e => e.kind === kind && alive(e.item))) {
            return false;
        }
        setPinned(kind, true);
        return true;
    }

    // Unpins the card; it stays open as an ordinary card, in place of the one shown.
    function unpin(kind) {
        if (isPinned(kind)) {
            setPinned(kind, false);
            shown = kind;
        }
    }

    function togglePin(kind) {
        if (isPinned(kind)) {
            unpin(kind);
        } else {
            pin(kind);
        }
    }

    function toggle(kind) {
        if (isOpen(kind)) {
            hide(kind);
        } else {
            show(kind);
        }
    }
}
