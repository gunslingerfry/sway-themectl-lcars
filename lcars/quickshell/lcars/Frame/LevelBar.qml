import QtQuick
import "../Sidebar"
import ".."
import "Rows.js" as Rows

// A block's level on its strip piece (Frame/StripStack.qml), drawn as a sidebar meter is: a pill,
// or a bar of segments in a conduit theme. `level` is 0..100, or NaN for none, which shows nothing.
// `tone` is the colour of the piece it lies on.
Item {
    id: root

    property real level: NaN
    property color tone
    readonly property real fraction: Rows.stripLevel(level)

    visible: isFinite(level)

    SegmentMeter {
        visible: Theme.conduit
        anchors.fill: parent
        fraction: root.fraction
    }

    Rectangle {
        visible: !Theme.conduit
        anchors.fill: parent
        radius: height / 2
        color: Theme.color("black")

        Rectangle {
            width: parent.width * root.fraction
            height: parent.height
            radius: height / 2
            color: Theme.role("active")
        }
    }
}
