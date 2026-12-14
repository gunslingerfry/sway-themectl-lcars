import QtQuick
import QtQuick.Shapes
import Quickshell
import ".."

// Hairline theme: the body of a popup card, the ground colour at 92% with the panel outline and
// a bright bracket at each corner, in `bracketColor`. Down the left, where the base draws its
// bracket, runs a ticked rail; it is the drag handle. The pin sits on a small outlined square
// on the top edge at the far end, solid while the card is pinned.
// Keeps the members of lcars/Popups/PopupCard.qml and its content area: 4 grout less than the
// card each way and `bracketWidth` less across, starting after the rail. The pipe members
// (pipeSide, reach, joinAt, piped, hang, bore, across, far, standoff, tone, pipeX, pipeY,
// pipeLength, reachLeft, reachTop) keep the base's values for a theme without conduit, and
// nothing is drawn for them. A click on the pin emits pinToggled(); while `pinned`, the rail and
// the pin drag the card about its parent, kept wholly on it or, while `roams`, where its owner lets
// it lie; `moved` then stays true until the owner clears it. `extent` and `tab` are as in the base.
// `bounds`, which the owners keep on the screen, also takes in room on every side (a sidebar's
// width and a grout across, a bar's height and two grout up and down, clear of the corners' arcs),
// so that a card put against its block, or dragged, stays clear of the frame's panels and bars;
// clearance() gives that room for any screen, for a card that crosses between screens.
Item {
    id: root

    property color bracketColor: Theme.color("orange")
    property string pipeSide: "left"     // left, right, top, or bottom
    property real reach: 0
    property real joinAt: 0
    property bool pinned: false
    property bool moved: false           // the card has been dragged; the owner then leaves its place alone
    property bool dragging: false
    property bool roams: false           // the owner keeps a dragged card's place, across screens: see moveTo()
    property bool calm: false            // as in the base; nothing here moves or starts the frame's machinery, so it changes nothing
    readonly property bool piped: Theme.conduit
    readonly property int grout: Theme.geometry("g")
    readonly property int bracketWidth: 20
    readonly property int hang: 12
    readonly property int bore: 12
    readonly property bool across: pipeSide === "top" || pipeSide === "bottom"
    readonly property bool far: pipeSide === "right" || pipeSide === "bottom"
    readonly property int standoff: !piped ? 0 : across ? hang + bracketWidth : hang
    readonly property color tone: Theme.role("frame_primary")
    // The ground a card body fades its scrolled edges into: opaque, though the face lets a little through.
    readonly property color color: Theme.role("bg")
    readonly property real pipeX: across ? face.x : far ? face.x + face.width + hang : face.x - hang - bracketWidth
    readonly property real pipeY: !across ? 0 : far ? height + hang : -hang - bracketWidth
    readonly property real pipeLength: across ? face.width : height
    readonly property real reachLeft: !piped ? 0 : across ? -bracketWidth : pipeSide === "left" ? standoff : 0
    readonly property real reachTop: piped && pipeSide === "top" ? standoff : 0
    readonly property rect extent: Qt.rect(-reachLeft, -reachTop,
        reachLeft + width + (piped && pipeSide === "right" ? standoff : 0),
        reachTop + height + (piped && pipeSide === "bottom" ? standoff : 0))
    // The pin's square stands on the face's top edge at its far end.
    readonly property int tabWidth: 22
    readonly property int tabHeight: 22
    readonly property bool tabBelow: piped && pipeSide === "top"
    readonly property rect tab: Qt.rect(face.x + face.width - tabWidth - 10, tabBelow ? height - 1 : 1 - tabHeight, tabWidth, tabHeight)
    // The edge of this screen that holds the sidebar, for a card to stand clear of: the outer edge of
    // the leftmost and of the rightmost screen (a lone screen's is its left). A screen between two
    // others has none, and no screen has one on its inner edge.
    readonly property string sideEdge: {
        const here = QsWindow.window?.screen ?? null;
        const xs = Quickshell.screens.map(s => s.x);
        if (!here || here.x === Math.min(...xs)) {
            return "left";
        }
        return here.x === Math.max(...xs) ? "right" : "";
    }
    readonly property int clearLeft: sideEdge === "left" ? Theme.geometry("W") + grout : grout
    readonly property int clearRight: sideEdge === "right" ? Theme.geometry("W") + grout : grout
    readonly property int clearY: Theme.geometry("h") + 2 * grout
    readonly property rect bounds: Qt.rect(extent.x - clearLeft, extent.y - (tabBelow ? 0 : tabHeight - 1) - clearY,
        extent.width + clearLeft + clearRight, extent.height + tabHeight - 1 + 2 * clearY)

    signal pinToggled()
    signal roamed(real nx, real ny)      // a drag asks for (nx, ny) in the parent's coordinates, while `roams`

    // Puts the card back wholly on its parent.
    function keepOn() {
        if (!parent) {
            return;
        }
        x = Math.max(-bounds.x, Math.min(x, parent.width - bounds.x - bounds.width));
        y = Math.max(-bounds.y, Math.min(y, parent.height - bounds.y - bounds.height));
    }

    // Drags the card to (nx, ny), kept on the parent, and marks it moved. While `roams` it emits
    // roamed() instead, and the owner places it.
    function moveTo(nx, ny) {
        if (roams) {
            reach = 0;
            moved = true;
            roamed(nx, ny);
            return;
        }
        x = nx;
        y = ny;
        reach = 0;
        moved = true;
        keepOn();
    }

    // The edge of screen `here` that holds the sidebar, by the rule of `sideEdge`, which keeps its
    // own copy: a binding that calls a function of its item warns while the item is torn down.
    function sideOf(here) {
        const xs = Quickshell.screens.map(s => s.x);
        if (!here || here.x === Math.min(...xs)) {
            return "left";
        }
        return here.x === Math.max(...xs) ? "right" : "";
    }

    // The room the card keeps from each edge of screen `s` once moved, as { left, right, top, bottom }:
    // what `bounds` keeps on that screen (Popups/Desktop.js lets it cross a seam between screens side by side).
    function clearance(s) {
        const edge = sideOf(s);
        return {
            "left": edge === "left" ? Theme.geometry("W") + grout : grout,
            "right": edge === "right" ? Theme.geometry("W") + grout : grout,
            "top": clearY,
            "bottom": clearY
        };
    }

    // A drag ends with its pin, whatever became of the pointer: the owner's input region is the
    // whole screen for as long as `dragging` holds.
    onPinnedChanged: {
        if (!pinned) {
            dragging = false;
        }
    }
    onVisibleChanged: {
        if (!visible) {
            dragging = false;
        }
    }

    // A press-and-move area that drags the card while it is pinned; a press that never moves is a click.
    // With `pins` set, a tug on it also pins a free card first, and takes the card along.
    component Grip: MouseArea {
        required property var card       // the card this area moves
        property bool pins: false
        property bool tugged: false      // the press has moved past the click slop
        property point start             // the press, in the card's parent
        property point origin            // the card's place at the press

        onPressed: mouse => {
            tugged = false;
            start = mapToItem(card.parent, mouse.x, mouse.y);
            origin = Qt.point(card.x, card.y);
        }
        onPositionChanged: mouse => {
            if (!pressed || !card.parent || !(card.pinned || pins)) {
                return;
            }
            const at = mapToItem(card.parent, mouse.x, mouse.y);
            if (!tugged && Math.hypot(at.x - start.x, at.y - start.y) < 4) {
                return;
            }
            tugged = true;
            if (!card.pinned) {
                card.pinToggled();
                if (!card.pinned) {     // the owner did not pin it
                    return;
                }
            }
            card.dragging = true;
            card.moveTo(origin.x + at.x - start.x, origin.y + at.y - start.y);
        }
        onReleased: card.dragging = false
        onCanceled: card.dragging = false
    }

    default property alias content: inner.data

    Rectangle {
        id: face

        readonly property int arm: Math.max(2, Math.min(Theme.lookup("hairline", "bracket", 12), Math.floor(width / 2), Math.floor(height / 2)))

        width: root.width
        height: root.height
        color: Qt.alpha(Theme.role("bg"), 0.92)
        border.width: Theme.lookup("hairline", "line", 1)
        border.color: Qt.alpha(root.bracketColor, Theme.lookup("hairline", "outline", 0.6))

        // A click on the card is not a click outside it.
        MouseArea {
            anchors.fill: parent
        }

        Repeater {
            model: 4

            Item {
                required property int index
                readonly property bool atRight: index % 2 === 1
                readonly property bool atBottom: index > 1

                Rectangle {
                    x: parent.atRight ? face.width - width : 0
                    y: parent.atBottom ? face.height - height : 0
                    width: face.arm
                    height: 2
                    color: root.bracketColor
                }

                Rectangle {
                    x: parent.atRight ? face.width - width : 0
                    y: parent.atBottom ? face.height - height : 0
                    width: 2
                    height: face.arm
                    color: root.bracketColor
                }
            }
        }

        // The rail: a hairline down the bracket's strip with a tick every 8 px, longer every
        // fourth, between the corner brackets.
        Shape {
            id: rail

            readonly property real lineX: Math.round(root.bracketWidth * 0.6) + 0.5
            readonly property real railTop: face.arm + 6
            readonly property real railBottom: face.height - face.arm - 6

            anchors.fill: parent
            preferredRendererType: Shape.CurveRenderer

            ShapePath {
                fillColor: "transparent"
                strokeColor: Qt.alpha(root.bracketColor, Theme.lookup("hairline", "track", 0.24))
                strokeWidth: 1
                capStyle: ShapePath.FlatCap

                PathMultiline {
                    paths: {
                        const out = [[Qt.point(rail.lineX, rail.railTop), Qt.point(rail.lineX, rail.railBottom)]];
                        for (let y = rail.railTop + 4, i = 0; y < rail.railBottom - 3; y += 8, i++) {
                            const length = i % 4 === 0 ? 7 : 4;
                            out.push([Qt.point(rail.lineX - length, Math.round(y) + 0.5), Qt.point(rail.lineX, Math.round(y) + 0.5)]);
                        }
                        return out;
                    }
                }
            }
        }
    }

    // Drag handle on the rail's strip.
    Grip {
        card: root
        width: root.bracketWidth
        height: root.height
    }

    // The pin, on a square of its own that stands on the card's edge: outlined in the card's
    // colour while the card is free, solid in the lit colour while it is pinned. A click toggles
    // the pin; held and moved, the square drags the card as the rail does, pinning it first.
    Grip {
        id: pin

        card: root
        pins: true
        x: root.tab.x
        y: root.tab.y
        width: root.tab.width
        height: root.tab.height
        hoverEnabled: true
        onClicked: {
            if (!tugged) {
                root.pinToggled();
            }
        }

        Rectangle {
            readonly property color shade: root.pinned || pin.containsMouse ? Theme.role("active") : root.bracketColor

            anchors.fill: parent
            color: root.pinned ? shade : Theme.role("bg")
            border.width: 1
            border.color: shade

            Text {
                anchors.centerIn: parent
                text: ""
                color: root.pinned ? Theme.role("text_on_color") : parent.shade
                rotation: root.pinned ? 0 : 45      // a free pin lies on its side
                font.family: Theme.nerdFamily
                font.pixelSize: 13
            }
        }
    }

    Item {
        id: inner

        x: face.x + root.bracketWidth + 2 * root.grout
        y: 2 * root.grout
        width: root.width - root.bracketWidth - 4 * root.grout
        height: root.height - 4 * root.grout
    }
}
