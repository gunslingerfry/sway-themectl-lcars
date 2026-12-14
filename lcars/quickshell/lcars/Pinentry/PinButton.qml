import QtQuick
import ".."
import "../Popups"

// A button of the card: the theme's title pill, lettered with a text from outside the frame as
// plain text. Lit while it has the keys; Enter, Return, or Space presses it, as a click does.
TitlePill {
    id: root

    property string label
    property color tone: Theme.color("lilac")

    signal pressed()

    fill: activeFocus ? Theme.role("focus") : tone
    implicitWidth: Math.max(word.implicitWidth + implicitHeight, 3 * implicitHeight)
    activeFocusOnTab: true
    Keys.onReturnPressed: root.pressed()
    Keys.onEnterPressed: root.pressed()
    Keys.onSpacePressed: root.pressed()

    PopupText {
        id: word

        anchors.centerIn: parent
        width: Math.min(implicitWidth, root.width - root.height)
        elide: Text.ElideRight
        horizontalAlignment: Text.AlignHCenter
        textFormat: Text.PlainText
        text: root.label
        color: Theme.plates ? Qt.lighter(root.fill, 1.2) : Theme.role("text_on_color")
    }

    MouseArea {
        anchors.fill: parent
        onClicked: root.pressed()
    }
}
