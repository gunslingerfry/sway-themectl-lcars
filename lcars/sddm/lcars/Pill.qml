import QtQuick

// Flat LCARS pill: radius is half the height, fill brightens to hoverFill under the pointer.
// `plate` draws it as the frame draws a pill in a conduit theme: square, dark inside, outlined
// and lettered in its colour.
Rectangle {
    id: root

    property string text
    property string fontFamily: "Antonio"
    property int fontSize: 26
    property color fill: "#eb943a"
    property color hoverFill: "#fcc19f"
    property color labelColor: "#000000"
    property bool plate: false
    readonly property color tone: pointer.containsMouse ? hoverFill : fill

    signal clicked

    implicitWidth: label.implicitWidth + height
    implicitHeight: 52
    radius: plate ? 2 : height / 2
    color: plate ? Qt.rgba(tone.r * 0.14, tone.g * 0.14, tone.b * 0.14, 1) : tone
    border.width: plate ? 1 : 0
    border.color: tone

    Text {
        id: label

        anchors.centerIn: parent
        text: root.text
        color: root.plate ? Qt.lighter(root.tone, 1.2) : root.labelColor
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
