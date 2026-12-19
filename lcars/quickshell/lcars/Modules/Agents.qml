import Quickshell
import Quickshell.I3
import Quickshell.Io
import QtQuick
import "../Frame"
import "../Popups"
import ".."
import "AgentDirs.js" as AgentDirs
import "AgentWindow.js" as AgentWindow

// Claude Code's sessions on this machine and what each is doing: a line per live session with
// its name and WORKING, IDLE, or what it waits for, the whole line in its state's colour: the
// `ok` role while it works, `urgent` while it waits for a permission, `warning` while it waits
// for anything else, `error` when it failed, and the block's own ink when it is idle. One that is compacting
// says COMPACTING. The line of a session that waits for you blinks. The count at the label's
// other end is how many sessions there are. A click opens a card with more about each one
// (Popups/AgentsPopup), where a click on a session whose window is known goes to that window
// (goTo()). On a strip it shows how many sessions there are, and how many wait for you.
//
// The list is Claude Code's own, from `claude agents --json` by way of bin/lcars-agents, asked
// again every few seconds while the block shows. The `agents` token sets:
//   interval     seconds between looks (default 5)
//   rows         how many lines the list may take (default 6, at least 2); when there are more,
//                the last line says how many sessions are left out
//   config_dirs  other configuration directories to ask besides the default one, for someone
//                who runs Claude Code under more than one CLAUDE_CONFIG_DIR
//   blink        false keeps a waiting session's line steady (default true)
//   dir_names    a name of your own for a configuration directory, by its path
// With config_dirs set, the sessions are listed directory by directory, each under its
// directory's name (AgentDirs.names), or its path where two would share one. Hidden without
// claude on PATH.
//
// When the helper's answer cannot be read, or it lists nothing and says why on its error
// stream, the block says NO ANSWER in place of NO SESSIONS, stays on screen, and the frame's
// log gets one warning with the helper's own first line, once for each new trouble.
Block {
    id: root

    property var sessions: []
    readonly property var screen: QsWindow.window?.screen ?? null
    readonly property var config: Theme.tokens.agents ?? {}
    readonly property var dirs: (Array.isArray(config.config_dirs) ? config.config_dirs : []).map(String).filter(dir => dir.trim() !== "")
    readonly property int maxRows: Math.max(2, Math.floor(Number(config.rows) || 6))
    property bool unread: false              // the helper's last answer could not be read
    property string said: ""                 // the first line of what it wrote to its error stream that time
    // What stands between the block and a list it can trust, or "".
    readonly property string trouble: unread ? (said !== "" ? said : "the helper's answer could not be read")
        : sessions.length === 0 ? said : ""
    readonly property int waiting: sessions.filter(s => s.state === "waiting").length
    readonly property string line: Theme.relabel(label) + " " + sessions.length + (waiting > 0 ? ", " + waiting + " " + Theme.relabel("WAITING") : "")
    readonly property bool blinks: config.blink !== false
    property bool beat: true                 // false for the dim half of a waiting line's blink
    readonly property int rowHeight: 22
    // What each directory asked is called, by its path (AgentDirs.names), judged among the
    // directories the helper really asked.
    readonly property var dirNames: AgentDirs.names(AgentDirs.asked(sessions), config.dir_names, Quickshell.env("HOME"))
    // Every line of the list: the sessions, and with more than one directory asked, a heading
    // before each directory's own, with its name and its path. The card shows them all.
    readonly property var lines: {
        const out = [];
        let last = null;
        for (const session of sessions) {
            if (dirs.length > 0 && session.dir !== last) {
                out.push({ "heading": dirNames[AgentDirs.tidy(session.dir, Quickshell.env("HOME"))] ?? session.dir, "dir": session.dir });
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

    // The colour of a session's state, or "" for a state that has none.
    function stateTone(session) {
        if (session.state === "working" || session.compacting > 0) {
            return Theme.lookup("role", "ok", "#7ec97e");
        }
        if (session.state === "waiting") {
            return session.waits === "permission prompt" ? Theme.role("urgent") : Theme.role("warning");
        }
        return session.state === "failed" ? Theme.role("error") : "";
    }

    // What a line says of a session's state.
    function word(session) {
        if (session.compacting > 0) {
            return "COMPACTING";
        }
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

    // Focuses the session's window in sway: "" once sway is asked, else why it is not.
    function goTo(session) {
        const command = AgentWindow.focusCommand(session);
        if (command === "") {
            return "no window is known for that session";
        }
        I3.dispatch(command);
        return "";
    }

    label: "Agents"
    available: finder.has("claude")
    quiet: sessions.length === 0 && trouble === ""
    onTroubleChanged: {
        if (trouble !== "") {
            console.warn("agents: no answer from the helper: " + trouble);
        }
    }
    hoverable: true
    implicitHeight: 2 * padding + rowCount * rowHeight + padding + labelHeight
    onClicked: PopupState.toggle("agents")
    Component.onCompleted: PopupState.register("agents", root)

    ProgramCheck {
        id: finder

        programs: ["claude"]
        Component.onCompleted: check()
    }

    // Asks while the block is on screen, or out only for being quiet (it must come back at once),
    // and a sixth as often otherwise: a block the sidebar left out for being too tall must still
    // learn when its list has grown shorter.
    Timer {
        interval: 1000 * Math.max(2, Number(root.config.interval) || 5) * (root.visible || root.parent?.hushed === true ? 1 : 6)
        running: root.available
        repeat: true
        triggeredOnStart: true
        onTriggered: poll.running = true
    }

    Timer {
        interval: 900
        repeat: true
        running: root.visible && root.blinks && root.waiting > 0
        onTriggered: root.beat = !root.beat
        onRunningChanged: {
            if (!running) {
                root.beat = true;
            }
        }
    }

    Process {
        id: poll

        command: [Quickshell.env("HOME") + "/.config/themes/active/bin/lcars-agents"].concat(root.dirs)
        stdout: StdioCollector {
            onStreamFinished: {
                let listed = null;
                try {
                    listed = JSON.parse(text);
                } catch (e) {
                }
                root.unread = !Array.isArray(listed);
                root.sessions = root.unread ? [] : listed;
            }
        }
        stderr: StdioCollector {
            onStreamFinished: root.said = text.split("\n").map(line => line.trim()).find(line => line !== "") ?? ""
        }
    }

    Text {
        anchors {
            left: root.mirrored ? undefined : parent.left
            right: root.mirrored ? parent.right : undefined
            margins: root.padding
        }
        y: root.labelItem.y + root.labelItem.baselineOffset - baselineOffset   // baselines matched
        text: root.sessions.length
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
                readonly property string tone: session !== null ? root.stateTone(session) : ""
                readonly property bool toned: tone !== ""
                // On a toned line: dark letters on the colour, or in a conduit theme the
                // colour's own light on a dark plate. Elsewhere the block's ink.
                readonly property color ink: !toned ? Theme.blockInk : Theme.plates ? Qt.lighter(tone, 1.2) : Theme.role("text_on_color")

                width: parent.width
                height: root.rowHeight

                Rectangle {
                    visible: row.toned
                    anchors {
                        fill: parent
                        topMargin: 1
                        bottomMargin: 1
                    }
                    radius: Theme.plates ? 2 : height / 2
                    opacity: row.session !== null && row.session.state === "waiting" && !root.beat ? 0.4 : 1
                    color: !row.toned ? "transparent" : Theme.plates ? Qt.rgba(Qt.lighter(row.tone, 1).r * 0.16, Qt.lighter(row.tone, 1).g * 0.16, Qt.lighter(row.tone, 1).b * 0.16, 1) : row.tone
                    border.width: Theme.plates ? 1 : 0
                    border.color: row.toned ? row.tone : "transparent"
                }

                // A directory's heading: its name, or its path with both ends kept when it is too long, as
                // two paths that share a name differ nearer their start.
                Text {
                    visible: row.session === null
                    anchors.fill: parent
                    verticalAlignment: Text.AlignVCenter
                    text: row.modelData.heading ?? ""
                    textFormat: Text.PlainText
                    color: Theme.blockInk
                    opacity: 0.6
                    elide: row.modelData.heading === row.modelData.dir ? Text.ElideMiddle : Text.ElideRight
                    font.family: Theme.font("mono")
                    font.hintingPreference: Font.PreferFullHinting
                    font.pixelSize: 12
                }

                Text {
                    visible: row.session !== null
                    anchors {
                        left: parent.left
                        leftMargin: row.toned ? root.padding : 0
                        right: chip.left
                        rightMargin: root.padding
                        verticalCenter: parent.verticalCenter
                    }
                    text: row.session ? (row.session.name || row.session.project || "--") : ""
                    textFormat: Text.PlainText      // a session's name is whatever its owner typed
                    color: row.ink
                    elide: Text.ElideRight
                    maximumLineCount: 1
                    font.family: Theme.displayFamily
                    font.hintingPreference: Font.PreferFullHinting
                    font.pixelSize: root.labelSize - 3
                    font.capitalization: Font.AllUppercase
                }

                Text {
                    id: chip

                    visible: row.session !== null
                    anchors {
                        right: parent.right
                        rightMargin: row.toned ? root.padding : 0
                        verticalCenter: parent.verticalCenter
                    }
                    text: row.session ? root.word(row.session) : ""
                    textFormat: Text.PlainText
                    color: row.ink
                    font.family: Theme.displayFamily
                    font.hintingPreference: Font.PreferFullHinting
                    font.pixelSize: root.labelSize - 3
                }
            }
        }

        Text {
            visible: root.sessions.length === 0 || root.unlisted > 0
            width: parent.width
            height: root.rowHeight
            verticalAlignment: Text.AlignVCenter
            text: root.trouble !== "" ? "NO ANSWER" : root.sessions.length === 0 ? "NO SESSIONS" : "+" + root.unlisted + " MORE"
            color: Theme.blockInk
            opacity: 0.6
            font.family: Theme.displayFamily
            font.hintingPreference: Font.PreferFullHinting
            font.pixelSize: root.labelSize - 3
        }
    }
}
