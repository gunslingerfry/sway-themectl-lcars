pragma Singleton

import Quickshell
import Quickshell.Io
import QtQuick
import "Awake.js" as AwakeLib

// Whether the screens are kept from going idle, one state for the whole frame: each screen's
// Frame/FrameSurfaces holds an idle inhibitor while `on`, and Modules/Awake.qml shows and sets it.
// Off whenever the frame starts, and kept nowhere, so a forgotten one cannot keep a screen on for
// ever. A limit ends it after that many minutes; the limits a click and a right click choose from
// are the `awake.limits` token (limits() in Awake.js).
//
// IPC target "awake": on(), off(), toggle(), next(), minutes(n), get().
Singleton {
    id: root

    property bool on: false
    property real minutes: 0     // the limit in force, 0 for until turned off
    property int index: -1       // its place in `limits`, -1 when it is not there
    property real endsAt: 0      // when the limit ends, ms since the epoch; 0 without one
    property real now: Date.now()
    readonly property var limits: AwakeLib.limits(Theme.lookup("awake", "limits", null))
    readonly property real left: on ? AwakeLib.left(endsAt, now) : -1    // seconds; -1 without a limit

    // On for `span` minutes, 0 for until turned off.
    function start(span) {
        now = Date.now();
        minutes = span;
        index = limits.indexOf(span);
        endsAt = span > 0 ? now + span * 60000 : 0;
        on = true;
        if (endsAt > 0) {
            tick.restart();
        } else {
            tick.stop();
        }
    }

    function stop() {
        tick.stop();
        on = false;
        minutes = 0;
        index = -1;
        endsAt = 0;
    }

    // What a click does: on with the first limit, or off.
    function toggle() {
        if (on) {
            stop();
        } else {
            start(limits[0]);
        }
    }

    // What a right click does: on with the next limit (nextIndex() in Awake.js).
    function step() {
        start(limits[AwakeLib.nextIndex(limits.length, index, on)]);
    }

    // Runs only while a limit does: wakes when the time left, in whole minutes, changes, and ends it.
    Timer {
        id: tick

        interval: Math.max(1, AwakeLib.untilChange(root.endsAt, root.now))
        onTriggered: {
            root.now = Date.now();
            if (root.now >= root.endsAt) {
                root.stop();
            } else {
                restart();
            }
        }
    }

    IpcHandler {
        target: "awake"

        // On as a click turns it on; left as it is when on already.
        function on(): void {
            if (!root.on) {
                root.toggle();
            }
        }

        function off(): void {
            root.stop();
        }

        function toggle(): void {
            root.toggle();
        }

        // What a right click does.
        function next(): void {
            root.step();
        }

        // On for `count` minutes, 0 for until turned off; "" when on, else why not.
        function minutes(count: real): string {
            const refusal = AwakeLib.refusal(count);
            if (refusal === "") {
                root.start(count);
            }
            return refusal;
        }

        // JSON { on, limit, left, limits }: the limit in minutes, 0 for none; the seconds left, null
        // for no limit; the limits a right click steps through.
        function get(): string {
            root.now = Date.now();
            return AwakeLib.snapshot(root.on, root.minutes, root.left, root.limits);
        }
    }
}
