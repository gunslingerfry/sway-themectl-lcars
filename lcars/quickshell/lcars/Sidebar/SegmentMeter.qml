import QtQuick
import ".."

// A bar of discrete segments, lit from the left up to `fraction` (0..1). While `rising`, the
// segments past warnAt and critAt (also 0..1 along the bar) are warning- and urgent-coloured,
// like a level meter. Otherwise low is bad, and the whole bar takes the warning or the urgent
// colour once `fraction` has fallen below warnAt or critAt. Unlit segments stay faintly visible.
// Used by conduit themes in place of the pill meters.
Row {
    id: root

    property real fraction: 0
    property real warnAt: NaN        // no warning zone unless set
    property real critAt: NaN
    property bool rising: true
    property color lit: Theme.role("frame_secondary")
    readonly property int pitch: 7
    readonly property int count: Math.max(1, Math.floor((width + spacing) / pitch))

    spacing: 2

    Repeater {
        model: root.count

        Rectangle {
            required property int index
            readonly property real at: (index + 1) / root.count
            readonly property color tone: (root.rising ? at > root.critAt : root.fraction < root.critAt) ? Theme.role("urgent")
                : (root.rising ? at > root.warnAt : root.fraction < root.warnAt) ? Theme.role("warning") : root.lit
            readonly property bool on: index < Math.round(root.fraction * root.count) || (index === 0 && root.fraction > 0)

            width: root.pitch - root.spacing
            height: root.height
            color: on ? tone : Qt.alpha(tone, 0.16)
        }
    }
}
