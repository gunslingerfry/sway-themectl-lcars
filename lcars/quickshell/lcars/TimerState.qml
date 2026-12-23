pragma Singleton

import Quickshell
import Quickshell.Io
import QtQuick

// The frame's two countdowns, which the timer blocks show (Modules/Countdown.qml): `first`, and
// `second` for a block with room for two, or one listed as `timer:2`. Each is a TimerUnit, with
// its own file, and each goes on with no timer block in the layout.
//
// IPC targets "timer" and "timer2": start(minutes), stop(), pause(), resume(), add(minutes), get().
// Each change returns "" or why it was refused; get() returns Countdown.describe() as JSON.
Singleton {
    id: root

    readonly property TimerUnit first: TimerUnit {}
    readonly property TimerUnit second: TimerUnit {
        key: "2"
        tag: "II"
    }

    IpcHandler {
        target: "timer"

        // A run of `minutes`; 0 for the length it last had, or the default one.
        function start(minutes: real): string {
            return root.first.start(minutes);
        }

        function stop(): string {
            return root.first.stop();
        }

        function pause(): string {
            return root.first.pause();
        }

        function resume(): string {
            return root.first.resume();
        }

        // Minutes to add, or with a minus to take away.
        function add(minutes: real): string {
            return root.first.add(minutes);
        }

        function get(): string {
            return root.first.describe();
        }
    }

    IpcHandler {
        target: "timer2"

        function start(minutes: real): string {
            return root.second.start(minutes);
        }

        function stop(): string {
            return root.second.stop();
        }

        function pause(): string {
            return root.second.pause();
        }

        function resume(): string {
            return root.second.resume();
        }

        function add(minutes: real): string {
            return root.second.add(minutes);
        }

        function get(): string {
            return root.second.describe();
        }
    }
}
