import QtQuick
import QtQuick.Shapes
import ".."

// Hairline theme: a ring gauge. A faint 1 px track circle, a heavy 4 px value arc from twelve
// o'clock clockwise over a faint halo, with a bright mark across the track at its end, short
// ticks every 30 degrees outside the track, and notches across the track at the warning and
// critical thresholds, with their zones faintly tinted along it (past them while `rising`, below
// them otherwise). Any value above zero shows at least `stub` of the ring. New in this theme; it
// has no base file. fraction, warnAt, and critAt are 0..1; a NaN fraction draws an empty ring,
// a NaN threshold none.
Shape {
    id: root

    property real fraction: NaN
    property real warnAt: NaN
    property real critAt: NaN
    property bool rising: true
    property color tone: Theme.role("frame_primary")
    readonly property real track: Theme.lookup("hairline", "track", 0.24)

    readonly property real size: Math.max(0, Math.min(width, height))
    readonly property real cx: width / 2
    readonly property real cy: height / 2
    readonly property real tickLength: Math.max(2, Math.round(size * 0.06))
    readonly property real outer: size / 2 - 0.5                 // the ticks' outer end
    readonly property real radius: outer - tickLength - 2         // the track
    readonly property real stub: 0.035
    readonly property real shown: !isFinite(fraction) || fraction <= 0 ? 0 : Math.max(stub, Math.min(1, fraction))
    readonly property real warnMark: isFinite(warnAt) && warnAt >= 0 && warnAt <= 1 ? warnAt : NaN
    readonly property real critMark: isFinite(critAt) && critAt >= 0 && critAt <= 1 ? critAt : NaN

    // Degrees clockwise from twelve o'clock to the point at `at` (0..1) round the ring, in the
    // angle convention PathAngleArc uses (0 is three o'clock).
    function angle(at) {
        return -90 + 360 * at;
    }

    // A radial segment at `at` round the ring, from radius r0 to r1.
    function spoke(at, r0, r1) {
        const a = angle(at) * Math.PI / 180;
        return [Qt.point(cx + r0 * Math.cos(a), cy + r0 * Math.sin(a)), Qt.point(cx + r1 * Math.cos(a), cy + r1 * Math.sin(a))];
    }

    // Where a zone starts and how far round it runs, or nothing for an unset threshold.
    function zone(from, to) {
        return isFinite(from) && isFinite(to) && to > from ? { "start": angle(from), "sweep": 360 * (to - from) } : { "start": 0, "sweep": 0 };
    }

    readonly property var warnZone: rising ? zone(warnMark, isFinite(critMark) ? critMark : 1) : zone(isFinite(critMark) ? critMark : 0, warnMark)
    readonly property var critZone: rising ? zone(critMark, 1) : zone(0, critMark)

    preferredRendererType: Shape.CurveRenderer

    ShapePath {         // the track
        fillColor: "transparent"
        strokeColor: Qt.alpha(root.tone, root.track)
        strokeWidth: 1

        PathAngleArc {
            centerX: root.cx
            centerY: root.cy
            radiusX: root.radius
            radiusY: root.radius
            startAngle: 0
            sweepAngle: 360
        }
    }

    ShapePath {         // the warning zone, along the track
        fillColor: "transparent"
        strokeColor: root.warnZone.sweep > 0 ? Qt.alpha(Theme.role("warning"), 0.55) : "transparent"
        strokeWidth: 1
        capStyle: ShapePath.FlatCap

        PathAngleArc {
            centerX: root.cx
            centerY: root.cy
            radiusX: root.radius
            radiusY: root.radius
            startAngle: root.warnZone.start
            sweepAngle: root.warnZone.sweep
        }
    }

    ShapePath {         // the critical zone, along the track
        fillColor: "transparent"
        strokeColor: root.critZone.sweep > 0 ? Qt.alpha(Theme.role("urgent"), 0.6) : "transparent"
        strokeWidth: 1
        capStyle: ShapePath.FlatCap

        PathAngleArc {
            centerX: root.cx
            centerY: root.cy
            radiusX: root.radius
            radiusY: root.radius
            startAngle: root.critZone.start
            sweepAngle: root.critZone.sweep
        }
    }

    ShapePath {         // the value's halo
        fillColor: "transparent"
        strokeColor: root.shown > 0 ? Qt.alpha(root.tone, 0.14) : "transparent"
        strokeWidth: 9
        capStyle: ShapePath.FlatCap

        PathAngleArc {
            centerX: root.cx
            centerY: root.cy
            radiusX: root.radius - 1.5
            radiusY: root.radius - 1.5
            startAngle: -90
            sweepAngle: 360 * root.shown
        }
    }

    ShapePath {         // the value
        fillColor: "transparent"
        strokeColor: root.shown > 0 ? root.tone : "transparent"
        strokeWidth: 4
        capStyle: ShapePath.FlatCap

        PathAngleArc {
            centerX: root.cx
            centerY: root.cy
            radiusX: root.radius - 1.5
            radiusY: root.radius - 1.5
            startAngle: -90
            sweepAngle: 360 * root.shown
        }
    }

    ShapePath {         // the mark at the value's end
        fillColor: "transparent"
        strokeColor: root.shown > 0 ? root.tone : "transparent"
        strokeWidth: 2
        capStyle: ShapePath.FlatCap

        PathMultiline {
            paths: [root.spoke(root.shown, root.radius - 6, root.radius + 3)]
        }
    }

    ShapePath {         // ticks every 30 degrees, outside the track
        fillColor: "transparent"
        strokeColor: Qt.alpha(root.tone, 0.45)
        strokeWidth: 1
        capStyle: ShapePath.FlatCap

        PathMultiline {
            paths: {
                const out = [];
                for (let i = 0; i < 12; i++) {
                    out.push(root.spoke(i / 12, root.outer - root.tickLength, root.outer));
                }
                return out;
            }
        }
    }

    ShapePath {         // the warning notch
        fillColor: "transparent"
        strokeColor: Theme.role("warning")
        strokeWidth: 2
        capStyle: ShapePath.FlatCap

        PathMultiline {
            paths: isFinite(root.warnMark) ? [root.spoke(root.warnMark, root.radius - 4, root.radius + 2)] : []
        }
    }

    ShapePath {         // the critical notch
        fillColor: "transparent"
        strokeColor: Theme.role("urgent")
        strokeWidth: 2
        capStyle: ShapePath.FlatCap

        PathMultiline {
            paths: isFinite(root.critMark) ? [root.spoke(root.critMark, root.radius - 4, root.radius + 2)] : []
        }
    }
}
