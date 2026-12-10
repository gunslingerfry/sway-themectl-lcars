import QtQuick
import ".."

// Hairline theme: a panel as the frame draws a sidebar block, for the notification surfaces. The
// ground colour at `ground` opacity, a 1 px outline in `tone` at `hairline.outline` opacity, and a
// bright 2 px bracket at each corner. While `lit` (hovered) the outline is at full strength and the
// panel takes a faint wash of its colour. New in this theme; it has no base file. Children are
// drawn over the brackets.
Rectangle {
    id: root

    property color tone: Theme.role("frame_primary")
    property bool lit: false
    property real ground: 0.92
    readonly property int arm: Math.max(2, Math.min(Theme.lookup("hairline", "bracket", 12), Math.floor(width / 2), Math.floor(height / 2)))

    radius: 0
    color: Qt.alpha(Theme.role("bg"), ground)
    border.width: Theme.lookup("hairline", "line", 1)
    border.color: Qt.alpha(tone, lit ? 1 : Theme.lookup("hairline", "outline", 0.6))

    Rectangle {
        visible: root.lit
        anchors.fill: parent
        color: Qt.alpha(root.tone, 0.08)
    }

    Repeater {
        model: 4

        Item {
            required property int index
            readonly property bool atRight: index % 2 === 1
            readonly property bool atBottom: index > 1

            Rectangle {
                x: parent.atRight ? root.width - width : 0
                y: parent.atBottom ? root.height - height : 0
                width: root.arm
                height: 2
                color: root.tone
            }

            Rectangle {
                x: parent.atRight ? root.width - width : 0
                y: parent.atBottom ? root.height - height : 0
                width: 2
                height: root.arm
                color: root.tone
            }
        }
    }
}
