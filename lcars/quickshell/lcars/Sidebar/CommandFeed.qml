import QtQuick
import Quickshell.Io

// Runs a readout's command every so often while `active`, and keeps the lines it printed.
// `config` is the readout's entry in the `readouts` token: command is a list of words, or a
// string that sh runs; interval is in seconds (default 60).
//
// fire(button) runs the command at once, the way i3blocks does on a press, with the button in
// its environment: 1 left, 2 middle, 3 right, 4 wheel up, 5 wheel down, and 0 for a timed run,
// which has none. The button is set under both names i3blocks scripts read, BLOCK_BUTTON and
// `button`. Every run also has `key` as BLOCK_NAME and `name`, and the config's optional
// `instance` as BLOCK_INSTANCE and `instance`. Like i3blocks, a press while the command still
// runs is dropped. turn(delta) takes wheel travel and fires 4 or 5 for each full step.
Item {
    id: root

    property string key
    property var config: null
    property bool active: false
    readonly property var argv: !config ? [] : typeof config.command === "string" ? ["sh", "-c", config.command]
        : Array.isArray(config.command) ? config.command : []
    // Changes only when the command does, not each time the tokens are read again.
    readonly property string argvText: JSON.stringify(argv)
    readonly property bool runnable: argv.length > 0
    property var lines: []
    property real turned: 0      // wheel travel not yet spent on a step

    // Forgets the last reading and, while polling, runs the new command at once.
    function rearm() {
        lines = [];
        if (poll.running) {
            poll.restart();
        }
    }

    function fire(button) {
        if (!runnable || run.running) {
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

    function turn(delta) {
        turned += delta;
        if (Math.abs(turned) >= 120) {
            fire(turned > 0 ? 4 : 5);
            turned = 0;
        }
    }

    visible: false
    onArgvTextChanged: rearm()
    Component.onCompleted: rearm()

    Timer {
        id: poll

        interval: 1000 * Math.max(1, Number(root.config?.interval) || 60)
        running: root.active && root.runnable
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
