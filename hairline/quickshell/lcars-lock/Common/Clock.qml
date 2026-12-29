import QtQuick
import "Format.js" as Format

// Hairline theme: centred time, date and stardate readout. The time in the display face at
// `timeWeight` (light, thin strokes as the frame's lines are), a ruled scale under it, a hairline
// at `track` opacity with a tick every 12 px and a bright mark at its middle, then the date and the
// stardate as wide labels in `labelFamily`, the stardate under the theme's word for it, or not at
// all when that word is empty.
// Pure QtQuick; colours and faces are properties.
// Keeps the members of lcars-lock/Common/Clock.qml and its `unixTime` mode: the epoch second,
// counting, in the mono face, and no date line. New: `labelFamily`, `stardateWord`, `timeWeight`,
// and `track`.
Column {
    id: root

    property string fontFamily: "Antonio"
    property string monoFamily: "monospace"
    property string labelFamily: fontFamily
    property string stardateWord: "Stardate"
    property bool unixTime: false
    property color timeColor: "#fcc19f"
    property color dateColor: "#f5f6fa"
    property color stardateColor: "#fcc19f"
    property int timeSize: 180
    property int dateSize: 40
    property int stardateSize: 32
    property int timeWeight: Font.Normal
    property real track: 0.24
    property date now: new Date()

    spacing: 0

    Timer {
        interval: 1000
        running: true
        repeat: true
        onTriggered: root.now = new Date()
    }

    Text {
        id: time

        anchors.horizontalCenter: parent.horizontalCenter
        text: root.unixTime ? String(Math.floor(root.now.getTime() / 1000)) : Format.timeLine(root.now)
        color: root.timeColor
        font.family: root.unixTime ? root.monoFamily : root.fontFamily
        font.hintingPreference: Font.PreferFullHinting
        font.pixelSize: root.unixTime ? Math.round(root.timeSize * 0.6) : root.timeSize
        font.weight: root.unixTime ? Font.Normal : root.timeWeight
    }

    // The scale under the time.
    Item {
        anchors.horizontalCenter: parent.horizontalCenter
        width: Math.round(time.implicitWidth * 1.1 / 12) * 12 + 1
        height: 18

        Rectangle {
            y: 8
            width: parent.width
            height: 1
            color: Qt.alpha(root.timeColor, root.track)
        }

        Repeater {
            model: Math.floor(parent.width / 12) + 1

            Rectangle {
                required property int index

                x: index * 12
                y: index % 5 === 0 ? 2 : 5
                width: 1
                height: index % 5 === 0 ? 7 : 4
                color: Qt.alpha(root.timeColor, index % 5 === 0 ? 0.6 : root.track)
            }
        }

        Rectangle {
            x: Math.round(parent.width / 2) - 1
            y: 1
            width: 2
            height: 14
            color: root.timeColor
        }
    }

    Item {
        visible: !root.unixTime
        width: 1
        height: Math.round(root.dateSize * 0.8)
    }

    Text {
        anchors.horizontalCenter: parent.horizontalCenter
        visible: !root.unixTime
        text: Format.dateLine(root.now)
        color: root.dateColor
        font.family: root.labelFamily
        font.hintingPreference: Font.PreferFullHinting
        font.pixelSize: root.dateSize
        font.letterSpacing: Math.round(root.dateSize / 4)
        renderType: Text.NativeRendering
    }

    Item {
        visible: root.stardateWord !== ""
        width: 1
        height: Math.round(root.stardateSize * 0.8)
    }

    Text {
        anchors.horizontalCenter: parent.horizontalCenter
        visible: root.stardateWord !== ""
        text: root.stardateWord.toUpperCase() + " " + Format.stardate(root.now)
        color: root.stardateColor
        font.family: root.labelFamily
        font.hintingPreference: Font.PreferFullHinting
        font.pixelSize: root.stardateSize
        font.letterSpacing: Math.round(root.stardateSize / 4)
        renderType: Text.NativeRendering
    }
}
