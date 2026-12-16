import QtQuick
import ".."

// Where blocks may stand, drawn in the theme's own style (Frame/StripStack.qml, Frame/SideStack.qml).
// With `mark`, a small mark one bar square at one end of the item, the right one with `markAtRight`:
// a pair of brackets in the label colour, or in a conduit theme a closed duct mouth. With `lit`, an
// outline of the whole item, brighter while `over` (the pointer holds a block over it). It takes
// no input.
Item {
    id: root

    property bool mark: false
    property bool markAtRight: true
    property bool lit: false
    property bool over: false
    readonly property int size: Math.min(height, Theme.geometry("h"))
    readonly property color ink: Theme.role("text_label")

    // The mark: two brackets, facing each other.
    Item {
        visible: root.mark && !Theme.conduit
        x: root.markAtRight ? root.width - width : 0
        y: Math.round((root.height - height) / 2)
        width: root.size
        height: root.size

        Repeater {
            model: 2

            Item {
                id: bracket

                required property int index
                readonly property int arm: Math.max(3, Math.round(root.size * 0.18))
                readonly property int stroke: 2

                x: index === 0 ? Math.round(root.size * 0.18) : root.size - Math.round(root.size * 0.18) - width
                y: Math.round(root.size * 0.18)
                width: arm
                height: root.size - 2 * y

                Rectangle {
                    x: bracket.index === 0 ? 0 : parent.width - width
                    width: bracket.stroke
                    height: parent.height
                    color: root.ink
                }

                Rectangle {
                    width: parent.width
                    height: bracket.stroke
                    color: root.ink
                }

                Rectangle {
                    y: parent.height - height
                    width: parent.width
                    height: bracket.stroke
                    color: root.ink
                }
            }
        }
    }

    // The mark in a conduit theme: a short stub of duct, closed by a plate.
    Item {
        visible: root.mark && Theme.conduit
        x: root.markAtRight ? root.width - width : 0
        y: Math.round((root.height - height) / 2)
        width: root.size
        height: root.size

        Rectangle {      // the stub, from the outer end
            x: root.markAtRight ? parent.width - width : 0
            y: Math.round((parent.height - height) / 2)
            width: Math.round(parent.width * 0.6)
            height: Math.round(parent.height * 0.36)
            color: Theme.metal
            border.width: 1
            border.color: Qt.darker(Theme.metal, 2.2)
        }

        Rectangle {      // the plate that closes it
            x: root.markAtRight ? parent.width - Math.round(parent.width * 0.6) - width + 1 : Math.round(parent.width * 0.6) - 1
            y: Math.round((parent.height - height) / 2)
            width: 4
            height: Math.round(parent.height * 0.64)
            radius: 1
            color: Qt.lighter(Theme.metal, 1.5)
            border.width: 1
            border.color: Qt.darker(Theme.metal, 2.2)
        }
    }

    // The whole area, while a pull runs.
    Rectangle {
        visible: root.lit
        anchors.fill: parent
        color: Qt.alpha(root.ink, root.over ? 0.16 : 0.06)
        border.width: 2
        border.color: Qt.alpha(root.ink, root.over ? 1 : 0.6)
        radius: Theme.geometry("radius")
    }
}
