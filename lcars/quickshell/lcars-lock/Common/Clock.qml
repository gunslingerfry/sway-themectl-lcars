import QtQuick
import "Format.js" as Format

// Centred time, date and stardate readout. Pure QtQuick; colours and face are properties.
Column {
    id: root

    property string fontFamily: "Antonio"
    property color timeColor: "#fcc19f"
    property color dateColor: "#f5f6fa"
    property color stardateColor: "#fcc19f"
    property int timeSize: 180
    property int dateSize: 40
    property int stardateSize: 32
    property date now: new Date()

    spacing: 0

    Timer {
        interval: 1000
        running: true
        repeat: true
        onTriggered: root.now = new Date()
    }

    Text {
        anchors.horizontalCenter: parent.horizontalCenter
        text: Format.timeLine(root.now)
        color: root.timeColor
        font.family: root.fontFamily
        font.hintingPreference: Font.PreferFullHinting
        font.pixelSize: root.timeSize
    }

    Text {
        anchors.horizontalCenter: parent.horizontalCenter
        text: Format.dateLine(root.now)
        color: root.dateColor
        font.family: root.fontFamily
        font.hintingPreference: Font.PreferFullHinting
        font.pixelSize: root.dateSize
    }

    Text {
        anchors.horizontalCenter: parent.horizontalCenter
        text: "STARDATE " + Format.stardate(root.now)
        color: root.stardateColor
        font.family: root.fontFamily
        font.hintingPreference: Font.PreferFullHinting
        font.pixelSize: root.stardateSize
    }
}
