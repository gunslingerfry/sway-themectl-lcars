import QtQuick
import ".."

// Label and value pairs, `across` to a line, filled line by line: `facts` is [{ label, value }].
// Labels go through the theme's `relabel`.
Grid {
    id: root

    property var facts: []
    property int across: 2
    readonly property int textSize: 16

    columns: across
    columnSpacing: 2 * Theme.geometry("g")
    rowSpacing: Theme.geometry("g")

    Repeater {
        model: root.facts

        Item {
            required property var modelData

            width: (root.width - (root.across - 1) * root.columnSpacing) / root.across
            height: valueText.implicitHeight

            Text {
                text: Theme.relabel(parent.modelData.label)
                textFormat: Text.PlainText
                color: Theme.color("violet")
                font.family: Theme.displayFamily
                font.hintingPreference: Font.PreferFullHinting
                font.pixelSize: root.textSize
                font.capitalization: Font.AllUppercase
            }

            Text {
                id: valueText

                anchors.right: parent.right
                text: parent.modelData.value
                textFormat: Text.PlainText
                color: Theme.color("almond")
                font.family: Theme.displayFamily
                font.hintingPreference: Font.PreferFullHinting
                font.pixelSize: root.textSize
            }
        }
    }
}
