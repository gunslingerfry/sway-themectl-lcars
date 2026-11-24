import QtQuick
import QtQuick.Shapes
import ".."

// A cracked bare screen, laid over the screen's face: a fracture runs in from one top corner,
// with a small dead patch in the corner itself. `pick` (0..1) chooses the corner and how far the
// fracture reaches and falls, so screens with different picks crack differently. `size` scales
// it, for a screen much larger than a sidebar block. `tone` is the live screen's colour.
Shape {
    id: crack

    property color tone: Theme.role("frame_primary")
    property real pick: 0.5
    property real size: 1
    readonly property bool fromRight: pick * 10 % 1 < 0.5        // which top corner it starts from
    readonly property real reach: Math.min(width * 0.55, size * (30 + 70 * (pick * 37 % 1)))
    readonly property real fall: Math.min(height * 0.8, size * (18 + 60 * (pick * 53 % 1)))

    // Mirror x for a crack from the right corner.
    function px(d) { return fromRight ? width - d : d; }

    preferredRendererType: Shape.CurveRenderer

    ShapePath {      // the dead corner, border included: unlit, its edge only faintly there
        strokeWidth: 1
        strokeColor: Qt.alpha(crack.tone, 0.2)
        fillColor: Qt.rgba(0.01, 0.02, 0.01, 1)
        startX: crack.px(0)
        startY: 0

        PathLine { x: crack.px(crack.reach * 0.5); y: 0 }
        PathLine { x: crack.px(crack.reach * 0.32); y: crack.fall * 0.2 }
        PathLine { x: crack.px(crack.reach * 0.18); y: crack.fall * 0.16 }
        PathLine { x: crack.px(0); y: crack.fall * 0.42 }
        PathLine { x: crack.px(0); y: 0 }
    }

    ShapePath {      // the main fracture, corner patch to the far end
        fillColor: "transparent"
        strokeColor: Qt.alpha(Qt.lighter(crack.tone, 1.4), 0.75)
        strokeWidth: 1
        startX: crack.px(crack.reach * 0.5)
        startY: 0

        PathLine { x: crack.px(crack.reach * 0.32); y: crack.fall * 0.2 }
        PathLine { x: crack.px(crack.reach * 0.52); y: crack.fall * 0.38 }
        PathLine { x: crack.px(crack.reach * 0.44); y: crack.fall * 0.6 }
        PathLine { x: crack.px(crack.reach * 0.78); y: crack.fall * 0.8 }
        PathLine { x: crack.px(crack.reach); y: crack.fall }
        PathMove { x: crack.px(crack.reach * 0.32); y: crack.fall * 0.2 }
        PathLine { x: crack.px(crack.reach * 0.18); y: crack.fall * 0.16 }
        PathLine { x: crack.px(0); y: crack.fall * 0.42 }
    }

    ShapePath {      // finer branches
        fillColor: "transparent"
        strokeColor: Qt.alpha(Qt.lighter(crack.tone, 1.2), 0.4)
        strokeWidth: 1
        startX: crack.px(crack.reach * 0.52)
        startY: crack.fall * 0.38

        PathLine { x: crack.px(crack.reach * 0.82); y: crack.fall * 0.3 }
        PathLine { x: crack.px(crack.reach * 0.96); y: crack.fall * 0.42 }
        PathMove { x: crack.px(crack.reach * 0.44); y: crack.fall * 0.6 }
        PathLine { x: crack.px(crack.reach * 0.2); y: crack.fall * 0.74 }
    }
}
