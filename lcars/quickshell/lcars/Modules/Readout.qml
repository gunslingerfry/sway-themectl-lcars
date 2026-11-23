import QtQuick
import Quickshell
import Quickshell.Io
import "../Sidebar"
import ".."

// What a command prints, run again every so often: its first line as the value, the next two as
// detail lines. The `readouts` token holds each readout by name, and the sidebar entry
// "readout:<name>" shows one, for example:
//   "readouts": { "load": { "label": "LOAD", "command": ["cat", "/proc/loadavg"], "interval": 30 } }
// command is a list of words, or a string that sh runs; interval is in seconds (default 60); label
// defaults to the name in capitals. The block is hidden while the token has no readout by its name.
ValueBlock {
    id: root

    property string key
    readonly property var config: (Theme.tokens.readouts ?? {})[key] ?? null
    readonly property var argv: !config ? [] : typeof config.command === "string" ? ["sh", "-c", config.command]
        : Array.isArray(config.command) ? config.command : []
    // Changes only when the command does, not each time the tokens are read again.
    readonly property string argvText: JSON.stringify(argv)
    property var lines: []

    // Forgets the last reading and, while polling, runs the new command at once.
    function rearm() {
        lines = [];
        if (poll.running) {
            poll.restart();
        }
    }

    available: config !== null
    label: config?.label ?? key.toUpperCase()
    value: lines[0] ?? "--"
    detail: lines[1] ?? ""
    detail2: lines[2] ?? ""
    valueSize: 24

    onArgvTextChanged: rearm()
    Component.onCompleted: rearm()

    // Polls only while the block is on screen.
    Timer {
        id: poll

        interval: 1000 * Math.max(1, Number(root.config?.interval) || 60)
        running: root.visible && root.argv.length > 0
        repeat: true
        triggeredOnStart: true
        onTriggered: run.running = true
    }

    Process {
        id: run

        command: root.argv
        stdout: StdioCollector {
            onStreamFinished: root.lines = text.trim().split("\n").filter(line => line !== "")
        }
    }
}
