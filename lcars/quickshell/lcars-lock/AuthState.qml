import QtQuick

// Authorization state machine shared by every output's panel. Knows nothing about PAM: a verifier
// listens to verify(entry) and answers with accept() or reject().
// Contract: submit() is ignored while busy, granted, or given an empty entry; typing after a denial
// clears the denied state; unlocked() fires grantDelay ms after accept() so ACCESS GRANTED is seen.
QtObject {
    id: root

    property string code
    property bool caps: false
    property bool busy: false
    property bool denied: false
    property bool granted: false
    property int grantDelay: 600

    signal verify(string entry)
    signal unlocked()

    function submit(entry) {
        if (busy || granted || entry.length === 0) {
            return;
        }
        denied = false;
        busy = true;
        verify(entry);
    }

    function accept() {
        busy = false;
        granted = true;
        grantTimer.start();
    }

    function reject() {
        busy = false;
        denied = true;
        code = "";
        denyTimer.restart();
    }

    onCodeChanged: {
        if (code.length > 0) {
            denied = false;
        }
    }

    property Timer grantTimer: Timer {
        interval: root.grantDelay
        onTriggered: root.unlocked()
    }

    // ACCESS DENIED clears itself after denyHold ms when nothing is typed.
    property int denyHold: 3000
    property Timer denyTimer: Timer {
        interval: root.denyHold
        onTriggered: root.denied = false
    }
}
