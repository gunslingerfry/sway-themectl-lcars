pragma Singleton

import Quickshell
import QtQuick
import ".."
import "Desktop.js" as Desktop

// Which header or sidebar card is open, and the blocks that open them.
// A block registers itself under a kind ("clock", "weather") and exposes `screen`; the popup of that
// kind on the same screen anchors to it. One card is open at a time, besides the pinned ones: a
// pinned kind stays open whatever else is shown, until it is unpinned or hide()n. The meter graph
// card ("meters") keeps its own open state but is pinned here like the rest. Nothing opens without
// an anchor.
// A pinned card that has been moved is one card on the desktop, wherever it was dragged from: its
// place is kept here (`spots`), and the overlay of its kind on each screen it lies on draws it there,
// with the content of the block it was opened from (cardAnchor()).
QtObject {
    id: root

    property string shown: ""
    property var pinned: []
    // popups.pinned_layer: "overlay" puts a pinned card above fullscreen windows; anything else, the default "top", below them.
    readonly property bool pinnedOnOverlay: Theme.lookup("popups", "pinned_layer", "top") === "overlay"
    property var entries: []
    // Each moved, pinned card by kind, until it is unpinned: { x, y, drawn, block, screen, held }. x
    // and y are its top left on the desktop and `drawn` all it draws, relative to that (Desktop.js);
    // `block` is the block it was opened from, `screen` the name of the screen it was first moved on,
    // and `held` the name of the screen whose copy of it a drag holds, or "".
    property var spots: ({})
    // What moved cards show that is their own, by kind and name (Popups/Shared.qml).
    property var views: ({})
    // Every card overlay (Popups/CardOverlay, Sidebar/MeterGraphPopup), for moveCard() and where().
    property var overlays: []
    readonly property var screens: Quickshell.screens
    // Where each screen lies and how large it is: a screen that is moved or resized changes the desktop too.
    readonly property string geometry: Quickshell.screens.map(s => [s.name, s.x, s.y, s.width, s.height].join(",")).join(";")

    // A screen that goes away, moves, or changes size leaves each moved card on the desktop there is
    // now, once the frame has laid itself out again.
    onScreensChanged: keepSoon()
    onGeometryChanged: keepSoon()
    property Timer settling: Timer {
        interval: 300
        onTriggered: root.keepAll()
    }
    // Blocks that take over moved cards when the frame settles, by kind (register()).
    property var heirs: ({})
    // What the open card of a kind shows on each screen, by kind and screen name, as its block says
    // (remember()), kept for a block that takes the place of that one, as when the block is pulled
    // to another list and is made anew there. Nothing binds to it.
    property var shownOn: ({})
    // The tab chosen on a card with tabs, by kind and the key of what the card shows, kept for as
    // long as the frame runs, whichever screen or block shows the card (tab(), chooseTab()).
    property var tabs: ({})

    function register(kind, item) {
        entries = entries.filter(e => e.item !== item && alive(e.item)).concat([{
            "kind": kind,
            "item": item
        }]);
        // A moved card takes the newest block on its block's screen, as when the sidebar is laid out
        // again, or this one once its block has gone, so that it still has something to show. It
        // does so once the frame has settled, so that cards being torn down are not asked to move.
        const s = spots[kind];
        if (s && (!alive(s.block) || s.block.screen === item.screen)) {
            heirs[kind] = item;
            keepSoon();
        }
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
        if (!on) {
            drop(kind);
        }
        if (isPinned(kind) !== on) {
            pinned = on ? pinned.concat([kind]) : pinned.filter(k => k !== kind);
        }
    }

    // Notes that the card of `kind` on the screen named `screen` shows `value`, or that none is open
    // there for "".
    function remember(kind, screen, value) {
        const all = Object.assign({}, shownOn);
        all[kind] = Object.assign({}, shownOn[kind] ?? {});
        all[kind][screen] = value;
        shownOn = all;
    }

    // What remember() last noted for `kind`, by screen name.
    function remembered(kind) {
        return shownOn[kind] ?? {};
    }

    // The key of the tab chosen on the card of `kind` that shows `key`, or "" for none chosen yet.
    function tab(kind, key) {
        return tabs[kind + ":" + key] ?? "";
    }

    function chooseTab(kind, key, value) {
        const next = Object.assign({}, tabs);
        next[kind + ":" + key] = value;
        tabs = next;
    }

    // The moved card of `kind`, or null.
    function spot(kind) {
        return spots[kind] ?? null;
    }

    // Forgets where the card of `kind` was moved; it goes back beside its block.
    function drop(kind) {
        if (spots[kind] !== undefined) {
            const rest = Object.assign({}, spots);
            delete rest[kind];
            spots = rest;
            const seen = Object.assign({}, views);
            delete seen[kind];
            views = seen;
        }
    }

    // The block the moved card of `kind` takes its content from: the one it was opened from (or the
    // one that took its place, register()), or, once that is gone, the newest of its kind.
    function origin(kind) {
        const s = spots[kind];
        return s && alive(s.block) ? s.block : blocks(kind)[0] ?? null;
    }

    // Whether the moved card of `kind` is drawn on `screen`: some of it lies there, or a drag holds it
    // there. Never on a screen that has gone.
    function showsOn(kind, screen) {
        const s = spots[kind];
        return !!s && present(screen) && (s.held === screen.name || Desktop.overlaps(s.x, s.y, s.drawn, screen));
    }

    function present(screen) {
        return !!screen && Quickshell.screens.indexOf(screen) >= 0;
    }

    // The block the card of `kind` on `screen` shows: as anchorOn() until the card is moved, then
    // its origin() wherever the card is drawn on `screen`, and null elsewhere.
    function cardAnchor(kind, screen) {
        if (!spots[kind]) {
            return anchorOn(kind, screen);
        }
        return showsOn(kind, screen) ? origin(kind) : null;
    }

    // Moves the card of `kind` to (x, y) on the desktop, or as near as it may lie: wholly on the
    // desktop and clear of what its theme keeps clear on each screen. `card` is a Popups/PopupCard
    // of that kind, for its theme and, unless `drawn` is given, its size; `block` is the block it was
    // opened from, and `from` the name of the screen it is moved on.
    function place(kind, card, block, from, x, y, drawn) {
        const old = spots[kind] ?? null;
        drawn = drawn ?? Desktop.union(card.extent, card.tab);
        const desk = Quickshell.screens.map(s => ({
            "name": s.name,
            "x": s.x,
            "y": s.y,
            "width": s.width,
            "height": s.height,
            "clear": card.clearance(s)
        }));
        const at = Desktop.keep(x, y, drawn, desk);
        const next = {
            "x": at.x,
            "y": at.y,
            "drawn": drawn,
            "block": block,
            "screen": old ? old.screen : from,
            "held": card.dragging ? from : old ? old.held : ""
        };
        if (!old || JSON.stringify([old.x, old.y, old.drawn, old.screen, old.held]) !== JSON.stringify([next.x, next.y, next.drawn, next.screen, next.held]) || old.block !== block) {
            const all = Object.assign({}, spots);
            all[kind] = next;
            spots = all;
        }
    }

    // A drag of the card of `kind` has ended.
    function release(kind) {
        const s = spots[kind];
        if (s && s.held !== "") {
            const all = Object.assign({}, spots);
            all[kind] = Object.assign({}, s, { "held": "" });
            spots = all;
        }
    }

    // Puts the moved card of `kind` back within the limits of the screens there are now, at the size
    // an overlay that shows it gives it, or at its last size when no screen that remains shows it.
    function keep(kind) {
        const s = spots[kind];
        if (!s) {
            return;
        }
        const live = overlays.filter(o => alive(o) && o.kind === kind && present(o.screen));
        const order = live.filter(o => o.visible && o.screen.name === s.held).concat(live.filter(o => o.visible), live);
        // The first that answers: an overlay whose sidebar is being laid out again may be going.
        for (const by of order) {
            try {
                // While a drag holds a copy, that copy's screen stays the one held.
                place(kind, by.cardBody, s.block, s.held !== "" ? s.held : s.screen, s.x, s.y, by.visible ? undefined : s.drawn);
                return;
            } catch (e) {
                continue;
            }
        }
    }

    // Keeps each moved card within the limits once the frame has settled, when cards being torn
    // down, whose functions cannot be called, are gone.
    function keepSoon() {
        settling.restart();
    }

    // Hands each moved card to the block that takes it over, and keeps each on the screens there are.
    function keepAll() {
        const all = Object.assign({}, spots);
        Object.keys(heirs).forEach(kind => {
            if (all[kind] && alive(heirs[kind])) {
                all[kind] = Object.assign({}, all[kind], { "block": heirs[kind] });
            }
        });
        heirs = ({});
        spots = all;
        Object.keys(spots).forEach(kind => keep(kind));
    }

    function enlist(overlay) {
        overlays = overlays.filter(o => o !== overlay && alive(o)).concat([overlay]);
    }

    // The live overlays that show the card of `kind`, leftmost screen first.
    function shownOverlays(kind) {
        return overlays.filter(o => alive(o) && o.kind === kind && o.visible && present(o.screen)).sort((a, b) => a.screen.x - b.screen.x || a.screen.y - b.screen.y);
    }

    // Moves the pinned card of `kind` to (x, y) on the desktop, or as near as it may lie; a card not
    // yet moved is taken from the leftmost screen that shows it. "" when moved, else why not.
    function moveCard(kind, x, y) {
        if (!isPinned(kind)) {
            return "'" + kind + "' is not pinned";
        }
        const s = spots[kind];
        const shown = shownOverlays(kind);
        const by = shown.find(o => o.screen.name === s?.held) ?? shown[0];
        if (!by) {
            return "no card '" + kind + "' is shown";
        }
        by.moveCard(x, y);
        return "";
    }

    // Where the card of `kind` is: whether it is pinned and moved, a moved card's top left on the
    // desktop, and for each screen that shows it, its box on the desktop. A card not moved has a copy
    // on each screen with a block of its kind.
    function where(kind) {
        const s = spots[kind];
        const out = {
            "kind": kind,
            "pinned": isPinned(kind),
            "moved": !!s
        };
        if (s) {
            out.x = s.x;
            out.y = s.y;
        }
        out.cards = shownOverlays(kind).map(o => o.box());
        return out;
    }

    // The value `name` that the moved card of `kind` shares, or undefined.
    function view(kind, name) {
        return (views[kind] ?? {})[name];
    }

    function share(kind, name, value) {
        if (!spots[kind]) {
            return;
        }
        const all = Object.assign({}, views);
        all[kind] = Object.assign({}, views[kind] ?? {});
        all[kind][name] = value;
        views = all;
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
