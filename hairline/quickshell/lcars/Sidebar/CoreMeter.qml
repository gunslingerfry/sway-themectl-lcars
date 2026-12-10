import QtQuick
import ".."

// Hairline theme: a tick bar for one core or sensor (see SegmentMeter). level is 0..100; the
// ticks turn warning past warnAt and urgent past critAt.
// Keeps the members and the Rectangle root of lcars/Sidebar/CoreMeter.qml; the root draws nothing.
Rectangle {
    id: root

    property real level: 0
    property real warnAt: 70
    property real critAt: 90
    readonly property real fraction: Math.max(0, Math.min(1, level / 100))

    implicitHeight: 8
    color: "transparent"

    SegmentMeter {
        anchors.fill: parent
        fraction: root.fraction
        warnAt: root.warnAt / 100
        critAt: root.critAt / 100
        lit: Theme.role("frame_primary")
    }
}
