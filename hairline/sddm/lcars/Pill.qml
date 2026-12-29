import QtQuick
import "Common"

// Hairline theme: a login screen button, a square-cornered box outlined and lettered in its colour,
// as the frame's Frame/Pill.qml draws one. Under the pointer it takes `hoverFill`, a full outline,
// and a wash of that colour. `alarm` hatches it, the mark this theme gives anything in alarm.
// Keeps the members of lcars/sddm/lcars/Pill.qml, which PowerPill extends; `labelColor` and `plate`
// are inert here. New: `alarm`, `ground` (the colour it stands on, so the wallpaper's lines do
// not run through its text), and `letterSpacing`.
Rectangle {
    id: root

    property string text
    property string fontFamily: "Michroma"
    property int fontSize: 12
    property color fill: "#a9dbe8"
    property color hoverFill: "#e9f6f9"
    property color labelColor: "#000000"
    property bool plate: false
    property bool alarm: false
    property color ground: "#04070a"
    property real letterSpacing: fontSize / 8
    readonly property color tone: pointer.containsMouse ? hoverFill : fill

    signal clicked

    implicitWidth: Math.ceil(label.implicitWidth) + height
    implicitHeight: 32
    radius: 0
    color: Qt.tint(Qt.alpha(ground, 0.85), Qt.alpha(tone, pointer.containsMouse ? 0.24 : 0))
    border.width: 1
    border.color: Qt.alpha(tone, pointer.containsMouse || alarm ? 1 : 0.75)

    Hatch {
        visible: root.alarm
        anchors {
            fill: parent
            margins: 1
        }
        tone: root.tone
    }

    Text {
        id: label

        anchors.centerIn: parent
        text: root.text
        textFormat: Text.PlainText
        color: root.tone
        font.family: root.fontFamily
        font.hintingPreference: Font.PreferFullHinting
        font.pixelSize: root.fontSize
        font.letterSpacing: root.letterSpacing
        font.capitalization: Font.AllUppercase
        renderType: Text.NativeRendering
    }

    MouseArea {
        id: pointer

        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: root.clicked()
    }
}
