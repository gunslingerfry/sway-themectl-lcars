import QtQuick
import ".."

// A bar of discrete segments, lit from the left up to `fraction` (0..1). Segments past warnAt and
// critAt (also 0..1 along the bar) are warning- and urgent-coloured, like a level meter; unlit
// segments stay faintly visible. Used by conduit themes in place of the pill meters.
Row {
    id: root

    property real fraction: 0
    property real warnAt: 2          // beyond the bar: no warning zone unless set
    property real critAt: 2
    property color lit: Theme.role("frame_secondary")
    readonly property int pitch: 7
    readonly property int count: Math.max(1, Math.floor((width + spacing) / pitch))

    spacing: 2

    Repeater {
        model: root.count

        Rectangle {
            required property int index
            readonly property real at: (index + 1) / root.count
            readonly property color tone: at > root.critAt ? Theme.role("urgent") : at > root.warnAt ? Theme.role("warning") : root.lit
            readonly property bool on: index < Math.round(root.fraction * root.count) || (index === 0 && root.fraction > 0)

            width: root.pitch - root.spacing
            height: root.height
            color: on ? tone : Qt.alpha(tone, 0.16)
        }
    }
}
