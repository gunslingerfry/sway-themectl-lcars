import QtQuick
import QtQuick.Shapes
import ".."

// Hairline theme: the launcher card, which the command menus share. Its face is the ground colour
// at 92% with the panel outline and a bright bracket at each corner; down the strip where the base
// draws its bracket runs a ticked rail. Then the search pill and the result list, or the notice
// when there is nothing to list.
// Keeps the members, signals, functions, Rectangle root, and content inset of
// lcars/Launcher/LauncherPanel.qml: its height is fixed to the content so the owner can centre the
// card for the full list and let it grow downward. The conduit members (bare, tilt, spine, hang,
// barHeight, strike, strikeX, strikeY) keep the base's values, and nothing is drawn for them.
Rectangle {
    id: root

    property var results: []
    property alias text: pill.text
    property alias active: pill.active
    property alias prompt: pill.prompt
    property alias plain: pill.plain
    property string notice: "NO MATCHES"
    property int cardWidth: 760
    readonly property int maxRows: 10
    readonly property int grout: Theme.geometry("g")
    readonly property int pad: 2 * grout
    readonly property int borderWidth: Theme.geometry("border")
    readonly property int bracketWidth: 36
    readonly property bool bare: Theme.conduit
    readonly property color tone: Theme.role("frame_primary")
    readonly property real tilt: bare ? -0.5 : 0
    readonly property int spine: Theme.geometry("h")
    readonly property int hang: 20
    readonly property int barHeight: Theme.geometry("h")
    property var strike: ({})
    readonly property real strikeX: strike.x ?? -120
    readonly property real strikeY: strike.y ?? 40
    readonly property int arm: Math.max(2, Math.min(Theme.lookup("hairline", "bracket", 12), Math.floor(width / 2), Math.floor(height / 2)))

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
    radius: 0
    color: Qt.alpha(Theme.role("bg"), 0.92)
    border.width: borderWidth
    border.color: Qt.alpha(tone, Theme.lookup("hairline", "outline", 0.6))

    MouseArea {
        anchors.fill: parent
    }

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

    // The bracket's strip, empty but for the rail: a hairline with a tick every 8 px, longer every
    // fourth, between the corner brackets.
    Item {
        id: bracket

        anchors {
            left: parent.left
            top: parent.top
            bottom: parent.bottom
            margins: root.borderWidth
        }
        width: root.bracketWidth

        Shape {
            id: rail

            readonly property real lineX: Math.round(root.bracketWidth * 0.6) + 0.5
            readonly property real railTop: root.arm + 6
            readonly property real railBottom: bracket.height - root.arm - 6

            anchors.fill: parent
            preferredRendererType: Shape.CurveRenderer

            ShapePath {
                fillColor: "transparent"
                strokeColor: Qt.alpha(root.tone, Theme.lookup("hairline", "track", 0.24))
                strokeWidth: 1
                capStyle: ShapePath.FlatCap

                PathMultiline {
                    paths: {
                        const out = [[Qt.point(rail.lineX, rail.railTop), Qt.point(rail.lineX, rail.railBottom)]];
                        for (let y = rail.railTop + 4, i = 0; y < rail.railBottom - 3; y += 8, i++) {
                            const length = i % 4 === 0 ? 9 : 5;
                            out.push([Qt.point(rail.lineX - length, Math.round(y) + 0.5), Qt.point(rail.lineX, Math.round(y) + 0.5)]);
                        }
                        return out;
                    }
                }
            }
        }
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
            textFormat: Text.PlainText
            verticalAlignment: Text.AlignVCenter
            horizontalAlignment: Text.AlignHCenter
            color: Theme.role("text_dim")
            font.family: Theme.displayFamily
            font.hintingPreference: Font.PreferFullHinting
            font.pixelSize: Theme.font("size_label")
        }
    }
}
