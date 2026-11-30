import QtQuick

// Single-line inline reply: a black pill with a lilac outline and a send pill.
Item {
    id: root

    property string placeholder

    signal submitted(string text)

    implicitHeight: Theme.geometry("h")

    Rectangle {
        anchors {
            left: parent.left
            right: send.left
            rightMargin: Theme.geometry("g")
            verticalCenter: parent.verticalCenter
        }
        height: parent.height
        radius: height / 2
        color: Theme.color("black")
        border.width: Theme.geometry("border")
        border.color: Theme.color("lilac")

        TextInput {
            id: input

            anchors {
                fill: parent
                leftMargin: parent.height / 2
                rightMargin: parent.height / 2
            }
            verticalAlignment: TextInput.AlignVCenter
            color: Theme.color("almond")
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
