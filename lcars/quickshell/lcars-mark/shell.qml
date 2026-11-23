import Quickshell
import QtQuick

// The mark round a screen recording: an outline just outside the recorded area and a running
// clock beside it, on each screen the area touches, in the active theme's colours and fonts. It
// draws what its environment describes and stays until it is killed. bin/record-screend starts
// and stops it.
//   RECORDING_AREA    the recorded area as "x,y WxH" in desk coordinates, the form slurp prints
//                     and wf-recorder -g takes. Required: without a valid one this exits.
//   RECORDING_SINCE   when the recording began, in epoch seconds. Defaults to now.
// By hand:  RECORDING_AREA="100,200 800x600" qs -c lcars-mark -n -d
//           qs kill -c lcars-mark
ShellRoot {
    id: root

    readonly property var given: /^(-?\d+),(-?\d+) (\d+)x(\d+)$/.exec(Quickshell.env("RECORDING_AREA") ?? "")
    readonly property rect area: given ? Qt.rect(Number(given[1]), Number(given[2]), Number(given[3]), Number(given[4]))
                                       : Qt.rect(0, 0, 0, 0)
    readonly property real since: Number(Quickshell.env("RECORDING_SINCE")) || Date.now() / 1000

    Component.onCompleted: {
        if (!given) {
            console.error("lcars-mark: RECORDING_AREA must be \"x,y WxH\"; got \"" + (Quickshell.env("RECORDING_AREA") ?? "") + "\"");
            Qt.callLater(Qt.quit);      // quitting only takes effect once the shell is running
        }
    }

    Variants {
        model: Quickshell.screens
        delegate: Mark {
            required property var modelData

            monitor: modelData
            desk: root.area
            since: root.since
        }
    }
}
