import QtQuick
import ".."

// Fixed-height rows described by `entries` ({label, values, labelColor?, valueColor?}).
// Shows as many entries as fit; delegates are reused as entries change.
Item {
    id: root

    property var entries: []
    property int figureChars: 0
    readonly property int rowHeight: 22
    readonly property int rows: Math.max(0, Math.floor(height / rowHeight))

    Column {
        width: parent.width

        Repeater {
            model: root.rows

            ReadoutRow {
                id: row

                required property int index
                readonly property var entry: root.entries[index]

                width: parent.width
                height: root.rowHeight
                figureChars: root.figureChars
                label: entry ? entry.label : ""
                values: entry ? entry.values : []
                labelColor: entry && entry.labelColor ? entry.labelColor : Theme.role("text_label")
                valueColor: entry && entry.valueColor ? entry.valueColor : Theme.role("text_label")
                valueColors: entry && entry.valueColors ? entry.valueColors : []
            }
        }
    }
}
