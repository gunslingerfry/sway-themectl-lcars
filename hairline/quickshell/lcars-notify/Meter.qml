import QtQuick

// Hairline theme: a tick bar, as the frame's Sidebar/SegmentMeter.qml draws one. A hairline
// baseline with 2 px ticks every 5 px, the ticks up to `fraction` lit in `fill`, the rest at
// `hairline.track` opacity. A fraction above zero always lights the first tick.
// Keeps the members of lcars-notify/Meter.qml: `fraction` is clamped to 0..1, and the implicit
// size is the base's.
Rectangle {
    id: root

    property real fraction: 0
    property color fill: Theme.color("orange")
    readonly property int inset: Theme.geometry("border")
    readonly property int pitch: 5
    readonly property int count: Math.max(1, Math.floor((width + 3) / pitch))
    readonly property real track: Theme.lookup("hairline", "track", 0.24)
    readonly property real clamped: Math.max(0, Math.min(1, fraction))

    implicitHeight: Theme.geometry("g") + 2 * inset
    implicitWidth: 120
    radius: 0
    color: "transparent"

    Rectangle {
        y: root.height - height
        width: root.width
        height: 1
        color: Qt.alpha(root.fill, root.track)
    }

    Repeater {
        model: root.count

        Rectangle {
            required property int index
            readonly property bool on: index < Math.round(root.clamped * root.count) || (index === 0 && root.clamped > 0)

            x: index * root.pitch
            width: 2
            height: root.height
            color: on ? root.fill : Qt.alpha(root.fill, root.track)
        }
    }
}
