import QtQuick
import "../Frame"
import ".."

// The agents block's card: every Claude Code session the block knows of, with more about each
// than the block has room for. Under its name and state a session shows the directory it works
// in, then a line of status (detail()). With more than one configuration
// directory asked, the sessions stand under their directory's name, as on the block, and an
// opened entry names its directory by its path. Each
// session is tinted in its state's colour, the block's own (Agents.stateTone); an idle one has
// no tint and the card's usual colours.
// Where bin/lcars-agent-hook is set up in Claude Code, a session also shows what that script
// has noted: its title, what it wants your permission for or asks you while it waits, the tool
// it is running while it works, your last prompt to it, and the end of its last message once it is
// no longer working. Each of those takes one line, cut short where it is longer; a click on a
// session opens its entry to show them, and its directory, in full, with the kinds of its
// subagents and background tasks and a last line for how long it has run and its process id.
// A second click shuts it. Beside the directory stands its git branch.
// A session whose sway window bin/lcars-agents found is marked with a window beside its chevron:
// a click on it goes to that window (Agents.goTo) and shuts the card unless it is pinned, and its
// entry opens by the chevron or a right click.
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
    // The sessions whose entries are open, by key().
    property var opened: ({})
    readonly property int listY: pillHeight + grout
    readonly property int maxListHeight: Math.round((anchorItem?.screen?.height ?? screen?.height ?? 1080) / 2)     // its block's screen, wherever a moved card lies
    readonly property int listHeight: Math.max(lineHeight, Math.min(column.implicitHeight, maxListHeight))

    // A length of time in milliseconds as 3D 04H, 5H 12M, 9M, or under a minute 45S; with
    // `fine`, under an hour as 1M 20S.
    function lasted(ms, fine) {
        const seconds = Math.max(0, Math.floor(ms / 1000));
        const minutes = Math.floor(seconds / 60);
        const days = Math.floor(minutes / 1440);
        const hours = Math.floor(minutes % 1440 / 60);
        const two = n => (n < 10 ? "0" : "") + n;
        if (days > 0) {
            return days + "D " + two(hours) + "H";
        }
        if (hours > 0) {
            return hours + "H " + two(minutes % 60) + "M";
        }
        if (minutes === 0) {
            return seconds + "S";
        }
        return fine ? minutes + "M " + two(seconds % 60) + "S" : minutes + "M";
    }

    // How long ago `started` (ms since the epoch) was.
    function age(started, fine) {
        return started > 0 ? lasted(Date.now() - started, fine) : "--";
    }

    // A permission mode, from Claude Code's name for it.
    function modeWord(mode) {
        return ({
            "default": "manual mode",
            "plan": "plan mode",
            "acceptEdits": "accept edits",
            "auto": "auto mode",
            "dontAsk": "don't ask",
            "bypassPermissions": "bypass"
        })[mode] ?? "";
    }

    // A session's line of status, each part only where the hook has noted it: how long it has
    // been compacting, working, waiting for you, or at rest; its subagents; the tool calls of its
    // turn and how many failed; the background tasks it left running; whether a task's report
    // and not a prompt began the turn; its permission mode; how long its last turn took; and its
    // model. With none of them, how long the session has run.
    function detail(s) {
        const parts = [
            s.compacting > 0 ? "compacting " + age(s.compacting, true)
                : s.state === "working" ? (s.began > 0 ? "working " + age(s.began) : "")
                : s.state === "waiting" ? (s.waited > 0 ? "waiting " + age(s.waited) : "")
                : s.rested > 0 ? (s.state || "idle") + " " + age(s.rested) : "",
            s.agents > 0 ? s.agents + (s.agents === 1 ? " subagent" : " subagents") : "",
            s.tools > 0 ? s.tools + (s.tools === 1 ? " tool call" : " tool calls") + (s.failed > 0 ? ", " + s.failed + " failed" : "") : "",
            s.state !== "working" && s.tasks > 0 ? s.tasks + " in background" : "",
            s.woken ? "woken by a task" : "",
            modeWord(s.mode),
            s.state !== "working" && s.took > 0 ? "last turn " + lasted(s.took, true) : "",
            s.model ? s.model.replace(/^claude-/, "") : ""
        ].filter(part => part !== "");
        if (parts.length === 0) {
            parts.push("up " + age(s.started));
        }
        if (s.kind === "background") {
            parts.unshift("background");
        }
        return parts.join("  ·  ");
    }

    // The last line of an open entry: what the line of status leaves out.
    function more(s) {
        return [
            "up " + age(s.started),
            s.pid > 0 ? "pid " + s.pid : "",
            s.state === "waiting" && s.waits ? "waits for " + s.waits : ""
        ].filter(part => part !== "").join("  ·  ");
    }

    // Names a session from one look to the next: the list is a new one every few seconds.
    function key(session) {
        return session.dir + "\n" + session.started + "\n" + session.pid;
    }

    function toggle(session) {
        const next = Object.assign({}, opened);
        const name = key(session);
        if (next[name]) {
            delete next[name];
        } else {
            next[name] = true;
        }
        opened = next;
        keepOpen();
    }

    anchorItem: PopupState.cardAnchor(kind, home)
    visible: PopupState.isOpen(kind) && anchorItem !== null
    placement: anchorItem?.mirrored ? "left" : "beside"
    cardWidth: 520
    cardHeight: 4 * grout + listY + listHeight
    displaySeconds: 60
    onDismissed: PopupState.hide(kind)
    onVisibleChanged: {
        if (visible && spot === null) {     // a moved card coming onto this screen keeps what it shares
            list.contentY = 0;
            opened = ({});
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

    Shared {
        kind: root.kind
        name: "opened"
        value: root.opened
        shown: root.visible
        window: root
        onTaken: v => root.opened = v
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
                    readonly property color lit: toned ? Qt.lighter(tone, 1.15) : Theme.role("text_label")

                    readonly property bool open: session !== null && root.opened[root.key(session)] === true
                    readonly property bool goes: session !== null && session.window > 0

                    // What the hook noted, as the lines that fit the session's state.
                    readonly property var noted: {
                        const s = session;
                        const out = [];
                        if (s === null) {
                            return out;
                        }
                        if (s.title && s.title !== s.name) {
                            out.push({ "label": "About", "text": s.title, "lit": false });
                        }
                        if (s.state === "waiting" && s.waits === "permission prompt" && s.wants) {
                            out.push({ "label": "Wants", "text": s.wants, "lit": true });
                        }
                        if (s.state === "waiting" && s.asks) {
                            out.push({ "label": "Asks", "text": s.asks, "lit": true });
                        }
                        if (s.state === "working" && s.doing) {
                            out.push({ "label": "Now", "text": s.doing, "lit": true });
                        }
                        if (s.asked) {
                            out.push({ "label": "Asked", "text": s.asked, "lit": false });
                        }
                        if (s.state !== "working" && s.last) {
                            // The end of its last message: the final line, or opened, all that was kept.
                            out.push({ "label": "Last", "text": open ? s.last : s.last.split("\n").pop(), "lit": false });
                        }
                        if (open && s.agent_types) {
                            out.push({ "label": "Agents", "text": s.agent_types, "lit": false });
                        }
                        if (open && s.task_types && s.state !== "working") {
                            out.push({ "label": "Tasks", "text": s.task_types, "lit": false });
                        }
                        if (open && s.dir && (root.block?.dirs?.length ?? 0) > 0) {
                            out.push({ "label": "Config", "text": s.dir, "lit": false });
                        }
                        return out;
                    }

                    width: column.width
                    height: session === null ? root.headingHeight : entry.implicitHeight + root.grout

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

                    // Lit a little under the pointer: the entry answers a click.
                    Rectangle {
                        anchors {
                            fill: parent
                            bottomMargin: root.grout
                        }
                        radius: 2
                        color: Theme.role("text_body")
                        opacity: tap.containsMouse ? 0.07 : 0
                    }

                    MouseArea {
                        id: tap

                        anchors {
                            fill: parent
                            bottomMargin: root.grout
                        }
                        enabled: line.session !== null
                        hoverEnabled: true
                        acceptedButtons: Qt.LeftButton | Qt.RightButton
                        onClicked: mouse => {
                            if (mouse.button === Qt.LeftButton && line.goes && root.block) {
                                if (root.block.goTo(line.session) === "" && !PopupState.isPinned(root.kind)) {
                                    PopupState.hide(root.kind);
                                }
                            } else {
                                root.toggle(line.session);
                            }
                        }
                    }

                    // A configuration directory's heading: its name, or its path, over a rule.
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
                        elide: line.modelData.heading === line.modelData.dir ? Text.ElideMiddle : Text.ElideRight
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
                        id: entry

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
                                color: line.lit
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
                                radius: Theme.plates ? 2 : height / 2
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

                        // Where it works, and on which branch: shown as written, since their capitals matter.
                        Item {
                            width: parent.width
                            height: line.open ? Math.max(root.lineHeight, where.contentHeight + 5) : root.lineHeight

                            Text {
                                id: where

                                anchors {
                                    left: parent.left
                                    right: twig.left
                                    rightMargin: twig.visible ? root.grout : 0
                                }
                                height: parent.height
                                verticalAlignment: Text.AlignVCenter
                                text: line.session ? (line.session.cwd || "--") : ""
                                textFormat: Text.PlainText
                                color: Theme.role("text_body")
                                opacity: 0.85
                                wrapMode: line.open ? Text.WrapAnywhere : Text.NoWrap
                                elide: line.open ? Text.ElideNone : Text.ElideLeft
                                font.family: Theme.font("mono")
                                font.hintingPreference: Font.PreferFullHinting
                                font.pixelSize: 13
                            }

                            Text {
                                id: twig

                                anchors.right: parent.right
                                visible: text !== ""
                                width: visible ? Math.min(implicitWidth, parent.width / 2) : 0
                                height: root.lineHeight
                                verticalAlignment: Text.AlignVCenter
                                text: line.session?.branch ?? ""
                                textFormat: Text.PlainText
                                color: Theme.role("text_dim")
                                elide: Text.ElideMiddle
                                font.family: Theme.font("mono")
                                font.hintingPreference: Font.PreferFullHinting
                                font.pixelSize: 13
                            }
                        }

                        Item {
                            width: parent.width
                            height: line.open ? Math.max(root.lineHeight, status.contentHeight + 4) : root.lineHeight

                            PopupText {
                                id: status

                                anchors {
                                    left: parent.left
                                    right: line.goes ? door.left : mark.left
                                    rightMargin: root.grout
                                }
                                height: parent.height
                                verticalAlignment: Text.AlignVCenter
                                text: line.session ? root.detail(line.session) : ""
                                textFormat: Text.PlainText
                                color: Theme.role("text_dim")
                                wrapMode: line.open ? Text.Wrap : Text.NoWrap
                                elide: line.open ? Text.ElideNone : Text.ElideRight
                                font.pixelSize: 15
                            }

                            // Says a click goes to the session's window.
                            Text {
                                id: door

                                visible: line.goes
                                anchors {
                                    right: mark.left
                                    rightMargin: root.grout
                                }
                                y: (root.lineHeight - height) / 2
                                text: "\uf2d0"
                                color: tap.containsMouse && !opener.containsMouse ? line.lit : Theme.role("text_dim")
                                font.family: Theme.nerdFamily
                                font.pixelSize: 13
                            }

                            // Says the entry opens; for a session that goes to its window, it opens it.
                            Text {
                                id: mark

                                anchors.right: parent.right
                                y: (root.lineHeight - height) / 2
                                text: line.open ? "\uf077" : "\uf078"
                                color: opener.containsMouse ? line.lit : Theme.role("text_dim")
                                font.family: Theme.nerdFamily
                                font.pixelSize: 11

                                MouseArea {
                                    id: opener

                                    anchors {
                                        fill: parent
                                        margins: -6
                                        leftMargin: -root.grout / 2      // short of the window mark
                                    }
                                    enabled: line.goes
                                    hoverEnabled: true
                                    onClicked: root.toggle(line.session)
                                }
                            }
                        }

                        Repeater {
                            model: line.noted

                            Item {
                                id: note

                                required property var modelData

                                width: parent.width
                                height: line.open ? Math.max(root.lineHeight, noteText.contentHeight + 5) : root.lineHeight

                                PopupText {
                                    id: noteLabel

                                    width: 52
                                    height: root.lineHeight
                                    verticalAlignment: Text.AlignVCenter
                                    text: note.modelData.label
                                    color: Theme.role("text_dim")
                                    font.pixelSize: 15
                                }

                                // As written: a command's or a prompt's capitals matter.
                                Text {
                                    id: noteText

                                    anchors {
                                        left: noteLabel.right
                                        right: parent.right
                                        verticalCenter: parent.verticalCenter
                                    }
                                    text: note.modelData.text
                                    textFormat: Text.PlainText
                                    color: note.modelData.lit && line.toned ? line.lit : Theme.role("text_body")
                                    opacity: note.modelData.lit ? 1 : 0.85
                                    wrapMode: line.open ? Text.Wrap : Text.NoWrap
                                    elide: line.open ? Text.ElideNone : Text.ElideRight
                                    maximumLineCount: line.open ? 24 : 1
                                    font.family: Theme.font("mono")
                                    font.hintingPreference: Font.PreferFullHinting
                                    font.pixelSize: 13
                                }
                            }
                        }

                        PopupText {
                            visible: line.open
                            width: parent.width
                            height: root.lineHeight
                            verticalAlignment: Text.AlignVCenter
                            text: line.open ? root.more(line.session) : ""
                            textFormat: Text.PlainText
                            color: Theme.role("text_dim")
                            elide: Text.ElideRight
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
