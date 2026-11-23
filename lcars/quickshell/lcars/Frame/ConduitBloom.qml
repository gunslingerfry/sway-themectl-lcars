import QtQuick
import QtQuick.Shapes
import ".."

// A soft round glow centred on the item's origin: full `strength` at the centre, fading to
// nothing at `radius` with no edge. `squash` flattens it along y (1 = a circle).
Shape {
    id: root

    property real radius: 12
    property color tone: Theme.role("frame_secondary")
    property real strength: 0.7
    property real squash: 1

    width: 0
    height: 0
    transform: Scale { yScale: root.squash }

    ShapePath {
        strokeWidth: -1
        fillGradient: RadialGradient {
            centerX: 0
            centerY: 0
            focalX: 0
            focalY: 0
            centerRadius: root.radius

            GradientStop { position: 0; color: Qt.alpha(Qt.lighter(root.tone, 1.3), root.strength) }
            GradientStop { position: 0.35; color: Qt.alpha(root.tone, root.strength * 0.45) }
            GradientStop { position: 0.7; color: Qt.alpha(root.tone, root.strength * 0.12) }
            GradientStop { position: 1; color: Qt.alpha(root.tone, 0) }
        }

        PathAngleArc {
            centerX: 0
            centerY: 0
            radiusX: root.radius
            radiusY: root.radius
            startAngle: 0
            sweepAngle: 360
        }
    }
}
