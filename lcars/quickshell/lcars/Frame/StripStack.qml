import QtQuick
import QtQuick.Layouts
import Quickshell
import ".."
import "../Popups"
import "Blocks.js" as Blocks
import "Rows.js" as Rows

// The blocks Slots lists for one strip, such as "left-top", side by side in the strip's row, one
// bar high and one sidebar width (`W`) wide, each with the grout that parts it from the piece that
// fills the row. The first in the list stands next to that piece. A row of the list is taken as its
// blocks one after the other (Rows.strip()). A block the screen's sidebar also lists stays in the
// sidebar, and one not made for a strip is left out; each says so in the log.
// The strip takes at most `room`: what the other pieces of its row leave, less what the piece that
// fills the row keeps (Rows.stripRoom()). When its blocks need more, optional ones go first, then the last in the
// list (Rows.stripFit()). It publishes a report for `slots fit`.
// Each block is loaded whole, at its sidebar size (Frame/BlockLoader.qml), on the frame itself
// (`chrome`, the parent of the strip's row), over its piece and growing away from the strip. It
// stays loaded, so that it reads what it shows as it would in a sidebar, but while it is closed it
// is unseen and takes no input. Its piece in the strip is one line: the block's `lineItem` drawn
// as it is in the whole form, or else its text (Rows.stripLine()) cut with an ellipsis, beside a
// LevelBar of its `level`. A click on the piece opens the whole form and passes the click on.
// The whole form opens once the pointer has rested on the piece for the `strip.open_after` token
// (seconds), and closes `strip.close_after` after the pointer has left both, but not while a card
// it opened is open and not pinned. One is open at a time on a screen: the frame's `popped`, which
// the frame's input region takes in. A block left out by the fit is hidden, as in a sidebar.
// A block can be pulled off the strip, by its piece or its whole form, and the strip is an area a
// pull may end in (Frame/Pull.qml) while it has room, the block is made for a strip, and the
// screen's sidebar would not still list it (Rows.move()): its whole
// `room`, from the end of its last block away from the piece that fills the row. Over it, a gap
// opens where the block would go. A StripMarker shows the area at that end, as the `strip.marker`
// token says (Pull.marker): "small" keeps a mark there, one bar square, and lights the whole area
// while a pull runs; "pull" only lights it; "off" shows nothing.
Item {
    id: root

    required property string layout
    readonly property int grout: Theme.geometry("g")
    readonly property int barH: Theme.geometry("h")
    readonly property int cellW: Theme.geometry("W")
    readonly property bool fromTop: !layout.endsWith("-bottom")   // a block grows down from a top strip, up from a bottom one
    readonly property bool mirrored: inheritedMirrored()
    readonly property Item chrome: parent ? parent.parent : null
    readonly property int openAfter: Rows.delayMs(Theme.lookup("strip", "open_after", null), 0.15)
    readonly property int closeAfter: Rows.delayMs(Theme.lookup("strip", "close_after", null), 0.3)
    readonly property var picked: {
        const side = Rows.stripSide(layout);
        return Rows.strip(Slots.list(layout), side !== "" ? Slots.list(side) : [], Blocks.stripless());
    }
    // Each block with its key (Rows.rowKeys()) and where it stands in the list: { key, members, at }.
    // A block whose key stays keeps its piece and its whole form as they are when the list changes,
    // its marks included.
    readonly property var rows: {
        const kept = picked.entries.map((entry, i) => ({
            "members": entry.members,
            "at": picked.at[i]
        })).filter(entry => Blocks.describe(entry.members[0].name) !== null);
        const keys = Rows.rowKeys(kept.map(entry => entry.members));
        kept.forEach((entry, i) => entry.key = keys[i]);
        return kept;
    }
    readonly property var onScreen: QsWindow.window?.screen ?? null
    readonly property int markSlot: Pull.marker === "small" ? barH + grout : 0
    readonly property int each: cellW + grout
    // The room for blocks: `room` less the mark's.
    readonly property real blockRoom: Math.max(0, room - markSlot)
    // The block shown before which a pull's gap opens, as an index of `rows`, rows.length for after
    // the last, or -1 for none.
    readonly property int gapPiece: {
        if (Pull.over !== layout) {
            return -1;
        }
        const shown = [];
        for (let i = 0; i < rows.length; i++) {
            if (slotOf[rows[i].key] >= 0) {
                shown.push(i);
            }
        }
        const k = Rows.gapAt(shown.map(i => rows[i].at.entry), Pull.place);
        return k < 0 ? -1 : k < shown.length ? shown[k] : rows.length;
    }
    property var told: []   // what the log last said of this strip's list, so each is said once
    // What the other pieces of the row leave: each shown one takes its preferred width, or else its
    // implicit width, and the one that fills the row keeps its share (Rows.stripRoom()). Never read
    // from this strip's own width, which follows from it.
    readonly property real room: {
        const row = parent;
        if (!row) {
            return 0;
        }
        let taken = 0;
        for (let i = 0; i < row.children.length; i++) {
            const piece = row.children[i];
            if (piece !== root && piece.visible && !piece.Layout.fillWidth) {
                taken += piece.Layout.preferredWidth >= 0 ? piece.Layout.preferredWidth : piece.implicitWidth;
            }
        }
        return Rows.stripRoom(row.width, taken);
    }
    property var slotOf: ({})   // per block's key, its index among those shown, for the colour rotation; -1 when off
    readonly property int count: Object.keys(slotOf).filter(key => slotOf[key] >= 0).length

    // Whether a pull may end here: the block is made for a strip, and it comes from this strip, or
    // there is room for one more and the screen's sidebar would not still list it.
    function takes() {
        return Pull.member !== null && Blocks.stripless().indexOf(Pull.member.name) < 0
            && (Pull.from === layout || !Rows.stripFull(count, blockRoom, each)
                && Rows.move(Slots.lists(), Pull.from, Pull.at, layout, -1).error === "");
    }

    // How far `x`, in this item's coordinates, lies from the end of the strip away from the piece
    // that fills the row, the end that stays put as blocks come and go.
    function fromEnd(x) {
        return mirrored ? x : width - x;
    }

    // Where the area begins along the strip, in this item's coordinates.
    function areaFrom() {
        return mirrored ? 0 : width - room;
    }

    function hit(x, y) {
        return y >= 0 && y < height && fromEnd(x) > 0 && fromEnd(x) <= room;
    }

    // The place a block let go of at `x` would take: before the first shown block whose middle lies
    // past it, reading from the piece that fills the row, as the blocks would stand with no gap.
    // Measured from the end that stays put, which a gap moves nothing at.
    function placeAt(x, y) {
        const shown = [];
        for (let i = 0; i < rows.length; i++) {
            const it = pieceFor(rows[i].key);
            if (!it || !it.visible) {
                continue;
            }
            const near = (mirrored ? strip.x + it.x : width - strip.x - it.x - it.width) - (gapPiece >= 0 && i < gapPiece ? each : 0);
            shown.push({ "entry": rows[i].at.entry, "from": -(near + each), "to": -near });
        }
        return Rows.placeAt(shown, -fromEnd(x), Rows.entries(Slots.list(layout)).length);
    }

    // The item of the block whose key is `key`, or null.
    function pieceFor(key) {
        for (let i = 0; i < repeater.count; i++) {
            const it = repeater.itemAt(i);
            if (it && it.modelData === key) {
                return it;
            }
        }
        return null;
    }

    // A member of the list as its report names it: "name" or "name:arg".
    function named(member) {
        return member.name + (member.arg ? ":" + member.arg : "");
    }

    function inheritedMirrored() {
        for (let item = parent; item; item = item.parent) {
            if (item.frameMirrored !== undefined) {
                return item.frameMirrored;
            }
        }
        return false;
    }

    // Which blocks fit, published with a report for `slots fit`: each block as in a sidebar's report,
    // and those left out of the list with why.
    function recompute() {
        const units = rows.map(entry => {
            const piece = pieceFor(entry.key);
            const member = entry.members[0];
            return {
                "hidden": member.hidden,
                "optional": member.optional,
                "present": piece ? piece.full.present : true,
                "quiet": piece ? piece.full.hushed : false
            };
        });
        const verdict = Rows.stripFit(units, blockRoom, each);
        const slots = {};
        rows.forEach((entry, r) => slots[entry.key] = verdict.slotOf[r]);
        slotOf = slots;
        Slots.report(layout, {
            "room": blockRoom,
            "used": verdict.used,
            "modules": rows.map((entry, r) => {
                const member = entry.members[0];
                return Object.assign({
                    "name": named(member),
                    "shown": verdict.shown[r],
                    "hidden": member.hidden,
                    "optional": member.optional
                }, member.hush ? { "quiet": units[r].quiet } : {});
            }),
            "out": picked.out
        });
    }

    // Warns of each block left out of the list, and of each name that is no block's, once while
    // the list leaves it out.
    function tell() {
        const lines = picked.out.map(block => "'" + block.name + "' left out of " + layout + ": "
            + (block.why === "sidebar" ? "the sidebar of its screen lists it" : "it is not made for a strip"));
        picked.entries.forEach(entry => {
            if (Blocks.describe(entry.members[0].name) === null) {
                lines.push("'" + entry.members[0].name + "' in " + layout + " is not a block's name");
            }
        });
        lines.forEach(line => {
            if (told.indexOf(line) < 0) {
                console.warn("StripStack: " + line);
            }
        });
        told = lines;
    }

    onBlockRoomChanged: refit.restart()
    onRowsChanged: refit.restart()
    onPickedChanged: tell()
    Component.onCompleted: {
        tell();
        Pull.register(root);
    }

    implicitWidth: count * each + (gapPiece >= 0 ? each : 0) + markSlot
    implicitHeight: barH
    Layout.fillHeight: true

    Row {
        id: strip

        height: parent.height
        layoutDirection: root.mirrored ? Qt.RightToLeft : Qt.LeftToRight

        Repeater {
            id: repeater

            model: ScriptModel {
                values: root.rows.map(entry => entry.key)
            }

            // One block: its piece in the strip, and its whole form.
            delegate: Item {
                id: piece

                required property int index
                required property string modelData      // its block's key
                // Its entry of `rows`, or the last it had while it is on its way out.
                readonly property var found: root.rows.find(entry => entry.key === modelData) ?? null
                property var kept: null
                readonly property var row: found ?? kept
                readonly property var member: row.members[0]
                readonly property bool showing: modelData in root.slotOf ? root.slotOf[modelData] >= 0 : !member.hidden
                readonly property color tint: Surge.sideColor(Math.max(0, root.slotOf[modelData] ?? index))
                readonly property Item block: loader.item
                readonly property bool open: root.chrome !== null && root.chrome.popped === pop
                readonly property int gap: root.gapPiece === index ? root.each : 0
                property real lastX: NaN
                property real lastY: NaN
                property alias full: loader

                // Whether the pointer is on the piece, or on the whole form while it is open.
                function pointed() {
                    const frame = root.chrome;
                    if (!frame || !frame.pointerIn || !piece.visible) {
                        return false;
                    }
                    const at = frame.pointerAt;
                    const on = small.mapFromItem(frame, at.x, at.y);
                    return on.x >= 0 && on.y >= 0 && on.x < small.width && on.y < small.height
                        || open && at.x >= pop.x && at.y >= pop.y && at.x < pop.x + pop.width && at.y < pop.y + pop.height;
                }

                // Whether a card opened from the block is open and not pinned.
                function carded() {
                    return PopupState.overlays.some(card => PopupState.alive(card) && card.visible && card.pinned !== true && Rows.stripPop(card.anchorItem) === pop);
                }

                function show() {
                    if (root.chrome && piece.visible) {
                        root.chrome.popped = pop;
                    }
                }

                // Follows the pointer: a rest on the closed piece opens it, and leaving both starts
                // the close. Nothing opens while a pull runs.
                function follow() {
                    if (pointed() && !Pull.active) {
                        shut.stop();
                        const at = root.chrome.pointerAt;
                        if (!open && (at.x !== lastX || at.y !== lastY || !rest.running)) {
                            rest.restart();
                        }
                        lastX = at.x;
                        lastY = at.y;
                    } else {
                        rest.stop();
                        lastX = NaN;
                        if (open && !shut.running) {
                            shut.restart();
                        }
                    }
                }

                width: root.each + gap
                height: root.barH
                visible: showing
                onFoundChanged: {
                    if (found !== null) {
                        kept = found;
                    }
                }
                Component.onCompleted: kept = found
                opacity: Pull.source === piece ? 0.4 : 1
                onVisibleChanged: {
                    if (!visible && open) {
                        root.chrome.popped = null;
                    }
                }

                Connections {
                    target: root.chrome
                    enabled: piece.visible

                    function onPointerAtChanged() {
                        piece.follow();
                    }

                    function onPointerInChanged() {
                        piece.follow();
                    }
                }

                Timer {
                    id: rest

                    interval: root.openAfter
                    onTriggered: {
                        if (piece.pointed() && !Pull.active) {
                            piece.show();
                        }
                    }
                }

                Timer {
                    id: shut

                    interval: root.closeAfter
                    onTriggered: {
                        if (piece.pointed() || !piece.open) {
                            return;
                        }
                        if (piece.carded()) {
                            restart();
                        } else {
                            root.chrome.popped = null;
                        }
                    }
                }

                // The piece in the strip. Its grout, and a pull's gap before it, are on the side of
                // the piece that fills the row.
                OneLine {
                    id: small

                    x: root.mirrored ? 0 : root.grout + piece.gap
                    width: root.cellW
                    height: root.barH
                    lineBlock: piece.block
                    lineName: root.named(piece.member)
                    fill: piece.block?.fill ?? piece.tint
                    hoverable: true
                    onClicked: {
                        piece.show();
                        piece.block?.clicked?.();
                    }
                    onRightClicked: {
                        piece.show();
                        piece.block?.rightClicked?.();
                    }
                    onMiddleClicked: {
                        piece.show();
                        piece.block?.middleClicked?.();
                    }
                    onWheel: delta => piece.block?.wheel?.(delta)
                }

                PullGrip {
                    layout: root.layout
                    at: piece.row.at
                    member: piece.member
                    block: piece.block
                    source: piece
                    tint: piece.tint
                    screen: root.onScreen
                }

                // The whole form, on the frame, over its piece and growing away from the strip,
                // on the ground colour, since a panel may be drawn in lines only. Its `stripEdge`
                // tells a card opened from it where to go (Frame/Rows.js stripPlacement()).
                Item {
                    id: pop

                    readonly property string stripEdge: root.fromTop ? "top" : "bottom"

                    parent: root.chrome
                    x: (root.parent?.x ?? 0) + root.x + piece.x + small.x
                    y: (root.parent?.y ?? 0) + (root.fromTop ? 0 : root.barH - height)
                    width: root.cellW
                    height: Math.max(root.barH, loader.need)
                    visible: piece.visible
                    opacity: piece.open ? 1 : 0
                    enabled: piece.open || Pull.source === piece    // a pull it began holds on to it

                    Rectangle {
                        anchors.fill: parent
                        color: Theme.role("bg")
                    }

                    BlockLoader {
                        id: loader

                        anchors.fill: parent
                        member: piece.member
                        layout: root.layout
                        tint: piece.tint
                        at: piece.row.at
                        pullSource: piece
                        onPresentChanged: refit.restart()
                        onLoaded: refit.restart()
                        onStatusChanged: {
                            if (status === Loader.Error) {
                                refit.restart();
                            }
                        }
                    }
                }
            }
        }

        // A pull's gap after the last block.
        Item {
            width: root.gapPiece === root.rows.length ? root.each : 0
            height: parent.height
        }

        // The mark's room, at the end away from the piece that fills the row.
        Item {
            width: root.markSlot
            height: parent.height
        }
    }

    // The mark, and the whole area while a pull runs, on the frame over the strip.
    StripMarker {
        parent: root.chrome
        x: (root.parent?.x ?? 0) + root.x + root.areaFrom()
        y: root.parent?.y ?? 0
        width: root.room
        height: root.barH
        markAtRight: !root.mirrored
        mark: root.markSlot > 0
        lit: Pull.marker !== "off" && Pull.active && root.takes()
        over: Pull.over === root.layout
    }

    // Deferred, as in SideStack: nothing fires on a strip that a layout switch has torn down.
    Timer {
        id: refit

        interval: 0
        onTriggered: root.recompute()
    }
}
