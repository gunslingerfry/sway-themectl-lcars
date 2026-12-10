import QtQuick
import QtQuick.Layouts
import ".."

// Hairline theme: one mounted filesystem, mount point on the left, used percent (or used / size
// with `amounts`) on the right, and a tick bar beneath that turns warning at warnAt and urgent at
// critAt. The path loses its head, not its tail, when it does not fit.
// Keeps the members of lcars/Sidebar/DiskRow.qml.
Item {
    id: root

    property string target
    property int percent: 0
    property string used
    property string size
    property bool amounts: false
    property int warnAt: 85
    property int critAt: 95
    readonly property int meterHeight: 8
    readonly property int gap: 3
    readonly property real fraction: Math.max(0, Math.min(1, percent / 100))

    implicitHeight: header.implicitHeight + gap + meterHeight

    RowLayout {
        id: header

        width: parent.width
        spacing: Theme.geometry("g")

        Text {
            text: root.target
            textFormat: Text.PlainText
            color: Theme.blockInk
            elide: Text.ElideLeft
            font.family: Theme.displayFamily
            font.hintingPreference: Font.PreferFullHinting
            font.pixelSize: Theme.lookup("hairline", "label_size", 10) + 2
            font.letterSpacing: 1
            font.capitalization: Font.AllUppercase
            Layout.fillWidth: true
        }

        Text {
            text: root.amounts ? root.used + " / " + root.size : root.percent + "%"
            color: Theme.blockInk
            font.family: Theme.font("mono")
            font.hintingPreference: Font.PreferFullHinting
            font.pixelSize: 12
        }
    }

    SegmentMeter {
        y: header.implicitHeight + root.gap
        width: parent.width
        height: root.meterHeight
        fraction: root.fraction
        warnAt: root.warnAt / 100
        critAt: root.critAt / 100
        lit: Theme.role("frame_primary")
    }
}
