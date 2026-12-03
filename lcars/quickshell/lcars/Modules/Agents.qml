import Quickshell
import Quickshell.Io
import QtQuick
import "../Frame"
import "../Popups"
import ".."

// Claude Code's sessions on this machine and what each is doing: a line per live session with
// its name and WORKING, IDLE, or what it waits for. The count at the label's other end is how
// many wait for you. A click opens a card with more about each one (Popups/AgentsPopup).
//
// The list is Claude Code's own, from `claude agents --json` by way of bin/lcars-agents, asked
// again every few seconds while the block shows. The `agents` token sets:
//   interval     seconds between looks (default 5)
//   rows         how many lines the list may take (default 6, at least 2); when there are more,
//                the last line says how many sessions are left out
//   config_dirs  other configuration directories to ask besides the default one, for someone
//                who runs Claude Code under more than one CLAUDE_CONFIG_DIR
// With config_dirs set, the sessions are listed directory by directory, each under its
// directory's path. Hidden without claude on PATH.
Block {
    id: root

    property var sessions: []
    readonly property var screen: QsWindow.window?.screen ?? null
    readonly property var config: Theme.tokens.agents ?? {}
    readonly property var dirs: (Array.isArray(config.config_dirs) ? config.config_dirs : []).map(String).filter(dir => dir.trim() !== "")
    readonly property int maxRows: Math.max(2, Math.floor(Number(config.rows) || 6))
    readonly property int waiting: sessions.filter(s => s.state === "waiting").length
    readonly property int rowHeight: 22
    // Every line of the list: the sessions, and with more than one directory asked, a heading
    // before each directory's own. The card shows them all.
    readonly property var lines: {
        const out = [];
        let last = null;
        for (const session of sessions) {
            if (dirs.length > 0 && session.dir !== last) {
                out.push({ "heading": session.dir });
                last = session.dir;
            }
            out.push({ "session": session });
        }
        return out;
    }
    // The lines the block has room for. When they do not all fit, the last line is kept for the
    // count of what is left out, and a heading with nothing under it is dropped.
    readonly property var shownLines: {
        if (lines.length <= maxRows) {
            return lines;
        }
        const out = lines.slice(0, maxRows - 1);
        while (out.length > 0 && out[out.length - 1].heading !== undefined) {
            out.pop();
        }
        return out;
    }
    readonly property int unlisted: sessions.length - shownLines.filter(line => line.session !== undefined).length
    readonly property int rowCount: Math.max(1, shownLines.length + (unlisted > 0 ? 1 : 0))

    // What a line says of a session's state.
    function word(session) {
        if (session.state === "waiting") {
            return ({
                "permission prompt": "PERMISSION",
                "input needed": "INPUT",
                "sandbox request": "SANDBOX",
                "worker request": "WORKER",
                "dialog open": "DIALOG"
            })[session.waits] ?? "WAITING";
        }
        return String(session.state || "--").toUpperCase();
    }

    label: "Agents"
    available: finder.has("claude")
    hoverable: true
    implicitHeight: 2 * padding + rowCount * rowHeight + padding + labelHeight
    onClicked: PopupState.toggle("agents")
    Component.onCompleted: PopupState.register("agents", root)

    ProgramCheck {
        id: finder

        programs: ["claude"]
        Component.onCompleted: check()
    }

    // Asks while the block is on screen, and a sixth as often while it is not: a block the
    // sidebar left out for being too tall must still learn when its list has grown shorter.
    Timer {
        interval: 1000 * Math.max(2, Number(root.config.interval) || 5) * (root.visible ? 1 : 6)
        running: root.available
        repeat: true
        triggeredOnStart: true
        onTriggered: poll.running = true
    }

    Process {
        id: poll

        command: [Quickshell.env("HOME") + "/.config/themes/active/bin/lcars-agents"].concat(root.dirs)
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const listed = JSON.parse(text);
                    root.sessions = Array.isArray(listed) ? listed : [];
                } catch (e) {
                    root.sessions = [];
                }
            }
        }
    }

    Text {
        anchors {
            left: root.mirrored ? undefined : parent.left
            right: root.mirrored ? parent.right : undefined
            margins: root.padding
        }
        y: root.labelItem.y + root.labelItem.baselineOffset - baselineOffset   // baselines matched
        text: root.waiting
        color: Theme.blockInk
        font.family: Theme.displayFamily
        font.hintingPreference: Font.PreferFullHinting
        font.pixelSize: 28
    }

    Column {
        anchors {
            top: parent.top
            left: parent.left
            right: parent.right
            margins: root.padding
        }

        Repeater {
            model: root.shownLines

            Item {
                id: row

                required property var modelData
                readonly property var session: modelData.session ?? null
                readonly property bool waits: session !== null && session.state === "waiting"
                readonly property bool quiet: session !== null && !waits && session.state !== "working"

                width: parent.width
                height: root.rowHeight

                // A directory's heading: its path, the end of it kept when it is too long.
                Text {
                    visible: row.session === null
                    anchors.fill: parent
                    verticalAlignment: Text.AlignVCenter
                    text: row.modelData.heading ?? ""
                    textFormat: Text.PlainText
                    color: Theme.blockInk
                    opacity: 0.6
                    elide: Text.ElideLeft
                    font.family: Theme.font("mono")
                    font.hintingPreference: Font.PreferFullHinting
                    font.pixelSize: 12
                }

                Text {
                    visible: row.session !== null
                    anchors {
                        left: parent.left
                        right: chip.left
                        rightMargin: root.padding
                        verticalCenter: parent.verticalCenter
                    }
                    text: row.session ? (row.session.name || row.session.project || "--") : ""
                    textFormat: Text.PlainText      // a session's name is whatever its owner typed
                    color: Theme.blockInk
                    opacity: row.quiet ? 0.6 : 1
                    elide: Text.ElideRight
                    maximumLineCount: 1
                    font.family: Theme.displayFamily
                    font.hintingPreference: Font.PreferFullHinting
                    font.pixelSize: root.labelSize - 3
                    font.capitalization: Font.AllUppercase
                }

                // The state, on a dark chip when the session waits for you, so that it stands
                // out from the block whatever the block's colour.
                Rectangle {
                    id: chip

                    visible: row.session !== null
                    anchors {
                        right: parent.right
                        verticalCenter: parent.verticalCenter
                    }
                    width: chipText.implicitWidth + (row.waits ? 2 * root.padding : 0)
                    height: root.rowHeight - 4
                    radius: Theme.conduit ? 2 : height / 2
                    color: row.waits ? Theme.color("black") : "transparent"

                    Text {
                        id: chipText

                        anchors.centerIn: parent
                        text: row.session ? root.word(row.session) : ""
                        textFormat: Text.PlainText
                        color: row.waits ? Theme.role("warning") : Theme.blockInk
                        opacity: row.quiet ? 0.6 : 1
                        font.family: Theme.displayFamily
                        font.hintingPreference: Font.PreferFullHinting
                        font.pixelSize: root.labelSize - 3
                    }
                }
            }
        }

        Text {
            visible: root.sessions.length === 0 || root.unlisted > 0
            width: parent.width
            height: root.rowHeight
            verticalAlignment: Text.AlignVCenter
            text: root.sessions.length === 0 ? "NO SESSIONS" : "+" + root.unlisted + " MORE"
            color: Theme.blockInk
            opacity: 0.6
            font.family: Theme.displayFamily
            font.hintingPreference: Font.PreferFullHinting
            font.pixelSize: root.labelSize - 3
        }
    }
}
