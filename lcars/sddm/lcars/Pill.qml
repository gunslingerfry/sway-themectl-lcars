import QtQuick

// Flat LCARS pill: radius is half the height, fill brightens to hoverFill under the pointer.
Rectangle {
    id: root

    property string text
    property string fontFamily: "Antonio"
    property int fontSize: 26
    property color fill: "#eb943a"
    property color hoverFill: "#fcc19f"
    property color labelColor: "#000000"

    signal clicked

    implicitWidth: label.implicitWidth + height
    implicitHeight: 52
    radius: height / 2
    color: pointer.containsMouse ? hoverFill : fill

    Text {
        id: label

        anchors.centerIn: parent
        text: root.text
        color: root.labelColor
        font.family: root.fontFamily
        font.pixelSize: root.fontSize
        font.capitalization: Font.AllUppercase
    }

    MouseArea {
        id: pointer

        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: root.clicked()
    }
}
