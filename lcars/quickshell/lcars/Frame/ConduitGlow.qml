import QtQuick
import Quickshell
import ".."

// Light at a conduit joint or open pipe end. It breathes at a pace set by `phase` (0..1), sits at
// the frame's current pressure, and flares as each pulse of the flow passes its place on screen.
// Each source has its own ceiling, fixed by where it sits: some burn strongly, most middling, a
// few barely, and a weak one stays weak under load.
Item {
    id: root

    property real phase: 0
    readonly property real breath: 0.7 + 0.3 * Surge.swing(3.4 + 5.6 * phase, phase)
    property real place: 0
    property real ceiling: 1

    function locate() {
        const at = mapToItem(null, 0, 0);
        place = Surge.place(at.x + (QsWindow.window?.screen?.x ?? 0), at.y);
        const mix = Math.sin(at.x * 12.9898 + at.y * 78.233) * 43758.5453;
        ceiling = 0.4 + 0.6 * (mix - Math.floor(mix));
    }

    // Layout can move this after it was first placed, so find the spot again as each lap begins.
    Connections {
        target: Surge

        function onSweepingChanged() {
            if (Surge.sweeping) {
                root.locate();
            }
        }
    }

    opacity: Math.min(1, ceiling * (breath * Surge.pressure + 0.85 * Surge.boost(place)))
    Component.onCompleted: Qt.callLater(locate)
    onVisibleChanged: Qt.callLater(locate)
}
