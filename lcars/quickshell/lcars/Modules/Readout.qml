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
//
// A click or a step of the wheel runs the command again at once, the way i3blocks does, with the
// button in its environment: 1 left, 2 middle, 3 right, 4 wheel up, 5 wheel down. It is set under
// both names i3blocks scripts read, BLOCK_BUTTON and `button`; a timed run has neither. Every run
// also has the readout's name as BLOCK_NAME and `name`, and its optional `instance` as
// BLOCK_INSTANCE and `instance`. Like i3blocks, a press while the command still runs is dropped.
ValueBlock {
    id: root

    property string key
    readonly property var config: (Theme.tokens.readouts ?? {})[key] ?? null
    readonly property var argv: !config ? [] : typeof config.command === "string" ? ["sh", "-c", config.command]
        : Array.isArray(config.command) ? config.command : []
    // Changes only when the command does, not each time the tokens are read again.
    readonly property string argvText: JSON.stringify(argv)
    property var lines: []
    property real turned: 0      // wheel travel not yet spent on a step

    // Forgets the last reading and, while polling, runs the new command at once.
    function rearm() {
        lines = [];
        if (poll.running) {
            poll.restart();
        }
    }

    // Runs the command now. `button` is 0 for a timed run.
    function fire(button) {
        if (argv.length === 0 || run.running) {
            return;
        }
        const pressed = button > 0 ? String(button) : null;
        const instance = config?.instance === undefined ? null : String(config.instance);
        run.environment = {
            "BLOCK_NAME": key,
            "name": key,
            "BLOCK_INSTANCE": instance,
            "instance": instance,
            "BLOCK_BUTTON": pressed,
            "button": pressed
        };
        run.running = true;
    }

    available: config !== null
    hoverable: argv.length > 0
    onClicked: fire(1)
    onMiddleClicked: fire(2)
    onRightClicked: fire(3)
    onWheel: delta => {
        turned += delta;
        if (Math.abs(turned) >= 120) {
            fire(turned > 0 ? 4 : 5);
            turned = 0;
        }
    }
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
        onTriggered: root.fire(0)
    }

    Process {
        id: run

        command: root.argv
        stdout: StdioCollector {
            onStreamFinished: root.lines = text.trim().split("\n").filter(line => line !== "")
        }
    }
}
