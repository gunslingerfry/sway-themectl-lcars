import QtQuick
import QtQuick.Shapes

// Hairline theme: corner piece of a lock bar, drawn as the frame's corner is: a hairline along the
// bar's inner edge that turns down in a quarter arc of radius outerR onto the side's inner edge,
// at `outline` opacity, with a dimmer concentric arc 6 px outside it, at `track` opacity, crossed by
// five short ticks over the part of the quarter below the bar. Drawn for topLeft and flipped for
// the other corners. The label sits in the bar arm, in `labelColor`, which lies on the dark ground
// here, so the host passes a light colour.
// Keeps the members of lcars-lock/Common/BarElbow.qml and its size: the arm grows with the label.
// `chamfer` and `innerR` (but for the arm's least width) draw nothing here.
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
    property real outline: 0.6
    property real track: 0.24
    property real letterSpacing: 1

    readonly property bool flipX: corner.endsWith("Right")
    readonly property bool flipY: corner.startsWith("bottom")
    readonly property int labelWidth: label.length > 0 ? Math.ceil(labelText.implicitWidth) + 2 * labelPadding : 0
    readonly property int arm: Math.max(labelWidth, innerR)

    implicitWidth: sideW + arm
    implicitHeight: barH + outerR

    Shape {
        id: lines

        // Pixel centres of the bar's inner row and the side's inner edge, and the arc's centre.
        readonly property real edgeY: root.barH - 0.5
        readonly property real edgeX: root.sideW - 0.5
        readonly property real radius: root.outerR
        readonly property real cx: edgeX + radius
        readonly property real cy: edgeY + radius
        readonly property real halo: radius + 6
        // How far round from the side, in radians, the dim arc and its ticks may run and still
        // stay out of the bar.
        readonly property real sweep: Math.asin(Math.min(1, (radius - 0.5) / (halo + 3)))

        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer
        transform: Scale {
            origin.x: root.width / 2
            origin.y: root.height / 2
            xScale: root.flipX ? -1 : 1
            yScale: root.flipY ? -1 : 1
        }

        ShapePath {
            fillColor: "transparent"
            strokeColor: Qt.alpha(root.fill, root.outline)
            strokeWidth: 1
            capStyle: ShapePath.FlatCap
            startX: root.width
            startY: lines.edgeY

            PathLine { x: lines.cx; y: lines.edgeY }
            PathArc {
                x: lines.edgeX
                y: lines.cy
                radiusX: lines.radius
                radiusY: lines.radius
                direction: PathArc.Counterclockwise
            }
            PathLine { x: lines.edgeX; y: root.height }
        }

        ShapePath {
            fillColor: "transparent"
            strokeColor: Qt.alpha(root.fill, root.track)
            strokeWidth: 1
            capStyle: ShapePath.FlatCap
            startX: lines.cx - lines.halo
            startY: lines.cy

            PathArc {
                x: lines.cx - lines.halo * Math.cos(lines.sweep)
                y: lines.cy - lines.halo * Math.sin(lines.sweep)
                radiusX: lines.halo
                radiusY: lines.halo
            }
        }

        ShapePath {
            fillColor: "transparent"
            strokeColor: root.fill
            strokeWidth: 1
            capStyle: ShapePath.FlatCap

            PathMultiline {
                paths: {
                    const out = [];
                    for (let i = 0; i < 5; i++) {
                        const a = Math.PI + lines.sweep * (i + 0.5) / 5;
                        out.push([
                            Qt.point(lines.cx + (lines.radius + 2) * Math.cos(a), lines.cy + (lines.radius + 2) * Math.sin(a)),
                            Qt.point(lines.cx + (lines.halo + 3) * Math.cos(a), lines.cy + (lines.halo + 3) * Math.sin(a))
                        ]);
                    }
                    return out;
                }
            }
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
        bottomPadding: Math.round(root.labelPadding / 2)
        text: root.label
        textFormat: Text.PlainText
        color: root.labelColor
        font.family: root.fontFamily
        font.hintingPreference: Font.PreferFullHinting
        font.pixelSize: root.labelSize
        font.letterSpacing: root.letterSpacing
        font.capitalization: Font.AllUppercase
        renderType: Text.NativeRendering
    }
}
