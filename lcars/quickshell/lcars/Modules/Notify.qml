import Quickshell
import Quickshell.Io
import QtQuick
import "../Frame"
import ".."

// Unread count and do-not-disturb flag published by the lcars-notify shell; click toggles its centre.
// A newer `critical` timestamp than the one seen at load raises the red alert.
Block {
    id: root

    readonly property string path: Quickshell.env("HOME") + "/.local/state/lcars/notify.json"
    property int count: -1
    property bool dnd: false
    property real criticalSeen: -1   // -1 until the first read, which only sets the baseline
    readonly property string line: Theme.relabel(label) + " " + (count < 0 ? "–" : count) + (dnd ? " DND" : "")   // its one line on a strip

    label: "Notify"
    hoverable: true
    // Shown only while the set's notification service is in use: sway-themectl records that as the
    // `notifications` offer. A machine with no such record has always run the service, so it shows.
    available: Theme.lookup("offers", "notifications", true) === true
    quiet: count === 0              // nothing waiting; not while the count is unknown
    // The flag line above the label line, which carries the count at its other end.
    implicitHeight: dndText.implicitHeight + labelHeight + 2 * padding
    onClicked: Quickshell.execDetached(["qs", "ipc", "-c", "lcars-notify", "call", "notifs", "toggleCenter"])

    function noteCritical(stamp) {
        if (criticalSeen >= 0 && stamp > criticalSeen) {
            Alert.raise();
        }
        criticalSeen = stamp;
    }

    FileView {
        path: root.path
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            try {
                const state = JSON.parse(text());
                root.count = state.count;
                root.dnd = state.dnd === true;
                root.noteCritical(state.critical ?? 0);
            } catch (e) {
                root.count = -1;
            }
        }
        onLoadFailed: root.count = -1
    }

    Text {
        id: countText

        anchors {
            left: root.mirrored ? undefined : parent.left
            right: root.mirrored ? parent.right : undefined
            margins: root.padding
        }
        y: root.labelItem.y + root.labelItem.baselineOffset - baselineOffset   // baselines matched
        text: root.count < 0 ? "–" : root.count
        color: Theme.blockInk
        font.family: Theme.displayFamily
        font.hintingPreference: Font.PreferFullHinting
        font.pixelSize: 28
    }

    Text {
        id: dndText

        anchors {
            top: parent.top
            left: root.mirrored ? parent.left : undefined
            right: root.mirrored ? undefined : parent.right
            margins: root.padding
        }
        visible: root.dnd
        text: "DND"
        color: Theme.blockInk   // sunflower vanishes on the barley block
        font.family: Theme.displayFamily
        font.hintingPreference: Font.PreferFullHinting
        font.pixelSize: root.labelSize
    }
}
