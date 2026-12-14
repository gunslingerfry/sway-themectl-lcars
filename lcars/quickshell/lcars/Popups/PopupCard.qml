import QtQuick
import "../Frame"
import ".."

// The body of a popup card. Children go into its content area, which has the same size in every
// theme: 4 grout less than the card each way, and `bracketWidth` less across.
//
// Plain themes: a black card with a coloured bracket down its left side.
//
// Conduit themes: a bare screen, dark and outlined, hung by flex ducts on a length of pipe that
// stands outside it on `pipeSide`, the side the block that opened it is on. One more duct, `reach`
// px long, runs from the pipe to that block, level with `joinAt`, which is measured along the pipe
// in this item's coordinates (y for a pipe at the left or right, x for one at the top or bottom).
// The pipe reaches past this item's box, and the duct to the block lies wholly outside it:
// `standoff` is how far the pipe's outer edge stands from the box, for the owner to leave room.
// A click on the pipe or on the ducts between it and the screen counts as a click on the card.
//
// A pin button sits at the top of the bracket, or at the start of the pipe; a click on it emits
// pinToggled(). While `pinned`, the bracket, the pipe, and the pin button drag the card about its
// parent, kept wholly on it with its pipe, or, while `roams`, where its owner lets it lie, which may
// be past the parent's edge; `moved` then stays true until the owner clears it.
// `extent` is everything the card draws but its pin's tab, in its own coordinates; `tab` is the tab and
// `bounds` the two together. `dragging` is true while a drag runs.
// While `calm`, the pipe is a still one in the theme's metal and tone, and the card makes none of the
// frame's moving parts (no Conduit, no FlexDuct), so it starts none of the frame's singletons beyond Theme.
Item {
    id: root

    property color bracketColor: Theme.color("orange")
    property string pipeSide: "left"     // left, right, top, or bottom
    property real reach: 0               // under 3 px draws no duct to the block
    property real joinAt: 0
    property bool pinned: false
    property bool moved: false           // the card has been dragged; the owner then leaves its place alone
    property bool dragging: false
    property bool roams: false           // the owner keeps a dragged card's place, across screens: see moveTo()
    property bool calm: false            // for a card outside the frame: see above
    readonly property bool piped: Theme.conduit
    readonly property int grout: Theme.geometry("g")
    readonly property int bracketWidth: 20
    readonly property int hang: 12       // gap between the pipe and the screen, bridged by flex ducts
    readonly property int bore: 12       // thickness of the duct to the block
    readonly property bool across: pipeSide === "top" || pipeSide === "bottom"    // the pipe lies along the top or bottom edge
    readonly property bool far: pipeSide === "right" || pipeSide === "bottom"     // the pipe is past the screen's far edge
    readonly property int standoff: !piped ? 0 : across ? hang + bracketWidth : hang
    readonly property color tone: Theme.role("frame_primary")
    readonly property color color: face.color
    readonly property real pipeX: across ? face.x : far ? face.x + face.width + hang : face.x - hang - bracketWidth
    readonly property real pipeY: !across ? 0 : far ? height + hang : -hang - bracketWidth
    readonly property real pipeLength: across ? face.width : height
    // How far left of the card's own x its drawing reaches. With the pipe along the top or the
    // bottom the face starts a bracket's width in, so the drawing begins that far to the right.
    readonly property real reachLeft: !piped ? 0 : across ? -bracketWidth : pipeSide === "left" ? standoff : 0
    readonly property real reachTop: piped && pipeSide === "top" ? standoff : 0
    readonly property rect extent: Qt.rect(-reachLeft, -reachTop,
        reachLeft + width + (piped && pipeSide === "right" ? standoff : 0),
        reachTop + height + (piped && pipeSide === "bottom" ? standoff : 0))
    // The pin's tab stands on the face's top edge at its far end, or on the bottom edge when
    // the pipe has the top. `tab` is its place in the card's coordinates; it lies outside
    // `extent`, and `bounds` is the two together, which is what must stay on the screen.
    readonly property int tabWidth: 34
    readonly property int tabHeight: 24
    readonly property bool tabBelow: piped && pipeSide === "top"
    readonly property rect tab: Qt.rect(face.x + face.width - tabWidth - 10, tabBelow ? height - 1 : 1 - tabHeight, tabWidth, tabHeight)
    readonly property rect bounds: Qt.rect(extent.x, extent.y - (tabBelow ? 0 : tabHeight - 1), extent.width, extent.height + tabHeight - 1)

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
        reach = 0;      // away from its block, so no duct to it
        moved = true;
        keepOn();
    }

    // The room the card keeps from each edge of screen `s` once moved, as { left, right, top, bottom }:
    // none, so it stays wholly on the desktop (Popups/Desktop.js).
    function clearance(s) {
        return { "left": 0, "right": 0, "top": 0, "bottom": 0 };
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

    // The pipe and the gap it hangs the screen across belong to the card: a click there goes no further.
    MouseArea {
        visible: root.piped
        x: root.across ? face.x : root.far ? face.x + face.width : root.pipeX
        y: !root.across ? 0 : root.far ? root.height : root.pipeY
        width: root.across ? face.width : root.hang + root.bracketWidth
        height: root.across ? root.hang + root.bracketWidth : root.height
    }

    // The duct to the block. It starts a little over the block's edge and ends under the pipe.
    Loader {
        active: !root.calm

        sourceComponent: FlexDuct {
            readonly property real level: Math.max(4, Math.min(root.joinAt - root.bore / 2, root.pipeLength - root.bore - 4))
            readonly property real spot: Math.max(root.pipeX + 4, Math.min(root.joinAt - root.bore / 2, root.pipeX + root.pipeLength - root.bore - 4))

            visible: root.piped && root.reach >= 3
            vertical: root.across
            x: root.across ? spot : root.far ? root.pipeX + root.bracketWidth - 4 : root.pipeX - root.reach - 3
            y: !root.across ? level : root.far ? root.pipeY + root.bracketWidth - 4 : root.pipeY - root.reach - 3
            width: root.across ? root.bore : root.reach + 7
            height: root.across ? root.reach + 7 : root.bore
            tone: root.tone
            phase: 0.61
        }
    }

    // Flex ducts from the pipe to the screen: two, and a third on a long side.
    Repeater {
        model: !root.piped || root.calm ? [] : root.pipeLength > 260 ? [0.16, 0.5, 0.84] : [0.25, 0.75]

        FlexDuct {
            required property real modelData
            required property int index
            readonly property int thick: 8 + 2 * (index % 2)

            vertical: root.across
            x: root.across ? Math.round(root.pipeX + root.pipeLength * modelData) : root.far ? face.x + face.width - 3 : face.x - root.hang - 4
            y: !root.across ? Math.round(root.height * modelData) : root.far ? root.height - 3 : -root.hang - 4
            width: root.across ? thick : root.hang + 7
            height: root.across ? root.hang + 7 : thick
            tone: root.tone
            phase: 0.27 * (index + 1)
        }
    }

    Loader {
        active: root.piped && !root.calm
        x: root.pipeX
        y: root.pipeY
        width: root.across ? root.pipeLength : root.bracketWidth
        height: root.across ? root.bracketWidth : root.pipeLength

        sourceComponent: Conduit {
            vertical: !root.across
            flip: root.far
            tone: root.tone
        }
    }

    // The still pipe of a calm card: a duct in the theme's metal, flanged in `tone` at each end, hung
    // on plain struts where the flex ducts would be.
    Item {
        id: still

        readonly property int large: Math.round(root.bracketWidth * 0.4)
        readonly property int strut: 4

        visible: root.piped && root.calm
        x: root.pipeX
        y: root.pipeY
        width: root.across ? root.pipeLength : root.bracketWidth
        height: root.across ? root.bracketWidth : root.pipeLength

        Repeater {
            model: root.piped && root.calm ? (root.pipeLength > 260 ? [0.16, 0.5, 0.84] : [0.25, 0.75]) : []

            Rectangle {
                required property real modelData

                x: root.across ? Math.round(root.pipeLength * modelData) : root.far ? -root.hang : still.width / 2
                y: !root.across ? Math.round(root.height * modelData) : root.far ? -root.hang : still.height / 2
                width: root.across ? still.strut : still.width / 2 + root.hang
                height: root.across ? still.height / 2 + root.hang : still.strut
                color: Theme.metal
            }
        }

        Rectangle {
            x: root.across ? 0 : (parent.width - still.large) / 2
            y: root.across ? (parent.height - still.large) / 2 : 0
            width: root.across ? parent.width : still.large
            height: root.across ? still.large : parent.height
            gradient: Gradient {
                orientation: root.across ? Gradient.Vertical : Gradient.Horizontal

                GradientStop { position: 0; color: Qt.darker(Theme.metal, 2.0) }
                GradientStop { position: 0.3; color: Qt.lighter(Theme.metal, 1.6) }
                GradientStop { position: 1; color: Qt.darker(Theme.metal, 2.8) }
            }
        }

        Repeater {
            model: root.piped && root.calm ? [0, 1] : []

            Rectangle {
                required property int modelData

                x: root.across ? modelData * (still.width - width) : 0
                y: root.across ? 0 : modelData * (still.height - height)
                width: root.across ? 4 : still.width
                height: root.across ? still.height : 4
                color: Qt.darker(root.tone, 1.6)
                border.width: 1
                border.color: root.tone
            }
        }
    }

    Rectangle {
        id: face

        x: root.piped && root.pipeSide !== "right" ? root.bracketWidth : 0
        width: root.piped ? root.width - root.bracketWidth : root.width
        height: root.height
        color: root.piped ? Qt.rgba(root.tone.r * 0.08, root.tone.g * 0.08, root.tone.b * 0.08, 1) : Theme.color("black")
        border.width: root.piped ? Theme.geometry("border") : 0
        border.color: root.tone

        // A click on the card is not a click outside it.
        MouseArea {
            anchors.fill: parent
        }

        Rectangle {
            visible: !root.piped
            width: root.bracketWidth
            height: parent.height
            color: root.bracketColor
            topLeftRadius: width / 2
            bottomLeftRadius: width / 2
        }
    }

    // Drag handle on the bracket, or on the pipe.
    Grip {
        card: root
        x: root.piped ? root.pipeX : 0
        y: root.piped ? root.pipeY : 0
        width: root.piped ? (root.across ? root.pipeLength : root.bracketWidth) : root.bracketWidth
        height: root.piped ? (root.across ? root.bracketWidth : root.pipeLength) : root.height
    }

    // The pin, on a tab of its own that stands out from the card's edge: in the card's colour
    // while the card is free, lit while it is pinned. A click toggles the pin; held and moved,
    // the tab drags the card as the bracket or pipe does, pinning it first if it was free.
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
            readonly property color lit: Theme.role("active")
            readonly property color base: root.piped ? root.tone : root.bracketColor
            readonly property color shade: root.pinned || pin.containsMouse ? lit : base

            anchors.fill: parent
            topLeftRadius: root.piped || root.tabBelow ? 0 : 8
            topRightRadius: root.piped || root.tabBelow ? 0 : 8
            bottomLeftRadius: root.piped || !root.tabBelow ? 0 : 8
            bottomRightRadius: root.piped || !root.tabBelow ? 0 : 8
            color: root.piped ? Qt.rgba(shade.r * (root.pinned ? 0.3 : 0.14), shade.g * (root.pinned ? 0.3 : 0.14), shade.b * (root.pinned ? 0.3 : 0.14), 1) : shade
            border.width: root.piped ? Theme.geometry("border") : 0
            border.color: shade

            Text {
                anchors.centerIn: parent
                text: "\uf08d"
                color: root.piped ? Qt.lighter(parent.shade, 1.2) : Theme.role("text_on_color")
                rotation: root.pinned ? 0 : 45      // a free pin lies on its side
                font.family: Theme.nerdFamily
                font.pixelSize: 15
            }
        }
    }

    Item {
        id: inner

        x: face.x + (root.piped ? 0 : root.bracketWidth) + 2 * root.grout
        y: 2 * root.grout
        width: root.width - root.bracketWidth - 4 * root.grout
        height: root.height - 4 * root.grout
    }
}
