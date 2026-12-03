import QtQuick
import QtQuick.Shapes

// A soft round glow centred on the item's origin, fading to nothing at `radius`, breathing at a
// pace set by `phase` (0..1). Takes its colour as a property, so it needs no theme.
Shape {
    id: root

    property real radius: 14
    property color tone: "#66ff99"
    property real strength: 0.7
    property real phase: 0
    property bool running: true     // false holds the glow still
    property bool steady: false     // true shows the glow at full strength, unbreathing

    width: 0
    height: 0
    opacity: steady ? 1 : 0.6 + 0.3 * phase

    SequentialAnimation on opacity {
        running: root.visible && root.running && !root.steady
        loops: Animation.Infinite

        NumberAnimation { to: 1; duration: 1700 + 2800 * root.phase; easing.type: Easing.InOutSine }
        NumberAnimation { to: 0.4; duration: 1700 + 2800 * root.phase; easing.type: Easing.InOutSine }
    }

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
