pragma Singleton

import Quickshell
import Quickshell.Io
import QtQuick
import "Modules/Stopwatch.js" as Stopwatch

// The frame's one stopwatch, which every stopwatch block shows (Modules/Stopwatch.qml); its rules
// are Modules/Stopwatch.js. The state is saved to ~/.local/state/lcars/stopwatch.json at each
// change made to it, never as it counts, and read back when the frame starts: it goes on counting
// across a restart by the time it was started.
//
// IPC target "stopwatch": start(), stop(), pause(), resume(), get(). Each change returns "" or why
// it was refused; get() returns Stopwatch.describe() as JSON.
Singleton {
    id: root

    readonly property string stateDir: Quickshell.env("HOME") + "/.local/state/lcars"
    readonly property string path: stateDir + "/stopwatch.json"
    property var current: Stopwatch.idle()
    property real now: Date.now()
    readonly property string phase: current.phase
    readonly property real elapsed: Stopwatch.elapsed(current, now)
    readonly property real share: Stopwatch.share(current, now)
    readonly property string clock: Stopwatch.clock(elapsed)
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

    // From zero, whatever it was doing.
    function start() {
        return change(Stopwatch.start(Date.now()), "");
    }

    function press() {
        return change(Stopwatch.press(current, Date.now()), "");
    }

    function stop() {
        return change(Stopwatch.stop(), "");
    }

    function pause() {
        return change(Stopwatch.pause(current, Date.now()), "not running");
    }

    function resume() {
        return change(Stopwatch.resume(current, Date.now()), "not paused");
    }

    function save() {
        if (dirReady && pending) {
            pending = false;
            file.setText(Stopwatch.serialise(current));
        }
    }

    // Ticks while it counts, on each change of the shown second.
    function follow() {
        tick.stop();
        const wait = Stopwatch.nextTick(current, now);
        if (wait > 0) {
            tick.interval = wait;
            tick.start();
        }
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
                root.current = Stopwatch.parse(text());
                root.now = Date.now();
                root.follow();
            }
        }
    }

    IpcHandler {
        target: "stopwatch"

        // From zero, whatever it was doing.
        function start(): string {
            return root.start();
        }

        function stop(): string {
            return root.stop();
        }

        function pause(): string {
            return root.pause();
        }

        function resume(): string {
            return root.resume();
        }

        function get(): string {
            return Stopwatch.describe(root.current, Date.now());
        }
    }
}
