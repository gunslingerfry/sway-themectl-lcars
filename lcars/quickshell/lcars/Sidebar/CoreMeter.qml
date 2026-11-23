import QtQuick
import ".."

// Pill meter on a black track. level is 0..100; the fill turns warning at warnAt and urgent at critAt.
// In a conduit theme it is a row of segments instead.
Rectangle {
    id: root

    property real level: 0
    property real warnAt: 70
    property real critAt: 90
    readonly property real fraction: Math.max(0, Math.min(1, level / 100))

    implicitHeight: 8
    radius: height / 2
    color: Theme.conduit ? "transparent" : Theme.color("black")
    border.width: Theme.conduit ? 0 : 1
    border.color: Theme.color("slate")

    SegmentMeter {
        visible: Theme.conduit
        anchors.fill: parent
        fraction: root.fraction
        warnAt: root.warnAt / 100
        critAt: root.critAt / 100
    }

    Rectangle {
        visible: !Theme.conduit
        x: root.border.width
        y: root.border.width
        width: (root.width - 2 * root.border.width) * root.fraction
        height: root.height - 2 * root.border.width
        radius: height / 2
        color: root.level >= root.critAt ? Theme.role("urgent") : root.level >= root.warnAt ? Theme.role("warning") : Theme.color("almond")
    }
}
