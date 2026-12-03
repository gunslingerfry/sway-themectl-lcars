import QtQuick
import "../Frame"
import ".."

// One gauge cell: thin pill meter on top, "NAME reading" label in the bottom corner.
// level is 0..100, or NaN for no reading: an empty meter that raises no alarm. The block turns
// warning past warnAt and urgent past critAt: above them while `rising`, below them otherwise,
// for a gauge where low is bad.
Block {
    id: root

    property color baseFill
    property string name
    property string reading
    property real level: 0
    property real warnAt: 70
    property real critAt: 90
    property bool rising: true
    readonly property int meterHeight: 12
    readonly property real fraction: isFinite(level) ? Math.max(0, Math.min(1, level / 100)) : 0

    FontMetrics {
        id: labelMetrics

        font.family: Theme.displayFamily
        font.hintingPreference: Font.PreferFullHinting
        font.pixelSize: root.labelSize
    }

    label: Theme.relabel(name) + " " + reading
    // A NaN threshold never trips, and a NaN level trips none.
    fill: (rising ? level > critAt : level < critAt) ? Theme.role("urgent")
        : (rising ? level > warnAt : level < warnAt) ? Theme.role("warning") : baseFill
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
        rising: root.rising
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
