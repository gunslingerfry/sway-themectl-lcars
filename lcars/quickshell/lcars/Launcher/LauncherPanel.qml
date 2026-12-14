import QtQuick
import "../Frame"
import ".."

// The launcher card, which the command menus share: orange bracket, search pill, and the result list,
// or the notice when there is nothing to list.
// Its height is fixed to the content so the owner can centre the card for the full list and let it grow downward.
// In a conduit theme the card is a bare screen like the sidebar's: knocked a little askew, struck
// and cracked (near its top right corner, unless `strike` says otherwise), with scanlines, and
// hung by flex ducts on a spine of its own. The spine runs the height of the card's parent between
// the header's ductwork and the footer's, so the card is plumbed in wherever it sits.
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
    readonly property int hang: 20              // gap between the spine and the screen, bridged by the flex ducts
    readonly property int barHeight: Theme.geometry("h")
    // Moves and changes the break, so each page that uses the card can be broken differently:
    // { x, y, seed, size, calmFrom, calmTo }, each optional. x and y are px from the left and top,
    // or from the right and bottom when negative; the rest are Frame/ImpactCrack's. Keep the point
    // off the names.
    property var strike: ({})
    readonly property real strikeX: strike.x ?? -120
    readonly property real strikeY: strike.y ?? 40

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
    radius: bare ? 0 : 12
    color: bare ? "transparent" : Theme.color("black")
    border.width: bare ? 0 : borderWidth
    border.color: Theme.color("orange")

    MouseArea {
        anchors.fill: parent
    }

    Loader {
        active: root.bare
        x: -(root.spine + root.hang)
        y: root.barHeight - root.y
        width: root.spine
        height: (root.parent?.height ?? 0) - 2 * root.barHeight

        sourceComponent: Conduit {
            vertical: true
            tone: root.tone
        }
    }

    Repeater {
        model: root.bare ? [0.14, 0.5, 0.86] : []

        FlexDuct {
            required property real modelData
            required property int index
            readonly property int reach: root.hang + Math.round(root.spine * 0.4)

            x: -reach
            y: Math.round(root.height * modelData)
            width: reach + 8        // its end runs under the screen, whose edge leans with the tilt
            height: 10 + 2 * index
            tone: root.tone
            phase: 0.31 * (index + 1)
        }
    }

    Item {
        id: face

        anchors.fill: parent
        rotation: root.tilt
        // A tilted item is drawn to a texture and rotated as one smooth piece, edges included.
        antialiasing: true
        layer.enabled: root.tilt !== 0
        layer.smooth: true
        layer.sourceRect: Qt.rect(-2, -2, width + 4, height + 4)   // a clear rim, so the edge itself is filtered

        Loader {
            anchors.fill: parent
            active: root.bare

            sourceComponent: BareScreen {
                tone: root.tone
                seed: 0.37
                running: root.active
            }
        }

        Rectangle {
            id: bracket

            visible: !root.bare
            anchors {
                left: parent.left
                top: parent.top
                bottom: parent.bottom
                margins: root.borderWidth
            }
            width: root.bare ? 0 : root.bracketWidth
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

        Loader {
            anchors.fill: parent
            active: root.bare
            z: 4

            // By default struck by the end of the entry line, with nothing long down the right-hand
            // side. A point given from the top stays in the top third of a short card, and one
            // given from the bottom in its bottom third.
            sourceComponent: ImpactCrack {
                tone: root.tone
                seed: root.strike.seed ?? 0.52
                size: root.strike.size ?? 1
                impactX: root.strikeX >= 0 ? root.strikeX : width + root.strikeX
                impactY: root.strikeY >= 0 ? Math.min(root.strikeY, height * 0.3) : Math.max(height + root.strikeY, height * 0.7)
                calmFrom: root.strike.calmFrom ?? (root.strike.seed === undefined ? 0.5 : 0)
                calmTo: root.strike.calmTo ?? (root.strike.seed === undefined ? 1.7 : 0)
            }
        }
    }
}
