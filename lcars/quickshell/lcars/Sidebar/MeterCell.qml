import QtQuick
import "../Frame"
import ".."

// One gauge cell: thin pill meter on top, "NAME reading" label in the bottom corner.
// level is 0..100, or NaN for no reading: an empty meter that raises no alarm. The block turns
// warning past warnAt and urgent past critAt: above them while `rising`, below them otherwise,
// for a gauge where low is bad. alarmLevel is what they are measured against: the level unless the
// owner gives another, such as a slower average, and it is not held to 0..100. In a cell too narrow
// for the label at Block's size, as in a sidebar row, the label shrinks until it would fit a reading
// of 100. `note` is a second, smaller line, shown in the bottom corner away from the label where it
// fits beside it.
Block {
    id: root

    property color baseFill
    property string name
    property string reading
    property real level: 0
    property real alarmLevel: level
    property string note
    property real warnAt: 70
    property real critAt: 90
    property bool rising: true
    readonly property int meterHeight: 12
    readonly property real fraction: isFinite(level) ? Math.max(0, Math.min(1, level / 100)) : 0
    readonly property string line: (Theme.relabel(name) + " " + reading).trim()   // its one line on a strip, beside `level`

    // The label with a reading of 100, at Block's label size.
    TextMetrics {
        id: widest

        font.family: Theme.displayFamily
        font.hintingPreference: Font.PreferFullHinting
        font.pixelSize: Math.min(21, Math.round(Theme.geometry("h") * 0.75))
        text: Theme.relabel(root.label).replace(/\d+/, "100").toUpperCase()
    }

    FontMetrics {
        id: labelMetrics

        font.family: Theme.displayFamily
        font.hintingPreference: Font.PreferFullHinting
        font.pixelSize: widest.font.pixelSize     // a shrunken label leaves the height as it is
    }

    label: Theme.relabel(name) + " " + reading
    labelSize: {
        const room = width - 2 * padding - 1;
        const full = widest.font.pixelSize;
        return room > 0 && widest.advanceWidth > room ? Math.max(8, Math.floor(full * room / widest.advanceWidth)) : full;
    }
    implicitWidth: widest.advanceWidth + 2 * padding     // not from the label, whose size follows the width
    // A NaN threshold never trips, and a NaN level trips none.
    fill: (rising ? alarmLevel > critAt : alarmLevel < critAt) ? Theme.role("urgent")
        : (rising ? alarmLevel > warnAt : alarmLevel < warnAt) ? Theme.role("warning") : baseFill
    implicitHeight: 2 * padding + meterHeight + labelMetrics.height

    SegmentMeter {
        visible: Theme.conduit
        x: root.padding
        y: root.padding
        width: parent.width - 2 * root.padding
        height: root.meterHeight
        fraction: root.fraction
        alarm: root.alarmLevel / 100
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

    Text {
        visible: root.note !== "" && implicitWidth + 3 * root.padding + root.labelItem.width <= parent.width
        x: root.mirrored ? parent.width - root.padding - implicitWidth : root.padding
        y: root.labelItem.y + root.labelItem.height - height - Math.round(root.labelHeight * 0.12)
        text: root.note
        textFormat: Text.PlainText
        color: root.labelItem.color
        font.family: Theme.displayFamily
        font.hintingPreference: Font.PreferFullHinting
        font.pixelSize: Math.max(9, Math.round(root.labelSize * 0.62))
        font.capitalization: Font.AllUppercase
    }
}
