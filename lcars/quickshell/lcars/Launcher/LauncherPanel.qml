import QtQuick
import ".."

// The launcher card, which the command menus share: orange bracket, search pill, and the result list,
// or the notice when there is nothing to list.
// Its height is fixed to the content so the owner can centre the card for the full list and let it grow downward.
Rectangle {
    id: root

    property var results: []
    property alias text: pill.text
    property alias active: pill.active
    property alias prompt: pill.prompt
    property string notice: "NO MATCHES"
    property int cardWidth: 760
    readonly property int maxRows: 10
    readonly property int grout: Theme.geometry("g")
    readonly property int pad: 2 * grout
    readonly property int borderWidth: Theme.geometry("border")
    readonly property int bracketWidth: 36

    // Card height with `rows` result rows.
    function heightFor(rows) {
        return 2 * borderWidth + 3 * pad + pill.implicitHeight + rows * (list.rowHeight + grout) - grout;
    }

    function focusInput() {
        pill.focusInput();
    }

    signal launched(var result)
    signal cancelled()

    width: cardWidth
    height: heightFor(Math.max(1, Math.min(results.length, maxRows)))
    radius: 12
    color: Theme.color("black")
    border.width: borderWidth
    border.color: Theme.color("orange")

    MouseArea {
        anchors.fill: parent
    }

    Rectangle {
        id: bracket

        anchors {
            left: parent.left
            top: parent.top
            bottom: parent.bottom
            margins: root.borderWidth
        }
        width: root.bracketWidth
        color: Theme.color("orange")
        topLeftRadius: root.radius - root.borderWidth
        bottomLeftRadius: root.radius - root.borderWidth
    }

    Column {
        anchors {
            left: bracket.right
            right: parent.right
            top: parent.top
            margins: root.borderWidth + root.pad
            leftMargin: root.pad
        }
        spacing: root.pad

        SearchPill {
            id: pill

            width: parent.width
            onMoved: delta => list.move(delta)
            onAccepted: root.launched(list.current)
            onCancelled: root.cancelled()
        }

        AppList {
            id: list

            visible: root.results.length > 0
            width: parent.width
            visibleRows: root.maxRows
            results: root.results
            onActivated: result => root.launched(result)
        }

        Text {
            visible: !list.visible
            width: parent.width
            height: list.rowHeight
            text: root.notice
            verticalAlignment: Text.AlignVCenter
            horizontalAlignment: Text.AlignHCenter
            color: Theme.role("text_dim")
            font.family: Theme.displayFamily
            font.hintingPreference: Font.PreferFullHinting
            font.pixelSize: Theme.font("size_label")
        }
    }
}
