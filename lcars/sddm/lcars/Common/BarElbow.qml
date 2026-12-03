import QtQuick
import QtQuick.Shapes

// Corner piece of a lock bar: a quarter-round outer corner, a concave inner corner, and a short
// stub of width sideW. Drawn for topLeft and mirrored for the other corners. An optional label
// widens the arm so the text fits. With `chamfer` set, both corners are straight 45-degree cuts
// of the same reach as the radii, as the frame's elbows are under the `chamfer` geometry token.
Item {
    id: root

    property string corner: "topLeft"
    property color fill: "#eb943a"
    property color labelColor: "#000000"
    property string label
    property string fontFamily: "Antonio"
    property int labelSize: 20
    property int barH: 28
    property int sideW: 192
    property int outerR: 128
    property int innerR: 64
    property bool chamfer: false
    property int labelPadding: 6

    readonly property bool flipX: corner.endsWith("Right")
    readonly property bool flipY: corner.startsWith("bottom")
    readonly property int labelWidth: label.length > 0 ? Math.ceil(labelText.implicitWidth) + 2 * labelPadding : 0
    readonly property int arm: Math.max(labelWidth, innerR)

    implicitWidth: sideW + arm
    implicitHeight: barH + outerR

    // The corner shape has a fixed size; only the flat arm grows with the label.
    Item {
        anchors.fill: parent
        transform: Scale {
            origin.x: root.width / 2
            origin.y: root.height / 2
            xScale: root.flipX ? -1 : 1
            yScale: root.flipY ? -1 : 1
        }

        Shape {
            width: root.sideW + root.innerR
            height: root.height
            preferredRendererType: Shape.CurveRenderer

            ShapePath {
                fillColor: root.chamfer ? root.fill : "transparent"
                strokeWidth: -1

                PathPolyline {
                    path: [
                        Qt.point(0, root.outerR), Qt.point(root.outerR, 0), Qt.point(root.sideW + root.innerR, 0),
                        Qt.point(root.sideW + root.innerR, root.barH), Qt.point(root.sideW, root.barH + root.innerR),
                        Qt.point(root.sideW, root.height), Qt.point(0, root.height), Qt.point(0, root.outerR)
                    ]
                }
            }

            ShapePath {
                fillColor: root.chamfer ? "transparent" : root.fill
                strokeWidth: -1
                startX: 0
                startY: root.outerR

                PathArc {
                    x: root.outerR
                    y: 0
                    radiusX: root.outerR
                    radiusY: root.outerR
                    direction: PathArc.Clockwise
                }
                PathLine { x: root.sideW + root.innerR; y: 0 }
                PathLine { x: root.sideW + root.innerR; y: root.barH }
                PathArc {
                    x: root.sideW
                    y: root.barH + root.innerR
                    radiusX: root.innerR
                    radiusY: root.innerR
                    direction: PathArc.Counterclockwise
                }
                PathLine { x: root.sideW; y: root.height }
                PathLine { x: 0; y: root.height }
                PathLine { x: 0; y: root.outerR }
            }
        }

        Rectangle {
            x: root.sideW + root.innerR
            width: root.arm - root.innerR
            height: root.barH
            color: root.fill
        }
    }

    Text {
        id: labelText

        x: root.flipX ? 0 : root.sideW
        y: root.flipY ? root.outerR : 0
        width: root.arm
        height: root.barH
        horizontalAlignment: root.flipX ? Text.AlignLeft : Text.AlignRight
        verticalAlignment: Text.AlignBottom
        leftPadding: root.labelPadding
        rightPadding: root.labelPadding
        text: root.label
        color: root.labelColor
        font.family: root.fontFamily
        font.hintingPreference: Font.PreferFullHinting
        font.pixelSize: root.labelSize
        font.capitalization: Font.AllUppercase
    }
}
