pragma Singleton

import Quickshell
import Quickshell.Io
import QtQuick
import "Backlight.js" as BacklightLib
import "Modules/Countdown.js" as Countdown

// The screen's backlight, one for the whole frame: the device bin/lcars-backlight finds when the
// frame starts, its level, and changes to it, which the helper makes one at a time. `available` is
// false where the machine has none. sysfs tells no one of a change, so read() looks again; a
// backlight block calls it while it shows. A change moves by the `backlight.step` token, in per
// cent, and never goes below `backlight.floor` (Backlight.js reads both).
//
// IPC target "backlight": up(), down(), set(percent), get().
Singleton {
    id: root

    readonly property string helper: Quickshell.env("HOME") + "/.config/themes/active/bin/lcars-backlight"
    readonly property real step: BacklightLib.step(Theme.lookup("backlight", "step", 5))
    readonly property real floor: BacklightLib.floor(Theme.lookup("backlight", "floor", 1))
    property string device: ""
    property string dir: ""
    property int maximum: 0
    property int raw: 0
    property string error: ""        // why the last change failed, or ""
    readonly property bool available: device !== "" && maximum > 0
    readonly property real percent: BacklightLib.percent(raw, maximum)      // NaN without a device
    property var waiting: []         // changes asked for while the helper runs (Backlight.js)
    property real carried: 0         // wheel movement short of a notch

    // Asks for a change; it is made after those already waiting.
    function change(item) {
        if (!available) {
            return;
        }
        waiting = BacklightLib.queue(waiting, item);
        next.restart();
    }

    function up(count) {
        change({ "notches": count });
    }

    function down(count) {
        change({ "notches": -count });
    }

    // Sets the level to `value` per cent; "" or why not.
    function set(value) {
        const refusal = !available ? "no backlight device" : BacklightLib.refusal(value);
        if (refusal === "") {
            change({ "percent": value });
        }
        return refusal;
    }

    // A wheel event's angle delta: a step for each notch, up brightens.
    function wheel(delta) {
        const turned = Countdown.wheel(carried, delta);
        carried = turned.rest;
        if (turned.steps !== 0) {
            up(turned.steps);
        }
    }

    // Reads the level again, at once.
    function read() {
        if (!available) {
            return;
        }
        level.reload();
        const value = parseInt(level.text(), 10);
        if (isFinite(value)) {
            raw = value;
        }
    }

    // Takes the helper's answer.
    function take(text) {
        let told = null;
        try {
            told = JSON.parse(text);
        } catch (e) {
        }
        if (told === null || typeof told !== "object") {
            return;
        }
        device = String(told.device ?? "");
        dir = String(told.dir ?? "");
        maximum = Math.max(0, Math.floor(Number(told.max) || 0));
        raw = Math.max(0, Math.floor(Number(told.raw) || 0));
        error = String(told.error ?? "");
        if (error !== "") {
            console.warn("BacklightState: " + error);
        }
    }

    Component.onCompleted: {
        helperRun.command = [helper, "get"];
        helperRun.running = true;
    }

    Process {
        id: helperRun

        stdout: StdioCollector {
            onStreamFinished: root.take(text)
        }
        onRunningChanged: {
            if (!running) {
                next.restart();
            }
        }
    }

    // Starts the first waiting change once the helper is free, a turn of the event loop after it
    // ends, so that its answer has been taken.
    Timer {
        id: next

        interval: 1
        onTriggered: {
            if (helperRun.running || root.waiting.length === 0) {
                return;
            }
            const item = root.waiting[0];
            root.waiting = root.waiting.slice(1);
            helperRun.command = [root.helper].concat(BacklightLib.args(item, root.step, root.floor));
            helperRun.running = true;
        }
    }

    FileView {
        id: level

        path: root.dir !== "" ? root.dir + "/brightness" : ""
        blockAllReads: true
        printErrors: false
    }

    IpcHandler {
        target: "backlight"

        // A step brighter, as a notch of the wheel; "" or why not.
        function up(): string {
            root.up(1);
            return root.available ? "" : "no backlight device";
        }

        // A step darker, never below the floor; "" or why not.
        function down(): string {
            root.down(1);
            return root.available ? "" : "no backlight device";
        }

        // The level in per cent, from 0 to 100, raised to the floor; "" or why not.
        function set(percent: real): string {
            return root.set(percent);
        }

        // JSON { device, percent, raw, max, step, floor, error }: percent is null without a device,
        // and error says why the last change failed.
        function get(): string {
            root.read();
            return JSON.stringify({
                "device": root.device,
                "percent": root.available ? root.percent : null,
                "raw": root.raw,
                "max": root.maximum,
                "step": root.step,
                "floor": root.floor,
                "error": root.error
            });
        }
    }
}
