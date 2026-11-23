import QtQuick
import "../Frame"
import ".."

// One gauge cell: thin pill meter on top, "NAME reading" label in the bottom corner.
// level is 0..100. The block turns warning above warnAt and urgent above critAt.
Block {
    id: root

    property color baseFill
    property string name
    property string reading
    property real level: 0
    property real warnAt: 70
    property real critAt: 90
    readonly property int meterHeight: 12
    readonly property real fraction: Math.max(0, Math.min(1, level / 100))

    FontMetrics {
        id: labelMetrics

        font.family: Theme.displayFamily
        font.hintingPreference: Font.PreferFullHinting
        font.pixelSize: root.labelSize
    }

    label: Theme.relabel(name) + " " + reading
    fill: level > critAt ? Theme.role("urgent") : level > warnAt ? Theme.role("warning") : baseFill   // NaN thresholds never trip
    implicitHeight: 2 * padding + meterHeight + labelMetrics.height

    SegmentMeter {
        visible: Theme.conduit
        x: root.padding
        y: root.padding
        width: parent.width - 2 * root.padding
        height: root.meterHeight
        fraction: root.fraction
        warnAt: root.warnAt / 100
        critAt: root.critAt / 100
    }

    Rectangle {
        visible: !Theme.conduit
        x: root.padding
        y: root.padding
        width: parent.width - 2 * root.padding
        height: root.meterHeight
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
