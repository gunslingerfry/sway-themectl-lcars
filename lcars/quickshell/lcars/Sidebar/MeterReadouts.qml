import QtQuick
import ".."

// Label and value rows for a series summary (current, min, max, avg), with `decimals` places.
Column {
    id: root

    property var summary: ({})
    property string unit
    property int decimals: 0
    readonly property var rows: [
        {
            "label": "now",
            "key": "current"
        },
        {
            "label": "min",
            "key": "min"
        },
        {
            "label": "max",
            "key": "max"
        },
        {
            "label": "avg",
            "key": "avg"
        }
    ]

    readonly property int textSize: 16

    spacing: Theme.geometry("g")

    Repeater {
        model: root.rows

        Item {
            required property var modelData

            width: root.width
            height: valueText.implicitHeight

            Text {
                text: parent.modelData.label
                color: Theme.color("violet")
                font.family: Theme.displayFamily
                font.hintingPreference: Font.PreferFullHinting
                font.pixelSize: root.textSize
                font.capitalization: Font.AllUppercase
            }

            Text {
                id: valueText

                anchors.right: parent.right
                text: (root.decimals > 0 ? (root.summary[parent.modelData.key] ?? 0).toFixed(root.decimals) : Math.round(root.summary[parent.modelData.key] ?? 0)) + root.unit
                color: Theme.color("almond")
                font.family: Theme.displayFamily
                font.hintingPreference: Font.PreferFullHinting
                font.pixelSize: root.textSize
            }
        }
    }
}
