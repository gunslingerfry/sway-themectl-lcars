import QtQuick

// Rounded label that doubles as a button when clicked() is connected.
Rectangle {
    id: root

    property string text
    property color fill: Theme.color("butterscotch")
    property int labelSize: Theme.font("size_label") - 4
    property bool interactive: true

    signal clicked()

    implicitHeight: Theme.geometry("h")
    implicitWidth: label.implicitWidth + height
    radius: height / 2
    color: interactive && mouse.containsMouse ? Theme.role("hover") : fill

    Text {
        id: label

        anchors.centerIn: parent
        text: root.text
        textFormat: Text.PlainText      // a pill may hold a sender's words: an app name, an action
        color: Theme.role("text_on_color")
        font.family: Theme.displayFamily
        font.hintingPreference: Font.PreferFullHinting
        font.pixelSize: root.labelSize
        font.capitalization: Font.AllUppercase
    }

    MouseArea {
        id: mouse

        anchors.fill: parent
        enabled: root.interactive
        hoverEnabled: true
        onClicked: root.clicked()
    }
}
