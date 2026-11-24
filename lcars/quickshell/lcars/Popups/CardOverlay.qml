import Quickshell
import Quickshell.Wayland
import QtQuick
import "../Frame"
import ".."

// A card on a full-screen transparent overlay, placed against anchorItem. Children go into the card's
// content area (contentWidth wide, cardHeight - 4 grout tall). The overlay lets a click outside the
// card, or Escape, close it; the `cutout` rect (this window's coordinates) stays clickable underneath.
// Wayland has no click pass-through: the input region is the whole screen minus the cutout, so the
// click that dismisses the card is consumed and never reaches the window below.
// Keyboard focus is taken on demand only: Escape works once the card has been clicked, and typing
// into other windows is never blocked. A card that is typed into sets `takesKeys`, and then has
// every key from the moment it opens until it closes.
// The owner drives visible and reacts to dismissed(); the card closes itself after displaySeconds
// without keepOpen().
// Same mechanics as Sidebar/MeterGraphPopup, which keeps its own copy.
PanelWindow {
    id: root

    property Item anchorItem
    property string placement: "beside"   // "beside"/"left": right/left of the anchor, level with its top; "below"/"above": under/over it, left edges aligned
    property rect cutout: Qt.rect(0, 0, 0, 0)
    property int cardWidth: 420
    property int cardHeight: 200
    property color bracketColor: Theme.color("orange")
    property int displaySeconds: 30
    property bool takesKeys: false
    readonly property int grout: Theme.geometry("g")
    readonly property int pillHeight: Theme.geometry("h") - grout
    readonly property int bracketWidth: 20
    readonly property real contentWidth: inner.width
    readonly property alias cardColor: card.color

    default property alias content: inner.data

    signal dismissed()

    function keepOpen() {
        closeTimer.restart();
    }

    // Puts the card against the anchor, kept on screen.
    function place() {
        if (!anchorItem) {
            return;
        }
        const below = placement === "below";
        const above = placement === "above";
        const left = placement === "left";
        const origin = above
            ? anchorItem.mapToItem(null, 0, -grout - cardHeight)
            : anchorItem.mapToItem(null, left ? -grout - cardWidth : below ? 0 : anchorItem.width + grout, below ? anchorItem.height + grout : 0);
        if (!isFinite(origin.x) || !isFinite(origin.y)) {
            return;                             // anchor has no geometry yet; keep the last good spot
        }
        card.x = Math.max(0, Math.min(origin.x, (screen?.width ?? width) - cardWidth));
        card.y = Math.max(0, Math.min(origin.y, (screen?.height ?? height) - cardHeight));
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

        Rectangle {
            id: card

            width: root.cardWidth
            height: root.cardHeight
            // Conduit themes: a large bare screen, dark and outlined, hung on a length of duct.
            color: Theme.conduit ? Qt.rgba(Theme.role("frame_primary").r * 0.08, Theme.role("frame_primary").g * 0.08, Theme.role("frame_primary").b * 0.08, 1) : Theme.color("black")
            border.width: Theme.conduit ? Theme.geometry("border") : 0
            border.color: Theme.role("frame_primary")

            MouseArea {
                anchors.fill: parent
            }

            Rectangle {
                visible: !Theme.conduit
                width: root.bracketWidth
                height: parent.height
                color: root.bracketColor
                topLeftRadius: width / 2
                bottomLeftRadius: width / 2
            }

            Conduit {
                visible: Theme.conduit
                x: 2
                y: 2
                width: root.bracketWidth
                height: parent.height - 4
                vertical: true
            }

            Item {
                id: inner

                anchors {
                    fill: parent
                    leftMargin: root.bracketWidth + 2 * root.grout
                    margins: 2 * root.grout
                }
            }
        }
    }
}
