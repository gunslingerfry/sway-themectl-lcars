import QtQuick
import "../Frame"
import ".."

// The agents block's card: every Claude Code session the block knows of, with more about each
// than the block has room for. Under its name and state a session shows the directory it works
// in, then whether it is interactive or a background one, how long it has run, its process id,
// and, when it waits, what for, in Claude Code's own words. With more than one configuration
// directory asked, the sessions stand under their directory's path, as on the block. Each
// session is tinted in its state's colour, the block's own (Agents.stateTone).
// Where bin/lcars-agent-hook is set up in Claude Code, a session also shows what that hook has
// noted: what it wants your permission for while it waits, the tool it is running while it
// works, your last prompt to it, and how its last turn ended once it is no longer working.
// Everything comes from the anchored Agents block (lines, sessions, waiting, word()); a list
// taller than half the screen scrolls.
CardOverlay {
    id: root

    kind: "agents"
    readonly property var block: anchorItem
    readonly property var lines: block?.lines ?? []
    readonly property int count: block?.sessions?.length ?? 0
    readonly property int waiting: block?.waiting ?? 0
    readonly property int lineHeight: 22
    readonly property int headingHeight: lineHeight + grout
    readonly property int entryHeight: 3 * lineHeight + grout
    readonly property int listY: pillHeight + grout
    readonly property int maxListHeight: Math.round((screen?.height ?? 1080) / 2)
    readonly property int listHeight: Math.max(lineHeight, Math.min(column.implicitHeight, maxListHeight))

    // How long ago `started` (ms since the epoch) was, as 3D 04H, 5H 12M, or 9M.
    function age(started) {
        if (!(started > 0)) {
            return "--";
        }
        const minutes = Math.max(0, Math.floor((Date.now() - started) / 60000));
        const days = Math.floor(minutes / 1440);
        const hours = Math.floor(minutes % 1440 / 60);
        const two = n => (n < 10 ? "0" : "") + n;
        return days > 0 ? days + "D " + two(hours) + "H" : hours > 0 ? hours + "H " + two(minutes % 60) + "M" : minutes + "M";
    }

    anchorItem: PopupState.anchorOn(kind, screen)
    visible: PopupState.isOpen(kind) && anchorItem !== null
    placement: anchorItem?.mirrored ? "left" : "beside"
    cardWidth: 520
    cardHeight: 4 * grout + listY + listHeight
    displaySeconds: 60
    onDismissed: PopupState.hide(kind)
    onVisibleChanged: {
        if (visible) {
            list.contentY = 0;
        }
    }

    TitlePill {
        text: Theme.relabel("Agents") + "  " + root.count
    }

    PopupText {
        anchors.right: parent.right
        height: root.pillHeight
        verticalAlignment: Text.AlignVCenter
        visible: root.waiting > 0
        text: root.waiting + " WAITING"
        color: Theme.role("warning")
    }

    PopupText {
        y: root.listY
        width: parent.width
        height: root.lineHeight
        visible: root.count === 0
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
        text: "No sessions"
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
                model: root.lines

                Item {
                    id: line

                    required property var modelData
                    readonly property var session: modelData.session ?? null
                    readonly property bool waits: session !== null && session.state === "waiting"
                    readonly property string tone: session !== null && root.block ? root.block.stateTone(session) : ""
                    readonly property bool toned: tone !== ""
                    readonly property color lit: toned ? Qt.lighter(tone, 1.15) : Theme.role("text_dim")

                    // What the hook noted, as the lines that fit the session's state.
                    readonly property var noted: {
                        const s = session;
                        const out = [];
                        if (s === null) {
                            return out;
                        }
                        if (s.state === "waiting" && s.wants) {
                            out.push({ "label": "Wants", "text": s.wants, "lit": true });
                        }
                        if (s.state === "working" && s.doing) {
                            out.push({ "label": "Now", "text": s.doing, "lit": true });
                        }
                        if (s.asked) {
                            out.push({ "label": "Asked", "text": s.asked, "lit": false });
                        }
                        if (s.state !== "working" && s.last) {
                            out.push({ "label": "Last", "text": s.last, "lit": false });
                        }
                        return out;
                    }

                    width: column.width
                    height: session === null ? root.headingHeight : root.entryHeight + noted.length * root.lineHeight

                    // The session's ground: a dark tint of its state's colour, the colour itself
                    // down its near edge.
                    Rectangle {
                        visible: line.toned
                        anchors {
                            fill: parent
                            bottomMargin: root.grout
                        }
                        radius: 2
                        color: !line.toned ? "transparent" : Qt.rgba(Qt.lighter(line.tone, 1).r * 0.16, Qt.lighter(line.tone, 1).g * 0.16, Qt.lighter(line.tone, 1).b * 0.16, 1)

                        Rectangle {
                            width: 3
                            height: parent.height
                            color: line.toned ? line.tone : "transparent"
                        }
                    }

                    // A configuration directory's heading: its path over a rule.
                    Text {
                        visible: line.session === null
                        anchors {
                            left: parent.left
                            right: parent.right
                            bottom: rule.top
                            bottomMargin: 2
                        }
                        text: line.modelData.heading ?? ""
                        textFormat: Text.PlainText
                        color: Theme.color("lilac")
                        elide: Text.ElideLeft
                        font.family: Theme.font("mono")
                        font.hintingPreference: Font.PreferFullHinting
                        font.pixelSize: 13
                    }

                    Rectangle {
                        id: rule

                        visible: line.session === null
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

                    Column {
                        visible: line.session !== null
                        x: root.grout + 3
                        width: parent.width - 2 * root.grout - 3

                        Item {
                            width: parent.width
                            height: root.lineHeight

                            PopupText {
                                anchors {
                                    left: parent.left
                                    right: chip.left
                                    rightMargin: root.grout
                                    verticalCenter: parent.verticalCenter
                                }
                                text: line.session ? (line.session.name || line.session.project || "--") : ""
                                textFormat: Text.PlainText      // a session's name is whatever its owner typed
                                color: line.toned ? line.lit : Theme.role("text_label")
                                opacity: line.toned ? 1 : 0.7
                                elide: Text.ElideRight
                                maximumLineCount: 1
                            }

                            // The state: outlined in the warning colour when the session waits for you.
                            Rectangle {
                                id: chip

                                anchors {
                                    right: parent.right
                                    verticalCenter: parent.verticalCenter
                                }
                                width: chipText.implicitWidth + 2 * root.grout
                                height: root.lineHeight - 2
                                radius: Theme.conduit ? 2 : height / 2
                                color: "transparent"
                                border.width: line.waits ? 1 : 0
                                border.color: line.toned ? line.tone : "transparent"

                                PopupText {
                                    id: chipText

                                    anchors.centerIn: parent
                                    text: line.session && root.block ? root.block.word(line.session) : ""
                                    textFormat: Text.PlainText
                                    color: line.lit
                                    font.pixelSize: 16
                                }
                            }
                        }

                        // Where it works: shown as written, since a path's capitals matter.
                        Text {
                            width: parent.width
                            height: root.lineHeight
                            verticalAlignment: Text.AlignVCenter
                            text: line.session ? (line.session.cwd || "--") : ""
                            textFormat: Text.PlainText
                            color: Theme.role("text_body")
                            opacity: 0.85
                            elide: Text.ElideLeft
                            font.family: Theme.font("mono")
                            font.hintingPreference: Font.PreferFullHinting
                            font.pixelSize: 13
                        }

                        PopupText {
                            width: parent.width
                            height: root.lineHeight
                            verticalAlignment: Text.AlignVCenter
                            text: !line.session ? "" : [
                                line.session.kind || "session",
                                "up " + root.age(line.session.started),
                                line.session.pid > 0 ? "pid " + line.session.pid : "",
                                line.waits && line.session.waits ? "waits for " + line.session.waits : ""
                            ].filter(part => part !== "").join("  ·  ")
                            textFormat: Text.PlainText
                            color: Theme.role("text_dim")
                            elide: Text.ElideRight
                            font.pixelSize: 15
                        }

                        Repeater {
                            model: line.noted

                            Item {
                                id: note

                                required property var modelData

                                width: parent.width
                                height: root.lineHeight

                                PopupText {
                                    id: noteLabel

                                    width: 52
                                    height: parent.height
                                    verticalAlignment: Text.AlignVCenter
                                    text: note.modelData.label
                                    color: Theme.role("text_dim")
                                    font.pixelSize: 15
                                }

                                // As written: a command's or a prompt's capitals matter.
                                Text {
                                    anchors {
                                        left: noteLabel.right
                                        right: parent.right
                                    }
                                    height: parent.height
                                    verticalAlignment: Text.AlignVCenter
                                    text: note.modelData.text
                                    textFormat: Text.PlainText
                                    color: note.modelData.lit && line.toned ? line.lit : Theme.role("text_body")
                                    opacity: note.modelData.lit ? 1 : 0.85
                                    elide: Text.ElideRight
                                    maximumLineCount: 1
                                    font.family: Theme.font("mono")
                                    font.hintingPreference: Font.PreferFullHinting
                                    font.pixelSize: 13
                                }
                            }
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
