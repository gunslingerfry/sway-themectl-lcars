import Quickshell
import Quickshell.Io
import QtQuick
import "Modules/Countdown.js" as Countdown

// One countdown, of the two the frame keeps (TimerState); its rules are Modules/Countdown.js.
// `key` tells the second from the first in its file's name, and `tag` in what is shown: a tag has
// no digit, since a gauge's label takes its first number for the reading.
// The default length is the `timer.minutes` token, 25 without it; the length it was last started
// with or set to is kept, and is what a press starts next.
// The state is saved to ~/.local/state/lcars/timer.json, or timer-<key>.json, at each change made
// to it, and when it reaches zero, never as it counts, and read back when the frame starts: a run
// goes on across a restart by its end time. At zero it is done until cleared, and notify-send,
// where installed, says so at normal urgency and asks for no sound.
// Each change returns "" or why it was refused.
Scope {
    id: root

    property string key: ""
    property string tag: ""           // what its label and its notification add to tell it from the first
    readonly property string stateDir: Quickshell.env("HOME") + "/.local/state/lcars"
    readonly property string path: stateDir + "/timer" + (key === "" ? "" : "-" + key) + ".json"
    readonly property real fallback: {
        const minutes = Number(Theme.lookup("timer", "minutes", 25));
        return (isFinite(minutes) && minutes > 0 ? minutes : 25) * 60000;
    }
    property var current: Countdown.idle()
    property real now: Date.now()
    readonly property string phase: current.phase
    readonly property real left: Countdown.remaining(current, now, fallback)
    readonly property real share: Countdown.share(current, now, fallback)
    readonly property string clock: Countdown.clock(left)
    property real carried: 0          // wheel movement short of a step
    property bool touched: false      // changed before the saved state was read: that read is ignored
    property bool dirReady: false
    property bool pending: false

    // Takes `next`, or refuses with `refusal` when it is null. Returns "" or the refusal.
    function change(next, refusal) {
        if (next === null) {
            return refusal;
        }
        touched = true;
        current = next;
        now = Date.now();
        pending = true;
        save();
        follow();
        return "";
    }

    // A run of `minutes`; 0 for the length it last had, or the default one.
    function start(minutes) {
        return change(Countdown.start(current, minutes, Date.now(), fallback), "");
    }

    function press() {
        return change(Countdown.press(current, Date.now(), fallback), "");
    }

    function stop() {
        return change(Countdown.stop(current), "");
    }

    function pause() {
        return change(Countdown.pause(current, Date.now()), "not running");
    }

    function resume() {
        return change(Countdown.resume(current, Date.now()), "not paused");
    }

    function add(minutes) {
        return change(Countdown.add(current, minutes, Date.now(), fallback), "done: clear it first");
    }

    // Steps of the block's own controls, down for a negative number (Countdown.nudge()).
    function nudge(notches) {
        return change(Countdown.nudge(current, notches, Date.now(), fallback), "done: clear it first");
    }

    // A wheel event's angle delta: a step for each notch, up adds.
    function wheel(delta) {
        const turned = Countdown.wheel(carried, delta);
        carried = turned.rest;
        if (turned.steps !== 0) {
            nudge(turned.steps);
        }
    }

    // What the IPC target's get() prints.
    function describe() {
        return Countdown.describe(current, Date.now(), fallback);
    }

    function save() {
        if (dirReady && pending) {
            pending = false;
            file.setText(Countdown.serialise(current));
        }
    }

    // Ticks while a run counts down, on each change of the shown second.
    function follow() {
        tick.stop();
        if (Countdown.due(current, now)) {
            ring();
        } else if (current.phase === "running") {
            tick.interval = Countdown.nextTick(current, now);
            tick.start();
        }
    }

    function ring() {
        change(Countdown.finish(current), "");
        Quickshell.execDetached(["sh", "-c", 'command -v notify-send >/dev/null && exec notify-send -a "$1" -u normal -h boolean:suppress-sound:true "$1" "$2"',
            "sh", Theme.relabel("Timer") + (tag === "" ? "" : " " + tag), Theme.label("timer_done", "DONE") + " · " + Countdown.clock(current.total)]);
    }

    Timer {
        id: tick

        onTriggered: {
            root.now = Date.now();
            root.follow();
        }
    }

    Process {
        command: ["mkdir", "-p", root.stateDir]
        running: true
        onExited: {
            root.dirReady = true;
            root.save();
        }
    }

    FileView {
        id: file

        path: root.path
        atomicWrites: true
        printErrors: false
        onLoaded: {
            if (!root.touched) {
                root.current = Countdown.parse(text());
                root.now = Date.now();
                root.follow();
            }
        }
    }
}
