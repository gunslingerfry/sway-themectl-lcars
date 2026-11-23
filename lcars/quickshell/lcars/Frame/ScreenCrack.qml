import QtQuick
import QtQuick.Shapes
import ".."

// A cracked screen, laid over a small bare screen or plate: past a jagged break near one end
// the panel is dead, border included, so whatever sits there shows only in part. Fine fracture
// lines run from the break. `tone` is the live screen's colour. The break's depth, its slant, and
// where the fractures leave it all come from `seed`, so two cracks with different seeds differ.
Shape {
    id: root

    property color tone: Theme.role("frame_primary")
    property real seed: 0.5
    property bool fromLeft: false      // break the left end instead of the right
    property real reach: -1            // px the break sits in from the edge; negative picks one from the seed

    function noise(n) {
        const v = Math.sin(n * 12.9898 + seed * 78.233) * 43758.5453;
        return v - Math.floor(v);
    }

    readonly property real depth: reach >= 0 ? reach : 16 + 26 * noise(1)   // how far in from the edge the break sits
    // The break runs at a slant: it meets the top and bottom edges at different distances from the
    // end, and between them it only kinks a little off the straight line.
    readonly property real kink: Math.min(depth * 0.2, 1.5 + 3 * noise(2))
    readonly property bool leanIn: noise(23) < 0.5                       // whether the top or the bottom is the deeper end
    readonly property real near: depth * (0.35 + 0.3 * noise(3))
    readonly property real far: depth * (1.0 + 0.5 * noise(4))
    readonly property real upper: leanIn ? far : near
    readonly property real lower: leanIn ? near : far

    function at(fraction, wobble) {
        return upper + (lower - upper) * fraction + kink * (wobble - 0.5) * 2;
    }

    // The break, top to bottom: x as distance from the end, y as a fraction of the height.
    readonly property var cut: [
        { "d": upper, "y": 0 },
        { "d": at(0.2, noise(5)), "y": 0.2 },
        { "d": at(0.42, noise(6)), "y": 0.42 },
        { "d": at(0.6, noise(8)), "y": 0.6 },
        { "d": at(0.8, noise(10)), "y": 0.8 },
        { "d": lower, "y": 1 }
    ]
    readonly property int liveFrom: 1 + Math.floor(3 * noise(13))     // which corner the live-side fracture leaves
    readonly property int deadFrom: 1 + Math.floor(3 * noise(14))

    function cx(i) { return width - cut[i].d; }
    function cy(i) { return height * cut[i].y; }

    preferredRendererType: Shape.CurveRenderer
    transform: Scale {
        origin.x: root.width / 2
        xScale: root.fromLeft ? -1 : 1
    }

    ShapePath {      // the dead area, border included: unlit, its edge only faintly there
        strokeWidth: 1
        strokeColor: Qt.alpha(root.tone, 0.2)
        fillColor: Qt.rgba(0.01, 0.02, 0.01, 1)
        startX: root.cx(0)
        startY: root.cy(0)

        PathLine { x: root.cx(1); y: root.cy(1) }
        PathLine { x: root.cx(2); y: root.cy(2) }
        PathLine { x: root.cx(3); y: root.cy(3) }
        PathLine { x: root.cx(4); y: root.cy(4) }
        PathLine { x: root.cx(5); y: root.cy(5) }
        PathLine { x: root.width; y: root.height }
        PathLine { x: root.width; y: 0 }
        PathLine { x: root.cx(0); y: 0 }
    }

    ShapePath {      // the break itself, catching the light
        fillColor: "transparent"
        strokeColor: Qt.alpha(Qt.lighter(root.tone, 1.4), 0.8)
        strokeWidth: 1
        startX: root.cx(0)
        startY: root.cy(0)

        PathLine { x: root.cx(1); y: root.cy(1) }
        PathLine { x: root.cx(2); y: root.cy(2) }
        PathLine { x: root.cx(3); y: root.cy(3) }
        PathLine { x: root.cx(4); y: root.cy(4) }
        PathLine { x: root.cx(5); y: root.cy(5) }
    }

    ShapePath {      // two fractures: one into the live side, one across the dead side
        fillColor: "transparent"
        strokeColor: Qt.alpha(Qt.lighter(root.tone, 1.2), 0.45)
        strokeWidth: 1
        startX: root.cx(root.liveFrom)
        startY: root.cy(root.liveFrom)

        PathLine { x: root.cx(root.liveFrom) - 7 - 8 * root.noise(15); y: root.cy(root.liveFrom) + root.height * (root.noise(16) - 0.5) * 0.3 }
        PathLine { x: root.cx(root.liveFrom) - 14 - 12 * root.noise(17); y: root.cy(root.liveFrom) + root.height * (root.noise(18) - 0.5) * 0.4 }
        PathMove { x: root.cx(root.deadFrom); y: root.cy(root.deadFrom) }
        PathLine { x: root.cx(root.deadFrom) + 6 + 6 * root.noise(19); y: root.cy(root.deadFrom) + root.height * (root.noise(20) - 0.5) * 0.3 }
        PathLine { x: Math.min(root.width - 2, root.cx(root.deadFrom) + 12 + 10 * root.noise(21)); y: root.cy(root.deadFrom) + root.height * (root.noise(22) - 0.5) * 0.4 }
    }
}
