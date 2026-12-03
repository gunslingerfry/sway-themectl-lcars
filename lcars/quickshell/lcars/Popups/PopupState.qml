pragma Singleton

import QtQuick

// Which header or sidebar card is open, and the blocks that open them.
// A block registers itself under a kind ("clock", "weather") and exposes `screen`; the popup of that
// kind on the same screen anchors to it. One card is open at a time; nothing opens without an anchor.
QtObject {
    id: root

    property string shown: ""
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

    function hide(kind) {
        if (shown === kind) {
            shown = "";
        }
    }

    function toggle(kind) {
        if (shown === kind) {
            hide(kind);
        } else {
            show(kind);
        }
    }
}
