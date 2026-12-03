import Quickshell
import Quickshell.Io
import QtQuick
import "../Frame"
import ".."

// Claude Code's sessions on this machine and what each is doing: a row per live session with its
// name and WORKING, IDLE, or what it waits for, the ones that wait for you first. The count at
// the label's other end is how many wait for you.
//
// The list is Claude Code's own, from `claude agents --json` by way of bin/lcars-agents, asked
// again every few seconds while the block shows. The `agents` token sets `interval` (seconds,
// default 5), `rows` (how many sessions are listed before "+N MORE", default 5), and
// `config_dirs`, the other configuration directories to ask besides the default one, for
// someone who runs Claude Code under more than one CLAUDE_CONFIG_DIR.
// Hidden without claude on PATH.
Block {
    id: root

    property var sessions: []
    readonly property var config: Theme.tokens.agents ?? {}
    readonly property var dirs: Array.isArray(config.config_dirs) ? config.config_dirs.map(String) : []
    readonly property int maxRows: Math.max(1, Math.floor(Number(config.rows) || 5))
    readonly property int waiting: sessions.filter(s => s.state === "waiting").length
    readonly property int rowHeight: 22
    readonly property int rowCount: Math.max(1, Math.min(sessions.length, maxRows))
    // The rows shown: every session when they fit, else all but the last row's worth and a count.
    readonly property var listed: sessions.length <= maxRows ? sessions : sessions.slice(0, maxRows - 1)
    readonly property int unlisted: sessions.length - listed.length

    // What a row says of a session's state.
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
    implicitHeight: 2 * padding + rowCount * rowHeight + padding + labelHeight

    ProgramCheck {
        id: finder

        programs: ["claude"]
        Component.onCompleted: check()
    }

    // Asks only while the block is on screen.
    Timer {
        interval: 1000 * Math.max(2, Number(root.config.interval) || 5)
        running: root.visible && root.available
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
            model: root.listed

            Item {
                id: row

                required property var modelData
                readonly property bool waits: modelData.state === "waiting"
                readonly property bool quiet: !waits && modelData.state !== "working"

                width: parent.width
                height: root.rowHeight

                Text {
                    anchors {
                        left: parent.left
                        right: state.left
                        rightMargin: root.padding
                        verticalCenter: parent.verticalCenter
                    }
                    text: row.modelData.name || row.modelData.project || "--"
                    textFormat: Text.PlainText      // a session's name is whatever its owner typed
                    color: Theme.blockInk
                    opacity: row.quiet ? 0.6 : 1
                    elide: Text.ElideRight
                    font.family: Theme.displayFamily
                    font.hintingPreference: Font.PreferFullHinting
                    font.pixelSize: root.labelSize - 3
                    font.capitalization: Font.AllUppercase
                }

                // The state, on a dark chip when the session waits for you, so that it stands
                // out from the block whatever the block's colour.
                Rectangle {
                    id: state

                    anchors {
                        right: parent.right
                        verticalCenter: parent.verticalCenter
                    }
                    width: stateText.implicitWidth + (row.waits ? 2 * root.padding : 0)
                    height: root.rowHeight - 4
                    radius: Theme.conduit ? 2 : height / 2
                    color: row.waits ? Theme.color("black") : "transparent"

                    Text {
                        id: stateText

                        anchors.centerIn: parent
                        text: root.word(row.modelData)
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
