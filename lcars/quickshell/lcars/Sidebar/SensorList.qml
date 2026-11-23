import QtQuick
import ".."

// Readings as label, pill meter, and value, in `across` columns filled top to bottom.
// readings holds { label, value, max?, level?, detail? }; the meter fills toward `full` (or the
// reading's own max) unless the reading carries its own level (0..100), turning warning at warnAt
// and urgent at critAt, both in percent of that scale. unit is appended to the rounded value and
// detail follows it. A label too long for its column loses its middle, so two that differ only at
// the end stay apart. The rows are made once per count: a new list of the same length only
// updates them.
Grid {
    id: root

    property var readings: []
    property string unit: "°"
    property real full: 100
    property real warnAt: 70
    property real critAt: 90
    readonly property int rowHeight: 20
    readonly property int grout: Theme.geometry("g")
    readonly property int columnGap: 3 * grout
    property int across: 2            // columns; one gives each reading the full width
    readonly property int columnWidth: (width - (across - 1) * columnGap) / across
    property int labelWidth: 64
    property int valueWidth: 56

    flow: Grid.TopToBottom
    rows: Math.ceil(root.readings.length / root.across)
    columnSpacing: columnGap
    rowSpacing: grout

    Repeater {
        model: root.readings.length

        Item {
            id: row

            required property int index
            readonly property var modelData: root.readings[index] ?? ({})
            readonly property real scale: modelData.max > 0 ? modelData.max : root.full

            width: root.columnWidth
            height: root.rowHeight

            Text {
                id: labelText

                width: root.labelWidth
                anchors.verticalCenter: parent.verticalCenter
                text: row.modelData.label ?? ""
                color: Theme.color("slate")
                elide: Text.ElideMiddle
                font.family: Theme.displayFamily
                font.hintingPreference: Font.PreferFullHinting
                font.pixelSize: 14
                font.capitalization: Font.AllUppercase
            }

            Text {
                id: valueText

                width: root.valueWidth
                anchors {
                    right: parent.right
                    verticalCenter: parent.verticalCenter
                }
                horizontalAlignment: Text.AlignRight
                text: Math.round(row.modelData.value) + root.unit + (row.modelData.detail ? " · " + row.modelData.detail : "")
                color: Theme.color("almond")
                font.family: Theme.font("mono")
                font.hintingPreference: Font.PreferFullHinting
                font.pixelSize: 12
            }

            CoreMeter {
                anchors {
                    left: labelText.right
                    leftMargin: root.grout
                    right: valueText.left
                    rightMargin: root.grout
                    verticalCenter: parent.verticalCenter
                }
                height: 8
                level: row.modelData.level ?? 100 * row.modelData.value / row.scale
                warnAt: root.warnAt
                critAt: root.critAt
            }
        }
    }
}
