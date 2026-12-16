import QtQuick
import ".."

// Hairline theme: where blocks may stand, drawn as its panels are. With `mark`, a small mark one
// bar square at one end of the item, the right one with `markAtRight`: a corner tick at each corner
// with a fine cross between them. With `lit`, the whole item as a panel: a dim outline with a
// bright bracket at each corner, brighter and washed while `over`. It takes no input.
// Keeps every member of lcars/Frame/StripMarker.qml.
Item {
    id: root

    property bool mark: false
    property bool markAtRight: true
    property bool lit: false
    property bool over: false
    readonly property int size: Math.min(height, Theme.geometry("h"))
    readonly property color ink: Theme.role("text_label")
    readonly property int line: Theme.lookup("hairline", "line", 1)
    readonly property real outline: Theme.lookup("hairline", "outline", 0.6)

    // Two strokes that meet at one corner of `parent`, `arm` long: corner 0 top left, 1 top right,
    // 2 bottom left, 3 bottom right.
    component Corner: Item {
        id: corner

        required property int index
        property int arm
        property color tone
        readonly property bool atRight: index % 2 === 1
        readonly property bool atBottom: index > 1

        anchors.fill: parent

        Rectangle {
            x: corner.atRight ? corner.width - width : 0
            y: corner.atBottom ? corner.height - height : 0
            width: corner.arm
            height: 2
            color: corner.tone
        }

        Rectangle {
            x: corner.atRight ? corner.width - width : 0
            y: corner.atBottom ? corner.height - height : 0
            width: 2
            height: corner.arm
            color: corner.tone
        }
    }

    // The mark.
    Item {
        id: mark

        readonly property int inset: Math.round(root.size * 0.15)

        visible: root.mark
        x: root.markAtRight ? root.width - width : 0
        y: Math.round((root.height - height) / 2)
        width: root.size
        height: root.size

        Item {
            anchors.fill: parent
            anchors.margins: mark.inset

            Repeater {
                model: 4

                Corner {
                    arm: Math.max(3, Math.round(root.size * 0.2))
                    tone: root.ink
                }
            }

            Rectangle {      // the cross
                anchors.centerIn: parent
                width: Math.round(parent.width * 0.5)
                height: root.line
                color: Qt.alpha(root.ink, root.outline)
            }

            Rectangle {
                anchors.centerIn: parent
                width: root.line
                height: Math.round(parent.height * 0.5)
                color: Qt.alpha(root.ink, root.outline)
            }
        }
    }

    // The whole area, while a pull runs.
    Rectangle {
        visible: root.lit
        anchors.fill: parent
        color: root.over ? Qt.alpha(root.ink, 0.08) : "transparent"
        border.width: root.line
        border.color: Qt.alpha(root.ink, root.over ? 1 : root.outline)

        Repeater {
            model: 4

            Corner {
                arm: Math.max(2, Math.min(Theme.lookup("hairline", "bracket", 12), Math.floor(root.width / 2), Math.floor(root.height / 2)))
                tone: root.ink
            }
        }
    }
}
