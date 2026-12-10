import QtQuick

// Hairline theme: a panel as the frame draws a sidebar block: the ground colour at `ground`
// opacity, a `line` px outline in `tone` at `outline` opacity, and a bright 2 px bracket, `bracket`
// px long, at each corner. Pure QtQuick, like the other Common files: the host passes the theme's
// values in. New in this theme; it has no base file. Children are drawn over the brackets.
Rectangle {
    id: root

    property color tone: "#a9dbe8"
    property color groundColor: "#04070a"
    property real ground: 0.92
    property int line: 1
    property int bracket: 12
    property real outline: 0.6
    readonly property int arm: Math.max(2, Math.min(bracket, Math.floor(width / 2), Math.floor(height / 2)))

    radius: 0
    color: Qt.alpha(groundColor, ground)
    border.width: line
    border.color: Qt.alpha(tone, outline)

    Repeater {
        model: 4

        Item {
            required property int index
            readonly property bool atRight: index % 2 === 1
            readonly property bool atBottom: index > 1

            Rectangle {
                x: parent.atRight ? root.width - width : 0
                y: parent.atBottom ? root.height - height : 0
                width: root.arm
                height: 2
                color: root.tone
            }

            Rectangle {
                x: parent.atRight ? root.width - width : 0
                y: parent.atBottom ? root.height - height : 0
                width: 2
                height: root.arm
                color: root.tone
            }
        }
    }
}
