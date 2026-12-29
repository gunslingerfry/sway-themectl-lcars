import QtQuick
import QtQuick.Shapes

// Hairline theme: 1 px diagonal hatching over its whole box, the alarm mark. A copy of the
// frame's Frame/Hatch.qml, which this config cannot import, made pure QtQuick like the other
// Common files. Lines run bottom-left to top-right, `spacing` px apart along the edges.
Shape {
    id: root

    property color tone: "#ff5630"
    property int spacing: 6
    property real strength: 0.25

    // One segment per line, cut to the box.
    readonly property var lines: {
        const out = [];
        const w = width;
        const h = height;
        if (w <= 0 || h <= 0 || spacing < 2) {
            return out;
        }
        for (let c = spacing; c < w + h; c += spacing) {
            out.push([
                c <= h ? Qt.point(0, c) : Qt.point(c - h, h),
                c <= w ? Qt.point(c, 0) : Qt.point(w, c - w)
            ]);
        }
        return out;
    }

    preferredRendererType: Shape.CurveRenderer

    ShapePath {
        fillColor: "transparent"
        strokeColor: Qt.alpha(root.tone, root.strength)
        strokeWidth: 1
        capStyle: ShapePath.FlatCap

        PathMultiline {
            paths: root.lines
        }
    }
}
