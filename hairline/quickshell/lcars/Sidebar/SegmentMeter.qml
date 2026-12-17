import QtQuick
import ".."

// Hairline theme: a tick bar. A hairline baseline with 2 px ticks every `pitch` px, the ticks up
// to `fraction` (0..1) lit, the rest faint. Every lit tick has one colour: `lit`, or the warning or
// urgent colour once `alarm` has passed warnAt or critAt (also 0..1 along the bar) while
// `rising`, or fallen below them otherwise. `alarm` is `fraction` unless the owner gives another,
// such as a slower average, on the same scale. Where each zone begins stands one taller tick in its
// colour.
// Keeps the members of lcars/Sidebar/SegmentMeter.qml, `spacing` (the gap between ticks) included.
Item {
    id: root

    property real fraction: 0
    property real alarm: fraction
    property real warnAt: NaN        // no warning zone unless set
    property real critAt: NaN
    property bool rising: true
    property color lit: Theme.role("frame_secondary")
    property int spacing: 3
    readonly property int pitch: 5
    readonly property int count: Math.max(1, Math.floor((width + spacing) / pitch))
    readonly property real track: Theme.lookup("hairline", "track", 0.24)
    readonly property color state: (rising ? alarm >= critAt : alarm < critAt) ? Theme.role("urgent")
        : (rising ? alarm >= warnAt : alarm < warnAt) ? Theme.role("warning") : lit
    readonly property int warnTick: mark(warnAt)
    readonly property int critTick: mark(critAt)

    // The tick where the zone of a threshold begins: the first past it while rising, else the
    // last below it; -1 for an unset threshold.
    function mark(at) {
        if (!isFinite(at) || at < 0 || at > 1) {
            return -1;
        }
        const index = rising ? Math.floor(at * count) : Math.ceil(at * count) - 1;
        return Math.max(0, Math.min(count - 1, index));
    }

    Rectangle {
        y: root.height - height
        width: root.width
        height: 1
        color: Qt.alpha(root.lit, root.track)
    }

    Repeater {
        model: root.count

        Rectangle {
            required property int index
            readonly property bool on: index < Math.round(root.fraction * root.count) || (index === 0 && root.fraction > 0)
            readonly property bool marks: index === root.warnTick || index === root.critTick

            x: index * root.pitch
            y: marks ? -2 : 0
            width: root.pitch - root.spacing
            height: root.height + (marks ? 4 : 0)
            color: index === root.critTick ? Theme.role("urgent")
                : index === root.warnTick ? Theme.role("warning")
                : on ? root.state : Qt.alpha(root.lit, root.track)
        }
    }
}
