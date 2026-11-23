import QtQuick
import ".."

// "NAME value" pairs in a row for {name, value} entries: dim names, almond values.
Row {
    id: root

    property alias model: items.model
    readonly property int grout: Theme.geometry("g")

    spacing: grout * 3

    Repeater {
        id: items

        Row {
            required property var modelData

            spacing: root.grout

            PopupText {
                text: modelData.name
                color: Theme.role("text_dim")
            }

            PopupText {
                text: modelData.value
            }
        }
    }
}
