import QtQuick
import QtQuick.Shapes
import ".."

// A length of ribbed flexible duct filling the item, running left to right or, when `vertical`,
// top to bottom. Each end has a flange fitting unless it is `open`, in which case the cut end
// glows in `tone`.
Item {
    id: root

    property color tone: Theme.role("frame_primary")
    property bool vertical: false
    property bool flip: false         // lit on the far side instead of the near one
    property bool openStart: false
    property bool openEnd: false
    property bool capEnd: true        // false leaves the far end bare, for a hose that carries on as a curve
    property real phase: 0
    readonly property real bore: vertical ? width : height
    readonly property real run: vertical ? height : width
    readonly property int flange: 3
    readonly property color grime: phase * 7 % 1 < 0.4 ? Qt.rgba(0.45, 0.25, 0.09, 0.5) : Qt.rgba(0, 0, 0, 0.5)   // rust or soot

    Rectangle {      // the hose body, lit along one side
        anchors.fill: parent
        gradient: Gradient {
            orientation: root.vertical ? Gradient.Horizontal : Gradient.Vertical

            GradientStop { position: root.flip ? 1 : 0; color: Qt.darker(Theme.metal, 1.9) }
            GradientStop { position: root.flip ? 0.7 : 0.3; color: Qt.lighter(Theme.metal, 1.8) }
            GradientStop { position: root.flip ? 0 : 1; color: Qt.darker(Theme.metal, 2.6) }
        }
    }

    Shape {          // the ribs: one dashed stroke as wide as the hose
        anchors.fill: parent

        ShapePath {
            fillColor: "transparent"
            strokeColor: Qt.rgba(0, 0, 0, 0.55)
            strokeWidth: root.bore
            strokeStyle: ShapePath.DashLine
            dashPattern: [2 / root.bore, 2.4 / root.bore]
            capStyle: ShapePath.FlatCap
            startX: root.vertical ? root.width / 2 : 0
            startY: root.vertical ? 0 : root.height / 2

            PathLine {
                x: root.vertical ? root.width / 2 : root.width
                y: root.vertical ? root.height : root.height / 2
            }
        }
    }

    // A grubby stretch on any hose long enough to show one: soot or rust, placed by `phase`.
    Rectangle {
        id: smudge

        readonly property real length: Math.min(root.run * 0.5, 10 + 22 * (root.phase * 3 % 1))
        readonly property real at: (root.run - length) * (root.phase * 5 % 1)

        visible: root.run > 26
        x: root.vertical ? 0 : at
        y: root.vertical ? at : 0
        width: root.vertical ? root.bore : length
        height: root.vertical ? length : root.bore
        gradient: Gradient {
            orientation: root.vertical ? Gradient.Vertical : Gradient.Horizontal

            GradientStop { position: 0; color: Qt.alpha(root.grime, 0) }
            GradientStop { position: 0.5; color: root.grime }
            GradientStop { position: 1; color: Qt.alpha(root.grime, 0) }
        }
    }

    Repeater {       // fittings, or the glow of an open end
        model: [root.openStart, root.openEnd]

        Item {
            id: end

            required property bool modelData
            required property int index
            readonly property real at: index === 0 ? 0 : root.run - root.flange

            visible: index === 0 || root.capEnd
            x: root.vertical ? -2 : at
            y: root.vertical ? at : -2
            width: root.vertical ? root.bore + 4 : root.flange
            height: root.vertical ? root.flange : root.bore + 4

            Rectangle {
                anchors.fill: parent
                color: Qt.lighter(Theme.metal, 1.5)
                border.width: 1
                border.color: Qt.darker(Theme.metal, 2.2)
            }

            ConduitMouth {
                visible: end.modelData
                x: root.vertical ? parent.width / 2 : (end.index === 0 ? -1 : parent.width + 1)
                y: root.vertical ? (end.index === 0 ? -1 : parent.height + 1) : parent.height / 2
                bore: root.bore
                vertical: root.vertical
                outward: end.index === 0 ? -1 : 1
                tone: root.tone
                phase: root.phase
            }
        }
    }
}
