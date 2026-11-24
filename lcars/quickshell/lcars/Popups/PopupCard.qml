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
Item {
    id: root

    property color bracketColor: Theme.color("orange")
    property string pipeSide: "left"     // left, right, top, or bottom
    property real reach: 0               // under 3 px draws no duct to the block
    property real joinAt: 0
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
    FlexDuct {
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

    // Flex ducts from the pipe to the screen: two, and a third on a long side.
    Repeater {
        model: !root.piped ? [] : root.pipeLength > 260 ? [0.16, 0.5, 0.84] : [0.25, 0.75]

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
        active: root.piped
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

    Item {
        id: inner

        x: face.x + (root.piped ? 0 : root.bracketWidth) + 2 * root.grout
        y: 2 * root.grout
        width: root.width - root.bracketWidth - 4 * root.grout
        height: root.height - 4 * root.grout
    }
}
