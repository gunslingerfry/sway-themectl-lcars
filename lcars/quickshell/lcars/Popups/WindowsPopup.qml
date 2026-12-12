import QtQuick
import Quickshell
import "../Frame"
import "../Modules"
import ".."
import "../Modules/Windows.js" as Windows

// The card of a windows block in list mode: every window (WindowList), under its workspace's
// number and label, a line each with its icon (Modules/WindowIcon), its title, and its
// application's name; the active window's line is marked down its near edge. A click on a line
// goes to that window and shuts the card unless it is pinned. A list taller than half the screen
// scrolls. The lines are Windows.cardLines'.
CardOverlay {
    id: root

    kind: "windows"
    readonly property var windows: WindowList.windows
    readonly property var lines: Windows.cardLines(windows)
    // The lines by their keys: the list's model is the keys, so that a line that stays keeps its item.
    readonly property var lineByKey: {
        const map = {};
        lines.forEach(line => map[line.key] = line);
        return map;
    }
    readonly property int lineHeight: 28
    readonly property int headingHeight: 26
    readonly property int iconSize: 20
    readonly property int listY: pillHeight + grout
    readonly property int maxListHeight: Math.round((anchorItem?.screen?.height ?? screen?.height ?? 1080) / 2)     // its block's screen, wherever a moved card lies
    readonly property int listHeight: Math.max(lineHeight, Math.min(column.implicitHeight, maxListHeight))

    anchorItem: PopupState.cardAnchor(kind, home)
    visible: PopupState.isOpen(kind) && anchorItem !== null
    placement: anchorItem?.mirrored ? "left" : "beside"
    cardWidth: 460
    cardHeight: 4 * grout + listY + listHeight
    displaySeconds: 30
    onDismissed: PopupState.hide(kind)
    onVisibleChanged: {
        if (visible && spot === null) {     // a moved card coming onto this screen keeps the place it shares
            list.contentY = 0;
        }
    }

    Shared {
        kind: root.kind
        name: "scroll"
        value: list.contentY
        shown: root.visible
        window: root
        onTaken: v => list.contentY = v
    }

    TitlePill {
        text: Theme.relabel("Windows") + "  " + root.windows.length
    }

    PopupText {
        y: root.listY
        width: parent.width
        height: root.lineHeight
        visible: root.windows.length === 0
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
        text: "No windows"
        color: Theme.role("text_dim")
    }

    Flickable {
        id: list

        y: root.listY
        width: parent.width
        height: root.listHeight
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        contentHeight: column.implicitHeight

        Column {
            id: column

            width: list.width

            Repeater {
                model: ScriptModel {
                    values: root.lines.map(line => line.key)
                }

                Item {
                    id: line

                    required property string modelData       // the line's key
                    readonly property var entry: root.lineByKey[modelData] ?? null
                    readonly property bool heading: entry?.position === undefined
                    readonly property var win: heading ? null : root.windows[entry.position] ?? null
                    readonly property bool current: win?.focused === true
                    readonly property color lit: current ? Theme.role("focus") : Theme.role("text_label")

                    width: column.width
                    height: heading ? root.headingHeight : root.lineHeight

                    // A workspace's heading: its number and its label, over a rule.
                    Row {
                        visible: line.heading
                        anchors {
                            left: parent.left
                            bottom: rule.top
                            bottomMargin: 2
                        }
                        height: root.headingHeight - root.grout
                        spacing: root.grout

                        PopupText {
                            anchors.verticalCenter: parent.verticalCenter
                            text: line.entry?.number ?? ""
                            color: Theme.color("lilac")
                            font.pixelSize: 16
                        }

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            visible: text !== ""
                            text: line.entry?.label ?? ""
                            textFormat: Text.PlainText
                            color: Theme.color("lilac")
                            font.family: Theme.nerdFamily
                            font.hintingPreference: Font.PreferFullHinting
                            font.pixelSize: 16
                        }
                    }

                    Rectangle {
                        id: rule

                        visible: line.heading
                        anchors {
                            left: parent.left
                            right: parent.right
                            bottom: parent.bottom
                            bottomMargin: root.grout / 2
                        }
                        height: 1
                        color: Theme.color("lilac")
                        opacity: 0.5
                    }

                    // Lit a little under the pointer: the line answers a click.
                    Rectangle {
                        visible: !line.heading
                        anchors.fill: parent
                        radius: 2
                        color: Theme.role("text_body")
                        opacity: tap.containsMouse ? 0.07 : 0
                    }

                    // The active window's mark.
                    Rectangle {
                        visible: line.current
                        width: 3
                        height: parent.height
                        color: Theme.role("focus")
                    }

                    MouseArea {
                        id: tap

                        anchors.fill: parent
                        enabled: line.win !== null
                        hoverEnabled: true
                        onClicked: {
                            WindowList.goTo(line.win);
                            if (!root.pinned) {
                                PopupState.hide(root.kind);
                            }
                        }
                    }

                    WindowIcon {
                        id: icon

                        visible: !line.heading
                        x: root.grout + 3
                        anchors.verticalCenter: parent.verticalCenter
                        win: line.win
                        ink: line.lit
                        size: root.iconSize
                    }

                    // The title as the window gives it.
                    Text {
                        visible: !line.heading
                        anchors {
                            left: icon.right
                            leftMargin: root.grout + 2
                            right: app.left
                            rightMargin: root.grout
                            verticalCenter: parent.verticalCenter
                        }
                        text: line.win?.title ?? ""
                        textFormat: Text.PlainText
                        color: line.lit
                        elide: Text.ElideRight
                        maximumLineCount: 1
                        font.family: Theme.font("body")
                        font.hintingPreference: Font.PreferFullHinting
                        font.pixelSize: 15
                    }

                    PopupText {
                        id: app

                        visible: !line.heading
                        anchors {
                            right: parent.right
                            rightMargin: root.grout
                            verticalCenter: parent.verticalCenter
                        }
                        width: Math.min(implicitWidth, parent.width / 3)
                        text: line.win ? WindowList.appName(line.win.appId) : ""
                        textFormat: Text.PlainText
                        color: Theme.role("text_dim")
                        elide: Text.ElideRight
                        font.pixelSize: 15
                    }
                }
            }
        }
    }

    ScrollFade {
        flickable: list
        atBottom: false
        shade: root.cardColor
    }

    ScrollFade {
        flickable: list
        shade: root.cardColor
    }
}
