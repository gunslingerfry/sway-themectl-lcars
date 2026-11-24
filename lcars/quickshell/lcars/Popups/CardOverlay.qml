import Quickshell
import Quickshell.Wayland
import QtQuick
import "../Frame"
import ".."

// A card (Popups/PopupCard) on a full-screen transparent overlay, placed against anchorItem. Children
// go into the card's content area (contentWidth wide, cardHeight - 4 grout tall). In a conduit theme
// the card stands off its block by the length of the duct that joins the two; `hostItem` names that
// block when the anchor is something inside it, as a tray icon is.
// The whole file is the one copy of these mechanics but for Sidebar/MeterGraphPopup, which has its own. The overlay lets a click outside the
// card, or Escape, close it; the `cutout` rect (this window's coordinates) stays clickable underneath.
// Wayland has no click pass-through: the input region is the whole screen minus the cutout, so the
// click that dismisses the card is consumed and never reaches the window below.
// Keyboard focus is taken on demand only: Escape works once the card has been clicked, and typing
// into other windows is never blocked. A card that is typed into sets `takesKeys`, and then has
// every key from the moment it opens until it closes.
// The owner drives visible and reacts to dismissed(); the card closes itself after displaySeconds
// without keepOpen().
PanelWindow {
    id: root

    property Item anchorItem
    property Item hostItem
    property real hostDepth: 0           // how far inside the block's edge its ductwork lies; the duct runs on that far
    property string placement: "beside"   // "beside"/"left": right/left of the anchor, level with its top; "below"/"above": under/over it, left edges aligned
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

    default property alias content: inner.data

    signal dismissed()

    function keepOpen() {
        closeTimer.restart();
    }

    // Puts the card against the anchor, kept on screen: level with the anchor's top and clear of
    // its block's edge for a card at the side, left edges aligned for one above or below. Then
    // tells the card where its block is, for the duct that joins them in a conduit theme.
    function place() {
        if (!anchorItem) {
            return;
        }
        const host = hostItem ?? anchorItem;
        const at = anchorItem.mapToItem(null, 0, 0);
        const from = host.mapToItem(null, 0, 0);
        if (!isFinite(at.x) || !isFinite(at.y) || !isFinite(from.x)) {
            return;                             // anchor has no geometry yet; keep the last good spot
        }
        const gap = card.piped ? reach + card.standoff : grout;
        const upright = placement === "above" || placement === "below";
        const x = upright ? at.x : placement === "left" ? from.x - gap - cardWidth : from.x + host.width + gap;
        const y = placement === "above" ? at.y - gap - cardHeight : placement === "below" ? at.y + anchorItem.height + gap : at.y;
        card.x = Math.max(0, Math.min(x, (screen?.width ?? width) - cardWidth));
        card.y = Math.max(0, Math.min(y, (screen?.height ?? height) - cardHeight));
        // What is left between the block and the pipe once the card has been kept on screen.
        const clear = placement === "above" ? at.y - (card.y + cardHeight + card.standoff)
            : placement === "below" ? card.y - card.standoff - (at.y + anchorItem.height)
            : placement === "left" ? from.x - (card.x + cardWidth + card.standoff)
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
    mask: Region {
        item: scrim

        Region {
            x: root.cutout.x
            y: root.cutout.y
            width: root.cutout.width
            height: root.cutout.height
            intersection: Intersection.Subtract
        }
    }
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "lcars-popup"
    WlrLayershell.keyboardFocus: !visible ? WlrKeyboardFocus.None : takesKeys ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.OnDemand

    onVisibleChanged: {
        if (visible) {
            place();
            keepOpen();
        }
    }
    onAnchorItemChanged: place()
    onHostItemChanged: place()
    onHostDepthChanged: place()
    onPlacementChanged: place()

    // The block can move under an open card with no signal to say so: a theme switch lays the
    // sidebar out again and changes how far the card stands off, and a block above may come or
    // go. So an open card is put back against its block a few times a second.
    Timer {
        interval: 250
        repeat: true
        running: root.visible
        onTriggered: root.place()
    }
    onCardWidthChanged: place()
    onCardHeightChanged: place()

    Timer {
        id: closeTimer

        interval: root.displaySeconds * 1000
        onTriggered: root.dismissed()
    }

    Item {
        id: scrim

        anchors.fill: parent
        focus: true
        Keys.onEscapePressed: root.dismissed()

        MouseArea {
            anchors.fill: parent
            onClicked: root.dismissed()
        }

        PopupCard {
            id: card

            width: root.cardWidth
            height: root.cardHeight
            bracketColor: root.bracketColor
            pipeSide: root.placement === "left" ? "right" : root.placement === "above" ? "bottom" : root.placement === "below" ? "top" : "left"

            Item {
                id: inner

                anchors.fill: parent
            }
        }
    }
}
