import QtQuick
import QtQuick.Shapes

// A frame of exposed ductwork round the whole screen, for conduit themes in place of LockBars: a
// large duct and a small one inside it along all four edges, sweeping round the corners, with
// flanged joints that leak light, loose hoses hanging from the top run, and two lettered plates.
// Colours and sizes arrive as properties, so the component needs no theme.
Item {
    id: root

    property int barH: 36
    property int outerR: 40
    property bool running: true         // false stills the hoses and the glows
    property color metal: "#565c58"
    property color light: "#66ff99"
    property color plateText: "#66ff99"
    property color plateBack: "#000000"
    property string fontFamily: "Antonio"
    property int labelSize: 22
    property string registry
    property string statusText: "SESSION LOCKED"

    readonly property int lane: Math.round(barH * 0.19)
    readonly property int large: Math.round(barH * 0.40)
    readonly property int small: barH - 2 * lane - large - 3
    readonly property int reach: barH + Math.min(24, outerR - 12)      // where the straight runs take over from a bend
    readonly property var ducts: [{ "offset": lane + 1, "size": large }, { "offset": 2 * lane + large + 3, "size": small }]

    function noise(n) {
        const v = Math.sin(n * 12.9898 + 4.1) * 43758.5453;
        return v - Math.floor(v);
    }

    // One quadrant, drawn for the top-left corner and flipped into the other three: both bends,
    // and each duct's run to the middle of the top and left edges.
    Repeater {
        model: 4

        Item {
            id: quadrant

            required property int index

            anchors.fill: parent
            transform: Scale {
                origin.x: root.width / 2
                origin.y: root.height / 2
                xScale: quadrant.index % 2 ? -1 : 1
                yScale: quadrant.index >= 2 ? -1 : 1
            }

            Repeater {
                model: root.ducts

                Item {
                    id: duct

                    required property var modelData
                    required property int index
                    readonly property real offset: modelData.offset
                    readonly property real size: modelData.size
                    readonly property real turn: root.reach - offset

                    Rectangle {      // along the top
                        x: root.reach
                        y: duct.offset
                        width: root.width / 2 - x + 1
                        height: duct.size
                        gradient: Gradient {
                            GradientStop { position: 0; color: Qt.darker(root.metal, 2.0) }
                            GradientStop { position: 0.28; color: Qt.lighter(root.metal, 1.6) }
                            GradientStop { position: 0.55; color: duct.index === 0 ? root.metal : Qt.lighter(root.metal, 1.16) }
                            GradientStop { position: 1; color: Qt.darker(root.metal, 2.8) }
                        }
                    }

                    Rectangle {      // down the side
                        x: duct.offset
                        y: root.reach
                        width: duct.size
                        height: root.height / 2 - y + 1
                        gradient: Gradient {
                            orientation: Gradient.Horizontal

                            GradientStop { position: 0; color: Qt.darker(root.metal, 2.0) }
                            GradientStop { position: 0.28; color: Qt.lighter(root.metal, 1.6) }
                            GradientStop { position: 0.55; color: duct.index === 0 ? root.metal : Qt.lighter(root.metal, 1.16) }
                            GradientStop { position: 1; color: Qt.darker(root.metal, 2.8) }
                        }
                    }

                    Shape {          // the bend: dark body, mid tone, highlight
                        x: duct.offset
                        y: duct.offset
                        preferredRendererType: Shape.CurveRenderer

                        ShapePath {
                            fillColor: "transparent"
                            strokeColor: Qt.darker(root.metal, 2.4)
                            strokeWidth: duct.size
                            capStyle: ShapePath.FlatCap
                            startX: duct.size / 2
                            startY: duct.turn

                            PathArc { x: duct.turn; y: duct.size / 2; radiusX: duct.turn - duct.size / 2; radiusY: duct.turn - duct.size / 2 }
                        }

                        ShapePath {
                            fillColor: "transparent"
                            strokeColor: root.metal
                            strokeWidth: duct.size * 0.6
                            capStyle: ShapePath.FlatCap
                            startX: duct.size * 0.4
                            startY: duct.turn

                            PathArc { x: duct.turn; y: duct.size * 0.4; radiusX: duct.turn - duct.size * 0.4; radiusY: duct.turn - duct.size * 0.4 }
                        }

                        ShapePath {
                            fillColor: "transparent"
                            strokeColor: Qt.lighter(root.metal, 1.6)
                            strokeWidth: Math.max(1.5, duct.size * 0.2)
                            capStyle: ShapePath.FlatCap
                            startX: duct.size * 0.3
                            startY: duct.turn

                            PathArc { x: duct.turn; y: duct.size * 0.3; radiusX: duct.turn - duct.size * 0.3; radiusY: duct.turn - duct.size * 0.3 }
                        }
                    }

                    Repeater {       // a flange at each end of the bend
                        model: 2

                        Rectangle {
                            required property int index

                            x: index === 0 ? root.reach - 3 : duct.offset - 2
                            y: index === 0 ? duct.offset - 2 : root.reach - 3
                            width: index === 0 ? 6 : duct.size + 4
                            height: index === 0 ? duct.size + 4 : 6
                            color: Qt.lighter(root.metal, 1.5)
                            border.width: 1
                            border.color: Qt.darker(root.metal, 2.2)
                        }
                    }
                }
            }

            // Flanged joints along the large duct's top run, some leaking light inward.
            Repeater {
                model: Math.max(0, Math.floor((root.width / 2 - root.reach - 60) / 190))

                Item {
                    required property int index
                    readonly property real pick: root.noise(quadrant.index * 17 + index * 3 + 1)

                    x: root.reach + 90 + index * 190 + 60 * root.noise(quadrant.index * 7 + index)
                    y: root.lane - 1

                    Rectangle {
                        width: 6
                        height: root.large + 4
                        color: Qt.lighter(root.metal, 1.5)
                        border.width: 1
                        border.color: Qt.darker(root.metal, 2.2)
                    }

                    DuctGlow {
                        visible: parent.pick < 0.36 || parent.pick > 0.64
                        running: root.running
                        x: 3
                        y: root.large + 4
                        radius: root.lane + 12
                        tone: root.light
                        strength: 0.5
                        phase: parent.pick
                    }
                }
            }

            // And down the side run.
            Repeater {
                model: Math.max(0, Math.floor((root.height / 2 - root.reach - 40) / 190))

                Item {
                    required property int index
                    readonly property real pick: root.noise(quadrant.index * 23 + index * 5 + 2)

                    x: root.lane - 1
                    y: root.reach + 70 + index * 190 + 50 * root.noise(quadrant.index * 11 + index)

                    Rectangle {
                        width: root.large + 4
                        height: 6
                        color: Qt.lighter(root.metal, 1.5)
                        border.width: 1
                        border.color: Qt.darker(root.metal, 2.2)
                    }

                    DuctGlow {
                        visible: parent.pick < 0.36 || parent.pick > 0.64
                        running: root.running
                        x: root.large + 4
                        y: 3
                        radius: root.lane + 12
                        tone: root.light
                        strength: 0.5
                        phase: parent.pick
                    }
                }
            }
        }
    }

    // Loose hoses hanging from the top run, each its own length, tip lit and swinging.
    Repeater {
        model: Math.max(2, Math.floor(root.width / 700))

        Item {
            id: hose

            required property int index
            readonly property real seed: root.noise(index * 9 + 5)
            readonly property real startX: root.width * (index + 0.35 + 0.4 * seed) / Math.max(2, Math.floor(root.width / 700))
            readonly property real startY: root.barH - root.lane / 2
            readonly property real drop: 30 + 90 * root.noise(index * 13 + 7)
            readonly property int bore: 8 + Math.round(4 * seed)
            property real tipX: startX + 26

            SequentialAnimation on tipX {
                running: hose.visible && root.running
                loops: Animation.Infinite

                NumberAnimation { to: hose.startX + 36; duration: 2600 + 2000 * hose.seed; easing.type: Easing.InOutSine }
                NumberAnimation { to: hose.startX + 16; duration: 2600 + 2000 * hose.seed; easing.type: Easing.InOutSine }
            }

            Shape {
                preferredRendererType: Shape.CurveRenderer

                ShapePath {
                    fillColor: "transparent"
                    strokeColor: Qt.darker(root.metal, 2.2)
                    strokeWidth: hose.bore
                    capStyle: ShapePath.FlatCap
                    startX: hose.startX
                    startY: hose.startY

                    PathCubic { control1X: hose.startX + 30; control1Y: hose.startY; control2X: hose.tipX; control2Y: hose.startY + hose.drop * 0.35; x: hose.tipX; y: hose.startY + hose.drop }
                }

                ShapePath {
                    fillColor: "transparent"
                    strokeColor: Qt.lighter(root.metal, 1.5)
                    strokeWidth: hose.bore * 0.45
                    capStyle: ShapePath.FlatCap
                    startX: hose.startX
                    startY: hose.startY

                    PathCubic { control1X: hose.startX + 30; control1Y: hose.startY; control2X: hose.tipX; control2Y: hose.startY + hose.drop * 0.35; x: hose.tipX; y: hose.startY + hose.drop }
                }

                ShapePath {
                    fillColor: "transparent"
                    strokeColor: Qt.rgba(0, 0, 0, 0.55)
                    strokeWidth: hose.bore
                    strokeStyle: ShapePath.DashLine
                    dashPattern: [2 / hose.bore, 2.4 / hose.bore]
                    capStyle: ShapePath.FlatCap
                    startX: hose.startX
                    startY: hose.startY

                    PathCubic { control1X: hose.startX + 30; control1Y: hose.startY; control2X: hose.tipX; control2Y: hose.startY + hose.drop * 0.35; x: hose.tipX; y: hose.startY + hose.drop }
                }
            }

            Rectangle {
                x: hose.tipX - hose.bore / 2
                y: hose.startY + hose.drop - 1
                width: hose.bore
                height: Math.max(2, hose.bore * 0.3)
                radius: height / 2
                color: Qt.lighter(root.light, 1.15)
            }

            DuctGlow {
                x: hose.tipX
                y: hose.startY + hose.drop + 2
                radius: hose.bore * 1.9
                tone: root.light
                strength: 0.75
                phase: hose.seed
                running: root.running
            }
        }
    }

    // Plates: the registry, knocked a little askew, and the status.
    Repeater {
        model: [{ "text": root.registry, "left": true, "knock": -3.2 }, { "text": root.statusText, "left": false, "knock": 0 }]

        Rectangle {
            required property var modelData

            x: modelData.left ? root.reach + 40 : root.width - root.reach - 40 - width
            y: 1
            width: plate.implicitWidth + 16
            height: root.barH - 2
            rotation: modelData.knock
            antialiasing: true
            visible: modelData.text.length > 0
            color: root.plateBack
            border.width: 1
            border.color: root.plateText

            Text {
                id: plate

                anchors.centerIn: parent
                text: parent.modelData.text
                color: Qt.lighter(root.plateText, 1.3)
                font.family: root.fontFamily
                font.pixelSize: Math.min(root.labelSize, Math.round(root.barH * 0.62))
                font.capitalization: Font.AllUppercase
            }
        }
    }
}
