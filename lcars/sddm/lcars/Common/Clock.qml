import QtQuick
import "Format.js" as Format

// Centred time, date and stardate readout. Pure QtQuick; colours and face are properties.
// With `unixTime`, as the frame has under the `labels.time` token "unix", the time is the epoch
// second, counting, in the mono face, and there is no date line. `stardateWord` is the theme's
// `stardate` label; when it is empty there is no stardate, as in the frame's foot bar.
Column {
    id: root

    property string fontFamily: "Antonio"
    property string monoFamily: "monospace"
    property string stardateWord: "Stardate"
    property bool unixTime: false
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
        text: root.unixTime ? String(Math.floor(root.now.getTime() / 1000)) : Format.timeLine(root.now)
        color: root.timeColor
        font.family: root.unixTime ? root.monoFamily : root.fontFamily
        font.hintingPreference: Font.PreferFullHinting
        font.pixelSize: root.unixTime ? Math.round(root.timeSize * 0.6) : root.timeSize
    }

    Text {
        anchors.horizontalCenter: parent.horizontalCenter
        visible: !root.unixTime
        text: Format.dateLine(root.now)
        color: root.dateColor
        font.family: root.fontFamily
        font.hintingPreference: Font.PreferFullHinting
        font.pixelSize: root.dateSize
    }

    Text {
        anchors.horizontalCenter: parent.horizontalCenter
        visible: root.stardateWord !== ""
        text: root.stardateWord.toUpperCase() + " " + Format.stardate(root.now)
        color: root.stardateColor
        font.family: root.fontFamily
        font.hintingPreference: Font.PreferFullHinting
        font.pixelSize: root.stardateSize
    }
}
