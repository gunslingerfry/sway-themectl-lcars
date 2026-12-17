import QtQuick
import "../Popups"
import ".."

// A card's tabs, one for each entry of `tabs` by its `name`, side by side; `current` is the index of
// the chosen one, and a click on a tab sends chosen(index). Drawn as the cards' pills, the chosen one
// in the focus colour and the others in the inactive one, or in a theme with plates (Theme.plates)
// as plates, the chosen one lit and the others outlined in the dim text colour.
Row {
    id: root

    property var tabs: []
    property int current: 0
    property int tabHeight: Theme.geometry("h") - Theme.geometry("g")
    property int textSize: 16

    signal chosen(int index)

    spacing: Math.round(Theme.geometry("g") / 2)

    Repeater {
        model: root.tabs

        Rectangle {
            id: tab

            required property var modelData
            required property int index
            readonly property bool on: index === root.current
            readonly property color ink: on ? Theme.role("focus") : tap.containsMouse ? Theme.role("hover") : Theme.plates ? Theme.role("text_dim") : Theme.role("inactive")

            width: label.implicitWidth + height
            height: root.tabHeight
            radius: Theme.plates ? 2 : height / 2
            color: !Theme.plates ? ink : on ? Qt.rgba(ink.r * 0.3, ink.g * 0.3, ink.b * 0.3, 1) : "transparent"
            border.width: Theme.plates ? 1 : 0
            border.color: ink

            PopupText {
                id: label

                anchors.centerIn: parent
                text: Theme.relabel(tab.modelData.name)
                color: !Theme.plates ? Theme.role("text_on_color") : tab.on ? Qt.lighter(tab.ink, 1.2) : tab.ink
                font.pixelSize: root.textSize
            }

            MouseArea {
                id: tap

                anchors.fill: parent
                hoverEnabled: true
                onClicked: root.chosen(tab.index)
            }
        }
    }
}
