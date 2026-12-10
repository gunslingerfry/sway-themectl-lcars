import QtQuick
import QtQuick.Layouts
import QtQuick.Shapes

// Hairline theme: the top and bottom bars of the lock screen, drawn as the frame's header and
// footer are: a corner arc at each outer corner (BarElbow), and between them bar pieces that are
// a dim hairline along their top and bottom edges with a bright 2 px tick at each end. The
// top-left corner carries the registry, host, and output in the label face; the top bar ends in
// the status, a small outlined box. Faint ticked rails join the corners down each side, where the
// frame's sidebars stand. The geometry tokens arrive as properties, so the component needs no
// theme.
// Keeps the members of lcars-lock/Common/LockBars.qml. `slate` and `onColor` are inert, as is the
// header sweep (`sweepOn`, `sweepColor`): there is no fill here for a band of light to cross.
// New: `registryName` (the word the base spells "LCARS 47"), `outline` and `track` (the line
// opacities), and `letterSpacing` of the labels.
Item {
    id: root

    property int barH: 28
    property int sideW: 192
    property int outerR: 128
    property int innerR: 64
    property bool chamfer: false
    property int grout: 6
    property string fontFamily: "Antonio"
    property int labelSize: 26
    property string host
    property string output
    property string statusText: "SESSION LOCKED"
    property color primary: "#eb943a"
    property color secondary: "#ea9c72"
    property color tertiary: "#baa4e5"
    property color quaternary: "#8a72a7"
    property color slate: "#52526a"
    property color onColor: "#000000"
    property color statusColor: "#f5f6fa"
    property bool sweepOn: false
    property color sweepColor: "#ffd9a8"
    property string registryName: "LCARS 47"
    property real outline: 0.6
    property real track: 0.24
    property real letterSpacing: 1.5
    // Text on a bar is never taller than the bar allows, as on the frame's bars.
    readonly property int barLabelSize: Math.min(labelSize, Math.round(barH * 0.72))
    readonly property string registry: registryName + " · " + host.toUpperCase() + " · " + output.toUpperCase()

    component Elbow: BarElbow {
        barH: root.barH
        sideW: root.sideW
        outerR: root.outerR
        innerR: root.innerR
        chamfer: root.chamfer
        fontFamily: root.fontFamily
        labelSize: root.barLabelSize
        labelColor: fill
        labelPadding: root.grout
        outline: root.outline
        track: root.track
        letterSpacing: root.letterSpacing
    }

    // A bar piece: dim hairlines along its top and bottom edges, a bright tick at each end.
    component Segment: Item {
        id: piece

        property color color: root.primary

        Layout.preferredHeight: root.barH
        Layout.alignment: Qt.AlignTop

        Rectangle {
            width: parent.width
            height: 1
            color: Qt.alpha(piece.color, 0.3)
        }

        Rectangle {
            y: parent.height - 1
            width: parent.width
            height: 1
            color: Qt.alpha(piece.color, 0.3)
        }

        Repeater {
            model: 2

            Rectangle {
                required property int index

                x: index === 0 ? 0 : piece.width - width
                y: Math.round((piece.height - height) / 2)
                width: 2
                height: Math.max(2, Math.round(root.barH * 0.38))
                color: piece.color
            }
        }
    }

    // The side rails: the corners' vertical hairlines carried on down each side, faint, with a tick
    // outward every 24 px, every fifth longer and brighter, so the bars close into a frame.
    Shape {
        id: rails

        readonly property real railTop: root.barH + root.outerR
        readonly property real railBottom: root.height - root.barH - root.outerR
        readonly property var edges: [root.sideW - 0.5, root.width - root.sideW + 0.5]

        function ticks(major) {
            const out = [];
            if (railBottom <= railTop) {
                return out;
            }
            for (let side = 0; side < 2; side++) {
                const x = edges[side];
                const outward = side === 0 ? -1 : 1;
                if (!major) {
                    out.push([Qt.point(x, railTop), Qt.point(x, railBottom)]);
                }
                for (let y = railTop + 12, i = 0; y < railBottom - 6; y += 24, i++) {
                    if ((i % 5 === 0) === major) {
                        const length = major ? 8 : 4;
                        out.push([Qt.point(x, Math.round(y) + 0.5), Qt.point(x + outward * length, Math.round(y) + 0.5)]);
                    }
                }
            }
            return out;
        }

        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer

        ShapePath {
            fillColor: "transparent"
            strokeColor: Qt.alpha(root.primary, root.track)
            strokeWidth: 1
            capStyle: ShapePath.FlatCap

            PathMultiline {
                paths: rails.ticks(false)
            }
        }

        ShapePath {
            fillColor: "transparent"
            strokeColor: Qt.alpha(root.primary, root.outline)
            strokeWidth: 1
            capStyle: ShapePath.FlatCap

            PathMultiline {
                paths: rails.ticks(true)
            }
        }
    }

    RowLayout {
        anchors {
            top: parent.top
            left: parent.left
            right: parent.right
        }
        spacing: root.grout

        Elbow {
            corner: "topLeft"
            fill: root.primary
            label: root.registry
            Layout.alignment: Qt.AlignTop
        }
        Segment {
            Layout.preferredWidth: 160
            color: root.secondary
        }
        Segment {
            Layout.fillWidth: true
            color: root.tertiary
        }
        Rectangle {
            Layout.preferredHeight: root.barH - root.grout
            Layout.preferredWidth: statusLabel.implicitWidth + root.barH
            Layout.alignment: Qt.AlignTop
            Layout.topMargin: root.grout / 2
            radius: 0
            color: "transparent"
            border.width: 1
            border.color: Qt.alpha(root.statusColor, 0.75)

            Text {
                id: statusLabel

                anchors.centerIn: parent
                text: root.statusText
                textFormat: Text.PlainText
                color: root.statusColor
                font.family: root.fontFamily
                font.hintingPreference: Font.PreferFullHinting
                font.pixelSize: root.barLabelSize
                font.letterSpacing: root.letterSpacing
                font.capitalization: Font.AllUppercase
                renderType: Text.NativeRendering
            }
        }
        Elbow {
            corner: "topRight"
            fill: root.primary
            Layout.alignment: Qt.AlignTop
        }
    }

    RowLayout {
        anchors {
            bottom: parent.bottom
            left: parent.left
            right: parent.right
        }
        spacing: root.grout

        Elbow {
            corner: "bottomLeft"
            fill: root.primary
            Layout.alignment: Qt.AlignBottom
        }
        Segment {
            Layout.preferredWidth: 96
            Layout.alignment: Qt.AlignBottom
            color: root.quaternary
        }
        Segment {
            Layout.fillWidth: true
            Layout.alignment: Qt.AlignBottom
            color: root.secondary
        }
        Segment {
            Layout.preferredWidth: 240
            Layout.alignment: Qt.AlignBottom
            color: root.primary
        }
        Elbow {
            corner: "bottomRight"
            fill: root.primary
            Layout.alignment: Qt.AlignBottom
        }
    }
}
