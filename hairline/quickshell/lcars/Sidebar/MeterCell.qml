import QtQuick
import "../Frame"
import ".."

// Hairline theme: one gauge cell, a ring gauge on the side away from the label, the meter's NAME
// as the label in the bottom corner, and the reading in the display face beside the ring,
// centred on it. A cell too short for a ring shows a tick bar along
// its top instead. level is 0..100, or NaN for no reading: an empty ring that raises no alarm.
// The block turns warning past warnAt and urgent past critAt: above them while `rising`, below
// them otherwise, for a gauge where low is bad. alarmLevel is what they are measured against: the
// level unless the owner gives another, and it is not held to 0..100. In a narrow cell, as in a
// sidebar row, the ring shrinks to leave a reading of 100 its full size. `note` is a second,
// smaller line under the reading, shown where the ring leaves it room.
// Keeps the members of lcars/Sidebar/MeterCell.qml; its implicit height grows to `hairline.ring`.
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
    // Its one line on a strip, beside `level`. `root.reading`: the bare name is the Text below.
    readonly property string line: (Theme.relabel(name) + " " + root.reading).trim()

    FontMetrics {
        id: labelMetrics

        font.family: Theme.lookup("hairline", "label_font", Theme.displayFamily)
        font.hintingPreference: Font.PreferFullHinting
        font.pixelSize: root.labelSize
    }

    label: Theme.relabel(name)
    // A NaN threshold never trips, and a NaN level trips none.
    fill: (rising ? alarmLevel > critAt : alarmLevel < critAt) ? Theme.role("urgent")
        : (rising ? alarmLevel > warnAt : alarmLevel < warnAt) ? Theme.role("warning") : baseFill
    // At least the base's height, and tall enough for the theme's ring.
    implicitHeight: Math.max(2 * padding + meterHeight + labelMetrics.height, 2 * padding + Theme.lookup("hairline", "ring", 54))

    TextMetrics {
        id: widest

        font.family: Theme.displayFamily
        font.pixelSize: Theme.lookup("hairline", "reading_size", 22)
        text: root.reading.replace(/\d+/, "100")
    }

    Item {
        id: gauge

        readonly property int most: Math.min(root.height - 2 * root.padding, Math.floor(root.width / 2), Theme.lookup("hairline", "ring_max", 60),
            Math.max(28, Math.floor(root.width - 3 * root.padding - widest.advanceWidth)))
        // A ring that would reach over the label, as in a narrow cell with a short reading, stops above it.
        readonly property int ring: most > root.width - 3 * root.padding - root.labelItem.width
            ? Math.min(most, Math.floor(root.height - 2 * root.padding - root.labelHeight)) : most
        readonly property bool fits: ring >= 24
        readonly property bool noted: fits && root.note !== "" && reading.height + noteText.implicitHeight <= ring

        anchors.fill: parent

        RingGauge {
            visible: gauge.fits
            x: root.mirrored ? parent.width - width - root.padding : root.padding
            y: root.padding
            width: gauge.ring
            height: gauge.ring
            fraction: isFinite(root.level) ? root.fraction : NaN
            warnAt: root.warnAt / 100
            critAt: root.critAt / 100
            rising: root.rising
            tone: root.tone
        }

        Text {
            id: reading

            visible: gauge.fits
            x: root.mirrored ? root.padding : gauge.ring + 2 * root.padding
            width: parent.width - gauge.ring - 3 * root.padding
            y: root.padding + (gauge.ring - height - (gauge.noted ? noteText.implicitHeight : 0)) / 2
            text: root.reading
            textFormat: Text.PlainText
            horizontalAlignment: root.mirrored ? Text.AlignRight : Text.AlignLeft
            color: root.tone
            font.family: Theme.displayFamily
            font.pixelSize: Theme.lookup("hairline", "reading_size", 22)
            fontSizeMode: Text.HorizontalFit
            minimumPixelSize: 12
            elide: Text.ElideRight
        }

        Text {
            id: noteText

            visible: gauge.noted
            x: reading.x
            y: reading.y + reading.height
            width: reading.width
            text: root.note
            textFormat: Text.PlainText
            horizontalAlignment: reading.horizontalAlignment
            color: Theme.role("text_dim")
            font.family: Theme.lookup("hairline", "label_font", Theme.displayFamily)
            font.pixelSize: Math.max(9, Math.round(Theme.lookup("hairline", "reading_size", 22) * 0.5))
            font.capitalization: Font.AllUppercase
            elide: Text.ElideRight
        }

        // The tick bar stands in only where the cell is too short for a ring, so it is not built otherwise.
        Loader {
            active: !gauge.fits
            x: root.padding
            y: root.padding
            width: parent.width - 2 * root.padding
            height: root.meterHeight

            sourceComponent: SegmentMeter {
                fraction: root.fraction
                alarm: root.alarmLevel / 100
                warnAt: root.warnAt / 100
                critAt: root.critAt / 100
                rising: root.rising
                lit: root.tone
            }
        }
    }
}
