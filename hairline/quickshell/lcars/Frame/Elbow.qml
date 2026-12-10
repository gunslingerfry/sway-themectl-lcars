import QtQuick
import Quickshell
import QtQuick.Shapes
import ".."

// Hairline theme: corner piece joining a header or footer bar to a sidebar column, drawn as two
// hairlines meeting in a quarter arc of radius R: one along the bar's inner edge, in line with
// the bar pieces' hairline, and one down the sidebar's inner edge, in line with its panels'
// outlines. A dimmer concentric arc runs 6 px outside it, crossed by five short ticks, over the
// part of the quarter that stays below the bar, so the label has the whole arm, as in the base.
// Built for the topLeft corner and flipped for the others. The piece is (W + arm) wide and
// (h + drop) tall; the label sits in the bar arm, and a click on the bar arm or the side column
// emits clicked(), as in lcars/Frame/Elbow.qml, whose members it keeps. The conduit members
// (lane, large, small, reach, place, lit, platePlace, plateLit, knock) are inert here.
Item {
    id: root

    property string corner: "topLeft"
    property color fill: Theme.role("frame_primary")
    property int arm: 0
    property int drop: Theme.geometry("R")
    property string label
    property int labelSize: Math.min(20, Math.round(Theme.geometry("h") * 0.72))   // the most it is drawn at
    // For a label that counts: the mono face, whose digits are all one width, so it does not
    // shift as it ticks, squeezed a little sideways.
    property bool labelMono: false
    readonly property real labelSqueeze: labelMono ? 0.84 : 1
    // Shown dimmed before the label, such as a leading zero on a counter.
    property string labelLead: ""
    readonly property int labelPad: Theme.geometry("g") * (labelMono ? 3 : 1)

    readonly property bool flipX: corner.endsWith("Right")
    readonly property bool flipY: corner.startsWith("bottom")
    readonly property int sideW: Theme.geometry("W")
    readonly property int barH: Theme.geometry("h")
    readonly property int outerR: Theme.geometry("R")
    readonly property int innerR: Theme.geometry("r")
    readonly property bool chamfer: Theme.geometry("chamfer") > 0
    readonly property int lane: Math.round(barH * 0.19)
    readonly property int large: Math.round(barH * 0.40)
    readonly property int small: barH - 2 * lane - large - 3
    readonly property int reach: barH + Math.min(24, drop - 12)
    property real place: 0
    readonly property real lit: Theme.conduit ? Surge.boost(place) : 0
    property real platePlace: 0
    readonly property real plateLit: Theme.conduit ? Surge.near(platePlace) : 0
    readonly property real knock: 0

    function locate() {
        const at = mapToItem(null, flipX ? width : 0, flipY ? height : 0);
        place = Surge.place(at.x + (QsWindow.window?.screen?.x ?? 0), at.y);
        const mid = labelItem.mapToItem(null, labelItem.width / 2, labelItem.height / 2);
        platePlace = Surge.place(mid.x + (QsWindow.window?.screen?.x ?? 0), mid.y);
    }

    // The L, as two rectangles: clicks land there, and the window's input mask follows them,
    // so the content corner inside the curve stays with the windows below.
    readonly property Item barHit: barHitArea
    readonly property Item sideHit: sideHitArea

    signal clicked()

    implicitWidth: sideW + arm
    implicitHeight: barH + drop

    Shape {
        id: lines

        // Pixel centres of the bar's inner row and the column's inner edge, and the arc's centre.
        readonly property real edgeY: root.barH - 0.5
        readonly property real edgeX: root.sideW - 0.5
        readonly property real radius: root.outerR
        readonly property real cx: edgeX + radius
        readonly property real cy: edgeY + radius
        readonly property real halo: radius + 6
        // How far round from the side column, in radians, the dim arc and its ticks may run and
        // still stay out of the bar.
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
            strokeColor: Qt.alpha(root.fill, Theme.lookup("hairline", "outline", 0.6))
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
            strokeColor: Qt.alpha(root.fill, Theme.lookup("hairline", "track", 0.24))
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
        id: labelItem

        transform: Scale {         // about the edge the text is aligned to, so that edge stays put
            origin.x: root.flipX ? 0 : labelItem.width
            xScale: root.labelSqueeze
        }

        x: root.flipX ? 0 : root.sideW
        y: root.flipY ? root.drop : 0
        width: root.arm
        height: root.barH
        horizontalAlignment: root.flipX ? Text.AlignLeft : Text.AlignRight
        verticalAlignment: root.labelMono ? Text.AlignVCenter : Text.AlignBottom
        leftPadding: root.labelPad / root.labelSqueeze
        rightPadding: root.labelPad / root.labelSqueeze
        bottomPadding: root.labelMono ? 0 : Math.round(Theme.geometry("g") / 2)
        textFormat: root.labelLead ? Text.StyledText : Text.PlainText
        text: root.labelLead ? "<font color=\"" + Qt.darker(root.fill, 2.2) + "\">" + root.labelLead + "</font>" + root.label
                             : root.label
        color: root.fill
        font.family: root.labelMono ? Theme.font("mono") : Theme.lookup("hairline", "label_font", Theme.displayFamily)
        font.hintingPreference: Font.PreferFullHinting
        font.pixelSize: Math.min(root.labelSize, Theme.lookup("hairline", "label_size", 10))
        font.letterSpacing: root.labelMono ? 0 : 1
        font.weight: root.labelMono ? Font.Medium : Font.Normal
        font.capitalization: Font.AllUppercase
        renderType: Text.NativeRendering
        elide: Text.ElideRight
    }

    MouseArea {
        id: barHitArea

        x: 0
        y: root.flipY ? root.height - root.barH : 0
        width: root.width
        height: root.barH
        onClicked: root.clicked()
    }

    MouseArea {
        id: sideHitArea

        x: root.flipX ? root.width - root.sideW : 0
        y: 0
        width: root.sideW
        height: root.height
        onClicked: root.clicked()
    }
}
