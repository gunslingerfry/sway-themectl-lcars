import QtQuick
import "../Sidebar"
import ".."
import "Rows.js" as Rows

// Hairline theme: a block's level on its strip piece (Frame/StripStack.qml) as the theme's tick
// bar, lit in `tone`, the colour of the piece it lies on. `level` is 0..100, or NaN for none,
// which shows nothing.
// Keeps the members of lcars/Frame/LevelBar.qml.
Item {
    id: root

    property real level: NaN
    property color tone
    readonly property real fraction: Rows.stripLevel(level)

    visible: isFinite(level)

    SegmentMeter {
        anchors.fill: parent
        fraction: root.fraction
        lit: root.tone
    }
}
