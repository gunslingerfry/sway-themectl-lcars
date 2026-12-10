import QtQuick
import ".."

// Pill naming a card. Width follows the text unless the owner sets one.
// In a theme with plates (Theme.plates) it is a plate: square, dark, outlined and lettered in its colour.
Rectangle {
    id: root

    property string text
    property color fill: Theme.role("focus")

    implicitWidth: label.implicitWidth + implicitHeight
    implicitHeight: Theme.geometry("h") - Theme.geometry("g")
    radius: Theme.plates ? 2 : height / 2
    color: Theme.plates ? Qt.rgba(fill.r * 0.14, fill.g * 0.14, fill.b * 0.14, 1) : fill
    border.width: Theme.plates ? 1 : 0
    border.color: fill

    PopupText {
        id: label

        anchors.centerIn: parent
        width: Math.min(implicitWidth, root.width - root.height)
        elide: Text.ElideRight
        horizontalAlignment: Text.AlignHCenter
        text: root.text
        color: Theme.plates ? Qt.lighter(root.fill, 1.2) : Theme.role("text_on_color")
    }
}
