pragma Singleton

import Quickshell
import QtQuick
import ".."
import "../Popups"

// The one block being pulled with the pointer, on any screen, and where it would go.
// A pull begins in a Frame/PullGrip and keeps to the window it began in, which goes on getting the
// pointer wherever it moves; `point` is where the pointer is on the desktop. Each sidebar and strip
// registers itself as an area: an Item with `layout`, `onScreen` (the screen it is on), and the
// functions takes() (whether it would take the block now), hit(x, y) (whether a point in its own
// coordinates lies on it), and placeAt(x, y) (the place the block would be put there, as Slots.move()
// counts places). `over` and `place` say which area is under the pointer and where in it; the area
// opens its gap there. Letting go over an area moves the block there (Slots.moveAt()); anywhere
// else, or after cancel(), nothing changes. A pull closes the card a block opened unless it is
// pinned; the frames close their popped strip block (Frame/Chrome.qml).
Singleton {
    id: root

    property bool active: false
    property string from: ""           // the layout the block is pulled from
    property var at: null              // where it stands there: { entry, member } (Frame/Rows.js locate())
    property var member: null          // its parsed member, with its marks
    property Item block: null          // the block as loaded, for its one line
    property Item source: null         // the item left in its old place, dimmed while the pull runs
    property color tint
    property point point: Qt.point(0, 0)
    property string over: ""
    property int place: -1
    property var areas: []
    property var pending: null         // a move let go of and not yet written
    // The `strip.marker` token: "small", "pull", or "off" (Frame/StripStack.qml); "small" for any other.
    readonly property string marker: {
        const value = Theme.lookup("strip", "marker", "small");
        return ["small", "pull", "off"].indexOf(value) >= 0 ? value : "small";
    }

    // A block whose host is rebuilt during the pull is gone, and so is the pull.
    onSourceChanged: {
        if (active && source === null) {
            reset();
        }
    }

    // Adds an area, and forgets those that are gone.
    function register(area) {
        areas = areas.filter(a => a !== area && alive(a)).concat([area]);
    }

    function alive(area) {
        try {
            return area !== null && area !== undefined && typeof area.layout === "string" && area.onScreen !== undefined;
        } catch (e) {
            return false;
        }
    }

    // Starts a pull of the block a grip holds, from `x`, `y` on the screen `screen`.
    function begin(grip, screen, x, y) {
        from = grip.layout;
        at = grip.at;
        member = grip.member;
        block = grip.block;
        source = grip.source;
        tint = grip.tint;
        active = true;
        PopupState.overlays.forEach(card => {
            if (PopupState.alive(card) && card.visible && card.pinned !== true) {
                card.dismissed();
            }
        });
        follow(screen, x, y);
    }

    // The pointer is at `x`, `y` in the window on `screen` that the pull began in.
    function follow(screen, x, y) {
        if (!active) {
            return;
        }
        point = Qt.point(x + (screen?.x ?? 0), y + (screen?.y ?? 0));
        let found = "";
        let where = -1;
        for (const area of areas) {
            if (!alive(area) || !area.takes()) {
                continue;
            }
            const s = area.onScreen;
            if (!s || point.x < s.x || point.y < s.y || point.x >= s.x + s.width || point.y >= s.y + s.height) {
                continue;
            }
            const local = area.mapFromItem(null, point.x - s.x, point.y - s.y);
            if (area.hit(local.x, local.y)) {
                found = area.layout;
                where = area.placeAt(local.x, local.y);
                break;
            }
        }
        over = found;
        place = where;
    }

    // Puts the block back where it was, and changes nothing.
    function cancel() {
        letting.stop();
        reset();
    }

    // The pointer has let go, unless what ended the drag was another button pressed, which a grip
    // learns of only after this (cancel()).
    function letGo() {
        letting.restart();
    }

    // Lets go: the block moves to the place under the pointer, if any.
    function finish() {
        if (!active) {
            return;
        }
        if (over !== "") {
            pending = { "from": from, "at": at, "to": over, "place": place };
            write.restart();
        }
        reset();
    }

    function reset() {
        active = false;
        over = "";
        place = -1;
        source = null;
        block = null;
        member = null;
    }

    // letGo()'s moment of grace.
    property Timer letting: Timer {
        interval: 0
        onTriggered: root.finish()
    }

    // The move is written a moment after the pointer is let go, once the grip that let go is no
    // longer handling the release, since the write rebuilds the hosts and their blocks.
    property Timer write: Timer {
        interval: 0
        onTriggered: {
            const move = root.pending;
            root.pending = null;
            if (move) {
                const why = Slots.moveAt(move.from, move.at, move.to, move.place);
                if (why !== "") {
                    console.warn("Pull: " + why);
                }
            }
        }
    }
}
