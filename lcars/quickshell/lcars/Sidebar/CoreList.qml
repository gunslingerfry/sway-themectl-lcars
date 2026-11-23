import QtQuick
import ".."

// Per-thread load in the style of htop: an aggregate row, then one meter row per core
// in two columns, filled top to bottom. cores holds busy percentages; total is the aggregate.
// The rows are made once per core count: a new list of the same length only updates them.
Column {
    id: root

    property var cores: []
    property real total: 0
    readonly property int rowHeight: 20
    readonly property int grout: Theme.geometry("g")
    readonly property int columnGap: 3 * grout
    readonly property int columnWidth: (width - columnGap) / 2

    component CoreRow: Item {
        id: row

        property string label
        property color labelColor: Theme.color("slate")
        property string valueText
        property real level: 0
        property int labelWidth: 24
        property int valueWidth: 38
        property int meterHeight: 8

        height: root.rowHeight

        Text {
            id: labelText

            width: row.labelWidth
            anchors.verticalCenter: parent.verticalCenter
            text: row.label
            color: row.labelColor
            font.family: Theme.displayFamily
            font.hintingPreference: Font.PreferFullHinting
            font.pixelSize: 14
            font.capitalization: Font.AllUppercase
        }

        Text {
            id: value

            width: row.valueWidth
            anchors {
                right: parent.right
                verticalCenter: parent.verticalCenter
            }
            horizontalAlignment: Text.AlignRight
            text: row.valueText
            color: Theme.color("almond")
            font.family: Theme.font("mono")
            font.hintingPreference: Font.PreferFullHinting
            font.pixelSize: 12
        }

        CoreMeter {
            anchors {
                left: labelText.right
                leftMargin: root.grout
                right: value.left
                rightMargin: root.grout
                verticalCenter: parent.verticalCenter
            }
            height: row.meterHeight
            level: row.level
        }
    }

    spacing: 2 * grout

    CoreRow {
        width: root.width
        label: "ALL"
        labelColor: Theme.color("violet")
        valueText: root.total.toFixed(1) + " %"
        valueWidth: 56
        meterHeight: 6
        level: root.total
    }

    Grid {
        flow: Grid.TopToBottom
        rows: Math.ceil(root.cores.length / 2)
        columnSpacing: root.columnGap
        rowSpacing: root.grout

        Repeater {
            model: root.cores.length

            CoreRow {
                required property int index
                readonly property real busy: root.cores[index] ?? 0

                width: root.columnWidth
                label: index
                valueText: Math.round(busy) + " %"
                level: busy
            }
        }
    }
}
