pragma ComponentBehavior: Bound

import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import QtQuick

// LCARS lock screen: one ext-session-lock client, run as its own Quickshell config so a bar crash
// or reload cannot unlock it. Started by bin/lcars-lock.sh, which polls `qs ipc prop get lock secure`
// and falls back to swaylock. Exits 0 after a successful unlock, 1 if the lock cannot be taken.
//
// If this process dies while locked the compositor keeps the session locked; see README "Lock screen".
// Mitigations for upstream Quickshell issues:
//  - #1155/#1401 (surface losing its output on DPMS/unplug): WlSessionLock owns the per-output surfaces,
//    so there is no Variants of ours to go stale; LockSurface null-checks screen and all state is here.
//  - #1402 (reload while locked): file watching is switched off for this process.
//  - #887 (IpcHandler inside a lock surface never registers): the handler is at the root.
ShellRoot {
    id: root

    property bool unlocking: false

    function fail(reason) {
        console.error("lcars-lock: " + reason);
        Qt.exit(1);
    }

    function unlock() {
        unlocking = true;
        lock.locked = false;
        quitTimer.start();
    }

    Component.onCompleted: Quickshell.watchFiles = false

    Auth {
        id: authState

        onUnlocked: root.unlock()
    }

    WlSessionLock {
        id: lock

        locked: true

        LockSurface {
            auth: authState
        }

        onLockStateChanged: {
            if (!locked && !root.unlocking) {
                root.fail("the compositor dropped the session lock (another locker active?)");
            }
        }
    }

    // Lock not confirmed secure in time: another locker holds the session or outputs never got covered.
    Timer {
        interval: 5000
        running: true
        onTriggered: {
            if (!lock.secure && !root.unlocking) {
                root.fail("session lock not acquired within 5 s");
            }
        }
    }

    // Gives the unlock request time to reach the compositor before the process exits.
    Timer {
        id: quitTimer

        interval: 300
        onTriggered: Qt.quit()
    }

    IpcHandler {
        target: "lock"

        readonly property bool secure: lock.secure
    }
}
