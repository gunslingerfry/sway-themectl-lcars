import QtQuick
import QtQuick.Layouts
import ".."

// One mounted filesystem: mount point on the left, used percent (or used / size with `amounts`) on
// the right, thin meter beneath.
// The path loses its head, not its tail, when it does not fit. The meter turns warning at warnAt and urgent at critAt.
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
            color: Theme.blockInk
            elide: Text.ElideLeft
            font.family: Theme.displayFamily
            font.hintingPreference: Font.PreferFullHinting
            font.pixelSize: 16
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
        visible: Theme.conduit
        y: header.implicitHeight + root.gap
        width: parent.width
        height: root.meterHeight
        fraction: root.fraction
        warnAt: root.warnAt / 100
        critAt: root.critAt / 100
    }

    Rectangle {
        visible: !Theme.conduit
        y: header.implicitHeight + root.gap
        width: parent.width
        height: root.meterHeight
        radius: height / 2
        color: Theme.color("black")

        Rectangle {
            width: Math.max(parent.height, parent.width * root.fraction)
            height: parent.height
            radius: height / 2
            color: root.percent >= root.critAt ? Theme.role("urgent") : root.percent >= root.warnAt ? Theme.role("warning") : Theme.role("active")
        }
    }
}
