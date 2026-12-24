import QtQuick
import Quickshell
import "../Frame"
import ".."
import "../Modules/Pipelines.js" as PipelinesLib

// The pipelines block's card: a line per pipeline PipelinesState knows, with a mark in its
// status's colour (Pipelines.js tone()), the last part of its project's path, its merge request's
// title or else its ref, its status, and how long it has run or took. Under it, where the helper
// told them: the stage it is in or failed in with the job (Pipelines.js stageLine()), and under a
// failed one how other people's pipelines of that project fared (othersLine()). The card is 820
// wide, or half its screen where that is less, and never under 460. A click on a line opens the
// pipeline's page, a web address only, and shuts the card unless it is pinned. ASK asks GitLab
// again now, and its glyph turns until the answer is in, in whole turns and one at least. The
// card asks as it opens and while the pointer is over it, as its block does
// (PipelinesState.look()). Signed out, or with no answer, a line under the title says so; with no
// answer it also
// says since when the lines are, and under it is the first line of what the program said, as
// written, for a report. A list taller than half the screen scrolls.
CardOverlay {
    id: root

    kind: "pipelines"
    readonly property var told: PipelinesState.shown
    readonly property string phase: PipelinesState.sum.state      // the helper's state, "" before its first answer
    readonly property var lines: PipelinesLib.rows(told)
    // The lines by their keys: the list's model is the keys, so that a line that stays keeps its item.
    readonly property var lineByKey: {
        const map = {};
        lines.forEach(line => map[line.key] = line);
        return map;
    }
    readonly property string note: phase === "signed_out" ? "Not signed in to GitLab"
        : phase === "no_answer" ? "No answer from GitLab" : phase === "ok" && lines.length === 0 ? "No pipelines" : phase === "" ? "Asking" : ""
    // With no answer: since when the lines are, and why there is none.
    readonly property string since: phase === "no_answer" ? PipelinesLib.clock(told?.kept_at, now) : ""
    readonly property string error: phase === "no_answer" ? String(told?.error ?? "") : ""
    property real now: Date.now() / 1000      // seconds since the epoch, for the lines under way
    readonly property int lineHeight: 28
    readonly property int detailHeight: 20      // a line under a pipeline's own: its stage, the others
    // ASK's glyph turns while GitLab is asked. It stops only as a turn ends, so a quick answer still
    // shows one whole turn and a slow one does not cut a turn short.
    property bool turning: false
    property bool pointerOver: false     // the pointer is on the card; a card that hides is told of no leaving
    readonly property int listY: pillHeight + grout + (note !== "" ? lineHeight : 0) + (error !== "" ? lineHeight : 0)
    readonly property int maxListHeight: Math.round((anchorItem?.screen?.height ?? screen?.height ?? 1080) / 2)     // its block's screen, wherever a moved card lies
    readonly property int listHeight: Math.min(column.implicitHeight, maxListHeight)

    anchorItem: PopupState.cardAnchor(kind, home)
    visible: PopupState.isOpen(kind) && anchorItem !== null
    placement: anchorItem?.mirrored ? "left" : "beside"
    cardWidth: Math.max(460, Math.min(820, Math.round((anchorItem?.screen?.width ?? screen?.width ?? 1920) / 2)))
    cardHeight: 4 * grout + listY + listHeight
    displaySeconds: 30
    onDismissed: PopupState.hide(kind)
    onVisibleChanged: {
        if (visible) {
            if (spot === null) {        // a moved card coming onto this screen keeps the place it shares
                list.contentY = 0;
            }
            now = Date.now() / 1000;
            PipelinesState.look();
        } else {
            pointerOver = false;
        }
    }
    Component.onCompleted: turning = PipelinesState.busy

    Connections {
        target: PipelinesState

        function onBusyChanged() {
            if (PipelinesState.busy) {
                root.turning = true;
            }
        }
    }

    // One tick for each turn of the glyph (Frame/Pill.qml turns it in 900 ms).
    Timer {
        interval: 900
        running: root.turning
        repeat: true
        onTriggered: {
            if (!PipelinesState.busy) {
                root.turning = false;
            }
        }
    }

    // The pointer over the card asks as over the block: once the last ask is `pipelines.hover`
    // seconds old, and so again for as long as it stays.
    HoverHandler {
        onHoveredChanged: root.pointerOver = hovered
    }

    Timer {
        interval: 1000
        running: root.visible && root.pointerOver && PipelinesState.hoverSeconds > 0
        repeat: true
        triggeredOnStart: true
        onTriggered: PipelinesState.look()
    }

    Shared {
        kind: root.kind
        name: "scroll"
        value: list.contentY
        shown: root.visible
        window: root
        onTaken: v => list.contentY = v
    }

    // The times of the lines under way move on while the card shows.
    Timer {
        interval: 15000
        running: root.visible
        repeat: true
        onTriggered: root.now = Date.now() / 1000
    }

    TitlePill {
        text: Theme.relabel("Pipelines") + "  " + root.lines.length
    }

    Pill {
        anchors.right: parent.right
        text: Theme.relabel("ASK")
        detail: "\uf021"        // Nerd Font: two arrows in a ring
        button: true
        busy: root.turning
        fill: Theme.color("lilac")
        onClicked: {
            PipelinesState.ask(false);
            root.keepOpen();
        }
    }

    PopupText {
        y: root.pillHeight + root.grout
        width: parent.width
        height: root.lineHeight
        visible: root.note !== ""
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
        text: Theme.relabel(root.note) + (root.since !== "" ? "  ·  " + Theme.relabel("Rows from") + " " + root.since : "")
        color: Theme.role("text_dim")
        elide: Text.ElideRight
    }

    // What the program said, as written.
    Text {
        y: root.pillHeight + root.grout + root.lineHeight
        width: parent.width
        height: root.lineHeight
        visible: root.error !== ""
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
        text: root.error
        textFormat: Text.PlainText
        color: Theme.role("text_dim")
        elide: Text.ElideRight
        maximumLineCount: 1
        font.family: Theme.font("body")
        font.hintingPreference: Font.PreferFullHinting
        font.pixelSize: 14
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
                    readonly property color mark: Theme.role(PipelinesLib.tone(entry?.status ?? ""))
                    readonly property bool opens: PipelinesLib.openable(entry?.url ?? "")
                    readonly property string where: entry ? PipelinesLib.stageLine(entry) : ""
                    readonly property string others: entry ? PipelinesLib.othersLine(entry) : ""

                    width: column.width
                    height: root.lineHeight + (where !== "" ? root.detailHeight : 0) + (others !== "" ? root.detailHeight : 0)

                    // Lit a little under the pointer: the line answers a click.
                    Rectangle {
                        anchors.fill: parent
                        radius: 2
                        color: Theme.role("text_body")
                        opacity: tap.containsMouse && line.opens ? 0.07 : 0
                    }

                    MouseArea {
                        id: tap

                        anchors.fill: parent
                        enabled: line.opens
                        hoverEnabled: true
                        onClicked: {
                            Qt.openUrlExternally(line.entry.url);
                            if (!root.pinned) {
                                PopupState.hide(root.kind);
                            }
                        }
                    }

                    // Where it stands, and how the others fared: written small under the line, from
                    // where the project's name begins.
                    Column {
                        x: 2 * root.grout + dot.width
                        y: root.lineHeight
                        width: parent.width - x - root.grout

                        Repeater {
                            model: [line.where, line.others].filter(text => text !== "")

                            Text {
                                required property string modelData

                                width: parent.width
                                height: root.detailHeight
                                verticalAlignment: Text.AlignVCenter
                                text: modelData
                                textFormat: Text.PlainText
                                color: Theme.role("text_dim")
                                elide: Text.ElideRight
                                maximumLineCount: 1
                                font.family: Theme.font("body")
                                font.hintingPreference: Font.PreferFullHinting
                                font.pixelSize: 13
                            }
                        }
                    }

                    // The pipeline's own line.
                    Item {
                        id: first

                        width: parent.width
                        height: root.lineHeight

                        // The status's mark: a dot, or in a theme with plates a small square.
                        Rectangle {
                            id: dot

                            x: root.grout
                            anchors.verticalCenter: parent.verticalCenter
                            width: 12
                            height: 12
                            radius: Theme.plates ? 2 : width / 2
                            color: Theme.plates ? Qt.rgba(line.mark.r * 0.2, line.mark.g * 0.2, line.mark.b * 0.2, 1) : line.mark
                            border.width: Theme.plates ? 2 : 0
                            border.color: line.mark
                        }

                        PopupText {
                            id: project

                            anchors {
                                left: dot.right
                                leftMargin: root.grout
                                verticalCenter: parent.verticalCenter
                            }
                            width: Math.min(implicitWidth, 110)
                            text: PipelinesLib.shortProject(line.entry?.project ?? "")
                            textFormat: Text.PlainText
                            color: Theme.role("text_label")
                            elide: Text.ElideRight
                            font.pixelSize: 16
                        }

                        // The merge request's title, or the ref.
                        Text {
                            anchors {
                                left: project.right
                                leftMargin: root.grout
                                right: status.left
                                rightMargin: root.grout
                                verticalCenter: parent.verticalCenter
                            }
                            text: line.entry ? (line.entry.title || line.entry.ref || "") : ""
                            textFormat: Text.PlainText
                            color: Theme.role("text_body")
                            elide: Text.ElideRight
                            maximumLineCount: 1
                            font.family: Theme.font("body")
                            font.hintingPreference: Font.PreferFullHinting
                            font.pixelSize: 15
                        }

                        PopupText {
                            id: status

                            anchors {
                                right: time.left
                                rightMargin: root.grout
                                verticalCenter: parent.verticalCenter
                            }
                            text: Theme.relabel(PipelinesLib.word(line.entry?.status ?? ""))
                            textFormat: Text.PlainText
                            color: line.mark
                            font.pixelSize: 14
                        }

                        PopupText {
                            id: time

                            anchors {
                                right: parent.right
                                rightMargin: root.grout
                                verticalCenter: parent.verticalCenter
                            }
                            width: 56
                            horizontalAlignment: Text.AlignRight
                            text: line.entry ? PipelinesLib.lasted(PipelinesLib.took(line.entry, root.now)) : ""
                            color: Theme.role("text_dim")
                            font.pixelSize: 15
                        }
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
