import QtQuick
import "Hair"

// Hairline theme: single-line inline reply. A square-cornered field outlined in lilac, bright in
// the focus colour while it has the keys, with a 2 px mark at its left end, and a Send box.
// Keeps the members of lcars-notify/ReplyField.qml: `placeholder`, submitted(text), and the
// implicit height.
Item {
    id: root

    property string placeholder

    signal submitted(string text)

    implicitHeight: Theme.geometry("h")

    Rectangle {
        id: box

        readonly property color tone: input.activeFocus ? Theme.role("focus") : Theme.color("lilac")

        anchors {
            left: parent.left
            right: send.left
            rightMargin: Theme.geometry("g")
            verticalCenter: parent.verticalCenter
        }
        height: parent.height
        radius: 0
        color: Qt.alpha(Theme.role("bg"), 0.6)
        border.width: Theme.lookup("hairline", "line", 1)
        border.color: Qt.alpha(tone, input.activeFocus ? 1 : Theme.lookup("hairline", "outline", 0.6))

        Rectangle {
            width: 2
            height: parent.height
            color: box.tone
        }

        TextInput {
            id: input

            anchors {
                fill: parent
                leftMargin: Theme.geometry("g") + 2
                rightMargin: Theme.geometry("g")
            }
            verticalAlignment: TextInput.AlignVCenter
            color: Theme.role("text_body")
            selectionColor: Theme.role("focus")
            selectedTextColor: Theme.role("text_on_color")
            font.family: Theme.font("body")
            font.hintingPreference: Font.PreferFullHinting
            font.pixelSize: Theme.font("size_body") + 2
            clip: true
            onAccepted: root.submitted(text)

            Text {
                visible: !input.text && !input.activeFocus
                anchors.verticalCenter: parent.verticalCenter
                text: root.placeholder
                textFormat: Text.PlainText
                color: Theme.role("text_dim")
                font: input.font
            }
        }
    }

    Pill {
        id: send

        anchors.right: parent.right
        height: parent.height
        text: "Send"
        fill: Theme.color("lilac")
        onClicked: root.submitted(input.text)
    }
}
