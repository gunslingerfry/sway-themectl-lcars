import QtQuick
import QtQuick.Layouts
import Quickshell
import ".."
import "Blocks.js" as Blocks
import "Rows.js" as Rows

// The sidebar column of one layout: the modules Slots lists for it, in order, one grout apart,
// coloured by visible slot (and by the slow walk of that order, where a theme turns it on). Optional entries drop out lowest-priority-last when the column cannot
// also keep `cascadeMinRows` of the filling module. A dropped module stays in the layout at zero
// height with its width intact, so the measurements the decision reads never depend on it. It is
// hidden, so whatever it polls only while visible stops. A module that cannot work here says so
// with its `available` property (Frame/Block.qml), and the column leaves it out.
// A name the catalog lacks is a block of the user's own, a file in Modules/ that an overlay lays
// over the theme (Frame/Blocks.js). One whose file is missing or does not load is left out.
// An entry may be a row of blocks side by side (Frame/Rows.js): the blocks shown share the width,
// one grout apart, and take the height of the tallest. The fit takes the row as one unit, and its
// blocks take the next colours in order. A conduit theme stacks a row's blocks at full width, as if
// they were listed one after the other.
// An entry marked "~" leaves its block out, as one not available, while its block is quiet
// (Frame/BlockLoader.qml).
// A block can be pulled off the column (Frame/PullGrip.qml), and the column is an area every pull
// may end in (Frame/Pull.qml): while one runs it is outlined (Frame/StripMarker.qml, unless the
// `strip.marker` token is "off"), and over it a gap one bar high opens where the block would go,
// between rows, never in one.
Item {
    id: root

    required property string layout
    readonly property int grout: Theme.geometry("g")
    readonly property int cascadeMinRows: 8
    readonly property int cascadeLeastRows: 5    // an optional filling module shows only with room for this many
    readonly property int cascadeRowHeight: 22   // ReadoutList.rowHeight
    // Each row: { key, members, at, blocks }, with its key (Rows.rowKeys()), where each member stands
    // in the list ({ entry, member }), and each member's block's key (Rows.blockKeys()). A row is
    // only a place: its blocks are made apart from it, so that a block whose key stays keeps its item
    // as it is when the list changes, whatever row it lands in, its marks included.
    readonly property var rows: {
        const out = [];
        Slots.entries(layout).forEach((entry, e) => {
            const members = [];
            const at = [];
            entry.members.forEach((member, m) => {
                if (Blocks.describe(member.name)) {
                    members.push(member);
                    at.push({ "entry": e, "member": m });
                } else {
                    console.warn("SideStack: '" + member.name + "' in " + layout + " is not a block's name");
                }
            });
            if (members.length > 1 && stacked) {
                members.forEach((member, i) => out.push({ "members": [member], "at": [at[i]] }));
            } else if (members.length > 0) {
                out.push({ "members": members, "at": at });
            }
        });
        const keys = Rows.rowKeys(out.map(row => row.members));
        const blockKeys = Rows.blockKeys(out.map(row => row.members));
        out.forEach((row, r) => {
            row.key = keys[r];
            row.blocks = blockKeys[r];
        });
        return out;
    }
    // Each block of the rows, in reading order: { key, member, at, row, place }, its key, its member,
    // where it stands in the list, its row's key, and its place in that row.
    readonly property var blocks: {
        const out = [];
        rows.forEach(row => row.blocks.forEach((key, i) => out.push({
            "key": key,
            "member": row.members[i],
            "at": row.at[i],
            "row": row.key,
            "place": i
        })));
        return out;
    }
    readonly property var onScreen: QsWindow.window?.screen ?? null
    readonly property int gapH: Theme.geometry("h") + grout
    // The row before which a pull's gap opens, rows.length for after the last, or -1 for none.
    readonly property int gapRow: Pull.over === layout ? Rows.gapAt(rows.map(row => row.at[0].entry), Pull.place) : -1
    property var shown: ({})    // per row's key, the fit's verdict
    property var slotOf: ({})   // per row's key, each block's visible index for the colour rotation, -1 when off
    // Whether a row's blocks stand one above the other: Theme.conduit, followed one turn of the event
    // loop late, so that the blocks a switch destroys have finished placing themselves.
    property bool stacked: Theme.conduit

    onHeightChanged: schedule()
    onRowsChanged: schedule()

    Connections {
        target: Theme

        function onConduitChanged() {
            restack.restart();
        }
    }

    // Every sidebar takes a pull.
    function takes() {
        return Pull.member !== null;
    }

    function hit(x, y) {
        return x >= 0 && y >= 0 && x < width && y < height;
    }

    // The place a block let go of at `y` would take: before the first row shown whose middle lies
    // below it, as the rows would stand with no gap.
    function placeAt(x, y) {
        const shown = [];
        for (let r = 0; r < rows.length; r++) {
            const slot = slotFor(rows[r].key);
            if (!slot || !slot.on || slot.height <= slot.gap) {
                continue;
            }
            const from = slot.y + slot.gap - (gapRow >= 0 && r >= gapRow ? gapH : 0);
            shown.push({ "entry": rows[r].at[0].entry, "from": from, "to": from + slot.height - slot.gap });
        }
        return Rows.placeAt(shown, y, Slots.entries(layout).length);
    }

    // The item of the block whose key is `key` (its `loader` the block), or null.
    function cellFor(key) {
        for (let b = 0; b < blockRepeater.count; b++) {
            const cell = blockRepeater.itemAt(b);
            if (cell && cell.modelData === key) {
                return cell;
            }
        }
        return null;
    }

    // The item of the row whose key is `key`, or null.
    function slotFor(key) {
        for (let r = 0; r < repeater.count; r++) {
            const slot = repeater.itemAt(r);
            if (slot && slot.modelData === key) {
                return slot;
            }
        }
        return null;
    }

    Component.onCompleted: {
        stacked = Theme.conduit;      // from here on, set by `restack`
        Pull.register(root);
    }

    // Deferred through a child timer rather than Qt.callLater, so nothing fires on a stack that a
    // layout switch has already torn down. Delegates poke the timer directly rather than calling
    // this, since a declared function cannot be invoked on an object whose context is gone.
    function schedule() {
        refit.restart();
    }

    // Mandatory rows first, then optional ones in list order while they fit beside the filling
    // module's reserve. A filling module marked optional gives way first: it reserves nothing,
    // takes whatever height is left over, and goes when that is under `cascadeLeastRows`
    // (Rows.fit()). Publishes the verdicts and a report for `slots fit`.
    function recompute() {
        const units = rows.map(row => {
            return {
                "members": row.members.map((member, m) => {
                    const cell = cellFor(row.blocks[m])?.loader ?? null;
                    return {
                        "need": cell ? cell.need : 0,
                        "hidden": member.hidden,
                        "optional": member.optional,
                        "present": cell ? cell.present : true,
                        "quiet": cell ? cell.hushed : false,
                        "fills": Blocks.describe(member.name).fills === true
                    };
                })
            };
        });
        const verdict = Rows.fit(units, height, grout, cascadeMinRows * cascadeRowHeight, cascadeLeastRows * cascadeRowHeight);
        const shownOf = {};
        const slotsOf = {};
        rows.forEach((row, r) => {
            shownOf[row.key] = verdict.shown[r];
            slotsOf[row.key] = verdict.slotOf[r];
        });
        shown = shownOf;
        slotOf = slotsOf;
        // A block as before; a row as its blocks joined by "+", with each of them below it.
        // A block marked "~" also says whether it is hidden for being quiet.
        const describeMember = (member, unit, on) => Object.assign({
            "name": member.name + (member.arg ? ":" + member.arg : ""),
            "need": unit.need,
            "shown": on,
            "hidden": member.hidden,
            "optional": member.optional
        }, member.hush ? { "quiet": unit.quiet } : {});
        Slots.report(layout, {
            "height": height,
            "reserve": verdict.reserve,
            "used": verdict.used,
            "modules": rows.map((row, r) => {
                if (row.members.length === 1) {
                    return describeMember(row.members[0], units[r].members[0], verdict.shown[r]);
                }
                return {
                    "name": row.members.map(member => member.name + (member.arg ? ":" + member.arg : "")).join("+"),
                    "need": verdict.needs[r],
                    "shown": verdict.shown[r],
                    "optional": row.members.every(member => member.hidden || member.optional),
                    "members": row.members.map((member, m) => describeMember(member, units[r].members[m], verdict.slotOf[r][m] >= 0))
                };
            })
        });
    }

    ColumnLayout {
        id: column

        anchors.fill: parent
        spacing: 0

        Repeater {
            id: repeater

            model: ScriptModel {
                values: root.rows.map(row => row.key)
            }

            // A row's place: as tall as its tallest block shown, or all the height left when one of
            // them fills. Its blocks stand over it (`cells`).
            delegate: Item {
                id: slot

                required property int index
                required property string modelData      // its row's key
                // Its row of `rows`, or the last it had while it is on its way out.
                readonly property var found: root.rows.find(row => row.key === modelData) ?? null
                property var kept: null
                readonly property var row: found ?? kept
                readonly property var slots: root.slotOf[modelData] ?? null
                readonly property bool on: root.shown[modelData] ?? row.members.some(member => !member.hidden)
                readonly property bool first: slots !== null && slots.indexOf(0) >= 0
                // Per block, whether it shows: the fit's verdict, or until there is one, not hidden.
                readonly property var showing: row.members.map((member, m) => slots !== null ? slots[m] >= 0 : !member.hidden)
                readonly property var spans: Rows.split(width, root.grout, showing)
                readonly property bool fills: row.members.some((member, m) => showing[m] && Blocks.describe(member.name).fills === true)
                readonly property real need: {
                    const kids = cells.children;
                    let most = 0;
                    for (let i = 0; i < kids.length; i++) {
                        if (kids[i].slot === slot && kids[i].showing) {
                            most = Math.max(most, kids[i].loader.need);
                        }
                    }
                    return most;
                }
                readonly property int lead: first ? 0 : root.grout
                readonly property int gap: root.gapRow === index ? root.gapH : 0

                Layout.fillWidth: true
                Layout.fillHeight: fills && on
                Layout.preferredHeight: (on ? need + lead : 0) + gap
                Layout.minimumHeight: fills ? 0 : Layout.preferredHeight
                onFoundChanged: {
                    if (found !== null) {
                        kept = found;
                    }
                }
                Component.onCompleted: kept = found
            }
        }

        // A pull's gap after the last row.
        Item {
            Layout.fillWidth: true
            Layout.preferredHeight: root.gapRow === root.rows.length ? root.gapH : 0
        }
    }

    // The blocks, each over the place of its row.
    Item {
        id: cells

        anchors.fill: parent

        Repeater {
            id: blockRepeater

            model: ScriptModel {
                values: root.blocks.map(block => block.key)
            }

            // As large as its row's place, the span a card from any block in it stands clear of
            // (Rows.span), with the block in its share of it.
            delegate: Item {
                id: cell

                required property string modelData      // its block's key
                // Its block of `blocks`, or the last it had while it is on its way out.
                readonly property var found: root.blocks.find(block => block.key === modelData) ?? null
                property var kept: null
                readonly property var block: found ?? kept
                // Its row's place, or null while there is none.
                readonly property Item slot: {
                    const kids = column.children;
                    for (let i = 0; i < kids.length; i++) {
                        if (kids[i].modelData === block.row) {
                            return kids[i];
                        }
                    }
                    return null;
                }
                readonly property int place: block.place      // its index in its row
                readonly property bool sidebarRow: true
                readonly property bool showing: slot !== null && slot.showing[place] === true
                property alias loader: loader

                x: 0
                y: slot ? slot.y : 0
                width: root.width
                height: slot ? slot.height : 0
                onFoundChanged: {
                    if (found !== null) {
                        kept = found;
                    }
                }
                Component.onCompleted: kept = found

                BlockLoader {
                    id: loader

                    // Shown, as tall as its row; not shown, as tall as it is, as a dropped block always was.
                    readonly property bool stretched: cell.showing ? cell.slot.fills : meta.fills === true
                    readonly property var span: cell.slot ? cell.slot.spans[cell.place] ?? null : null

                    member: cell.block.member
                    layout: root.layout
                    at: cell.block.at
                    tint: Surge.sideColor(Math.max(0, cell.slot ? (cell.slot.slots ?? [])[cell.place] ?? cell.slot.index : 0))
                    x: span ? span.x : 0
                    y: cell.slot ? cell.slot.lead + cell.slot.gap : 0
                    width: span ? span.width : cell.width
                    height: stretched ? Math.max(0, cell.height - y) : cell.showing ? cell.slot.need : need
                    visible: cell.showing
                    clip: cell.slot !== null && cell.slot.row.members.length > 1 && width < cell.width   // a block beside another keeps to its own rectangle
                    onNeedChanged: refit.restart()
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

    StripMarker {
        anchors.fill: parent
        lit: Pull.marker !== "off" && Pull.active
        over: Pull.over === root.layout
    }

    Timer {
        id: refit

        interval: 0
        onTriggered: root.recompute()
    }

    Timer {
        id: restack

        interval: 0
        onTriggered: root.stacked = Theme.conduit
    }
}
