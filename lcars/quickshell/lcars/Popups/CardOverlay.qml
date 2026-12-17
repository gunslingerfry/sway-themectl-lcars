import Quickshell
import Quickshell.Wayland
import QtQuick
import "../Frame"
import ".."
import "../Frame/Rows.js" as Rows

// A card (Popups/PopupCard) on a full-screen transparent overlay, placed against anchorItem. Children
// go into the card's content area (contentWidth wide, cardHeight - 4 grout tall). In a conduit theme
// the card stands off its block by the length of the duct that joins the two; `hostItem` names that
// block when the anchor is something inside it, as a tray icon is. A card at the side stands clear of
// the whole sidebar row that holds the block (Frame/Rows.js span()). A card of a block on a strip
// opens below it on a top strip and above it on a bottom one, clear of its whole form, whatever
// `placement` says (`placed`).
// The whole file is the one copy of these mechanics but for Sidebar/MeterGraphPopup, which has its own. The overlay lets a click outside the
// card, or Escape, close it; the `cutout` rect (this window's coordinates) stays clickable underneath.
// Wayland has no click pass-through: the input region is the whole screen minus the cutout, so the
// click that dismisses the card is consumed and never reaches the window below.
// Keyboard focus is taken on demand only: Escape works once the card has been clicked, and typing
// into other windows is never blocked. A card that is typed into sets `takesKeys`, and then has
// every key from the moment it opens until it closes, unless it is pinned.
// The owner drives visible and reacts to dismissed(); the card closes itself after displaySeconds
// without keepOpen().
// A card is pinned by its pin button (PopupState.isPinned(kind)). While pinned it never closes by
// itself, by a click outside, or by Escape; its input region shrinks to the card (the whole screen
// again for the length of a drag), so clicks reach the windows beneath; the window moves from the
// Overlay layer to the one popups.pinned_layer names; and it can be dragged, after which place()
// leaves it where it was put. Dragged, it is one card on the desktop and may cross onto another
// screen: PopupState keeps its place (`spot`), and the overlay of its kind on each screen it lies
// on draws it there; a card shown on a screen other than its block's takes that block as anchorItem
// (PopupState.cardAnchor()). Unpinning closes it, and it opens beside its block again.
PanelWindow {
    id: root

    property string kind                 // the PopupState kind this card is, for pinning
    property Item anchorItem
    property Item hostItem
    property real hostDepth: 0           // how far inside the block's edge its ductwork lies; the duct runs on that far
    property string placement: "beside"   // "beside"/"left": right/left of the anchor, level with its top; "below"/"above": under/over it, left edges aligned
    readonly property string placed: Rows.stripPlacement(anchorItem, placement)   // where it goes from this anchor
    property rect cutout: Qt.rect(0, 0, 0, 0)
    property int cardWidth: 420
    property int cardHeight: 200
    property color bracketColor: Theme.color("orange")
    property int displaySeconds: 30
    property bool takesKeys: false
    readonly property int grout: Theme.geometry("g")
    readonly property int pillHeight: Theme.geometry("h") - grout
    readonly property int bracketWidth: card.bracketWidth
    readonly property int reach: 18      // conduit themes: the length of the duct from the block to the card's pipe
    readonly property real contentWidth: inner.width
    readonly property color cardColor: card.color
    readonly property bool pinned: PopupState.isPinned(kind)
    readonly property var spot: PopupState.spot(kind)     // where the card lies on the desktop once moved, or null
    readonly property Item cardBody: card                 // its Popups/PopupCard, for PopupState
    // `screen` as it was given, for the anchor's binding: a window's screen signals a change as the
    // window is mapped, and the anchor that maps it would be asked again in the middle of that.
    property var home: null

    default property alias content: inner.data

    signal dismissed()

    // Moves the pinned card so that its top left lies at (x, y) on the desktop, or as near as it may
    // lie (PopupState.place()). False when it is not pinned and shown here.
    function moveCard(x, y) {
        if (!pinned || !visible) {
            return false;
        }
        card.moved = true;
        card.reach = 0;
        PopupState.place(kind, card, spot?.block ?? anchorItem, screen?.name ?? "", x, y);
        return true;
    }

    // The card's box on the desktop, and the screen this overlay draws it on.
    function box() {
        return {
            "screen": screen?.name ?? "",
            "x": (screen?.x ?? 0) + card.x,
            "y": (screen?.y ?? 0) + card.y,
            "width": card.width,
            "height": card.height
        };
    }

    function keepOpen() {
        if (!pinned) {
            closeTimer.restart();
        }
    }

    // Puts the card against the anchor, kept on screen: level with the anchor's top and clear of
    // its block's edge for a card at the side, left edges aligned for one above or below. Then
    // tells the card where its block is, for the duct that joins them in a conduit theme.
    // A card that has been dragged is only kept on screen; one that PopupState places lies at its spot.
    function place() {
        if (spot !== null) {
            if (!PopupState.present(screen)) {
                return;                         // this screen has gone
            }
            card.x = spot.x - (screen?.x ?? 0);
            card.y = spot.y - (screen?.y ?? 0);
            card.reach = 0;     // a moved card has no duct to its block
            return;
        }
        if (card.moved) {
            card.keepOn();
            return;
        }
        if (!anchorItem) {
            return;
        }
        const host = Rows.span(hostItem ?? anchorItem);
        const at = anchorItem.mapToItem(null, 0, 0);
        const from = host.mapToItem(null, 0, 0);
        if (!isFinite(at.x) || !isFinite(at.y) || !isFinite(from.x)) {
            return;                             // anchor has no geometry yet; keep the last good spot
        }
        const gap = card.piped ? reach + card.standoff : grout;
        const upright = placed === "above" || placed === "below";
        const x = upright ? at.x : placed === "left" ? from.x - gap - cardWidth : from.x + host.width + gap;
        const y = placed === "above" ? from.y - gap - cardHeight : placed === "below" ? from.y + host.height + gap : at.y;
        // Kept on screen with everything it draws, its pipe and its pin's tab included.
        const all = card.bounds;
        card.x = Math.max(-all.x, Math.min(x, (screen?.width ?? width) - all.x - all.width));
        card.y = Math.max(-all.y, Math.min(y, (screen?.height ?? height) - all.y - all.height));
        // What is left between the block and the pipe once the card has been kept on screen.
        const clear = placed === "above" ? from.y - (card.y + cardHeight + card.standoff)
            : placed === "below" ? card.y - card.standoff - (from.y + host.height)
            : placed === "left" ? from.x - (card.x + cardWidth + card.standoff)
            : card.x - card.standoff - (from.x + host.width);
        card.reach = Math.max(0, clear + hostDepth);
        card.joinAt = upright ? at.x + anchorItem.width / 2 - card.x : at.y + anchorItem.height / 2 - card.y;
    }

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    // Open: the whole screen minus the cutout. Pinned: just the card, with its pipe and pin (the
    // whole screen during a drag, so a quick drag cannot outrun the region).
    mask: Region {
        readonly property bool narrow: root.pinned && !card.dragging

        x: narrow ? card.x + card.extent.x : 0
        y: narrow ? card.y + card.extent.y : 0
        width: narrow ? card.extent.width : root.width
        height: narrow ? card.extent.height : root.height

        Region {
            x: root.cutout.x
            y: root.cutout.y
            width: root.pinned ? 0 : root.cutout.width
            height: root.pinned ? 0 : root.cutout.height
            intersection: Intersection.Subtract
        }

        // The pin's tab, which stands outside the card.
        Region {
            x: card.x + card.tab.x
            y: card.y + card.tab.y
            width: card.tab.width
            height: card.tab.height
            intersection: Intersection.Combine
        }
    }
    // Whether the window has gone to its pinned layer. That follows a moment after the card is
    // both shown and pinned: a layer asked for in the same moment as the window appears is not
    // applied, and the card would stay above fullscreen windows.
    property bool lowered: false

    Timer {
        id: settle

        interval: 120
        onTriggered: {
            // A card pinned by a tug on its tab changes layer once that drag has ended:
            // the pointer is held on the window for as long as the drag runs.
            if (card.dragging && !root.lowered) {
                return;
            }
            root.lowered = root.pinned && root.visible;
        }
    }

    WlrLayershell.layer: lowered && !PopupState.pinnedOnOverlay ? WlrLayer.Top : WlrLayer.Overlay
    WlrLayershell.namespace: "lcars-card"
    WlrLayershell.keyboardFocus: !visible ? WlrKeyboardFocus.None : takesKeys && !pinned ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.OnDemand

    onVisibleChanged: {
        settle.restart();
        if (visible) {
            place();
            keepOpen();
        }
    }
    onAnchorItemChanged: place()
    onHostItemChanged: place()
    onHostDepthChanged: place()
    onPinnedChanged: {
        settle.restart();
        if (pinned) {
            closeTimer.stop();
        } else {
            card.moved = false;
            place();
            keepOpen();
        }
    }
    onPlacedChanged: place()
    onSpotChanged: {
        card.moved = spot !== null;
        placing.restart();
    }

    // Places the card as soon as its spot has changed, through a timer: a declared function cannot
    // be called on an overlay whose context is gone, as when a sidebar is laid out again.
    Timer {
        id: placing

        interval: 0
        onTriggered: root.place()
    }
    Component.onCompleted: {
        home = screen;
        PopupState.enlist(root);
    }

    // The block can move under an open card with no signal to say so: a theme switch lays the
    // sidebar out again and changes how far the card stands off, and a block above may come or
    // go. So an open card is put back against its block a few times a second.
    Timer {
        interval: 250
        repeat: true
        running: root.visible
        onTriggered: root.place()
    }
    onCardWidthChanged: {
        place();
        PopupState.keepSoon();
    }
    onCardHeightChanged: {
        place();
        PopupState.keepSoon();
    }

    Timer {
        id: closeTimer

        interval: root.displaySeconds * 1000
        onTriggered: {
            if (!root.pinned) {
                root.dismissed();
            }
        }
    }

    Item {
        id: scrim

        anchors.fill: parent
        focus: true
        Keys.onEscapePressed: {
            if (!root.pinned) {
                root.dismissed();
            }
        }

        MouseArea {
            anchors.fill: parent
            onClicked: {
                if (!root.pinned) {
                    root.dismissed();
                }
            }
        }

        PopupCard {
            id: card

            width: root.cardWidth
            height: root.cardHeight
            bracketColor: root.bracketColor
            pinned: root.pinned
            roams: true
            onDraggingChanged: {
                if (!dragging) {
                    settle.restart();
                    PopupState.release(root.kind);
                }
            }
            onPinToggled: PopupState.togglePin(root.kind)
            onRoamed: (nx, ny) => root.moveCard(nx + (root.screen?.x ?? 0), ny + (root.screen?.y ?? 0))
            pipeSide: root.placed === "left" ? "right" : root.placed === "above" ? "bottom" : root.placed === "below" ? "top" : "left"

            Item {
                id: inner

                anchors.fill: parent
            }
        }
    }
}
