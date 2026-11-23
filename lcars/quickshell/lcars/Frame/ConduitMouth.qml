import QtQuick
import ".."

// The open end of a duct seen from the side: a lit oval at the cut inside a soft round glow that
// fades out with no edge. Place the item's origin at the centre of the cut; `outward` is +1 when the opening faces
// the positive direction of the run, -1 when it faces back.
ConduitGlow {
    id: root

    property real bore: 8
    property bool vertical: false
    property int outward: 1
    property bool showLip: true        // false leaves only the glow, for an end with no clean opening
    property real spread: 1            // stretches the glow along the duct, for a long opening
    property real reach: 1.9           // glow radius in bores
    property color tone: Surge.light
    readonly property real lip: Math.max(2, bore * 0.3)

    width: 0
    height: 0

    ConduitBloom {   // light spilling from the opening, a little way out in front of it
        x: root.vertical || !root.showLip ? 0 : root.outward * root.bore * 0.3
        y: root.vertical && root.showLip ? root.outward * root.bore * 0.3 : 0
        radius: root.bore * root.reach
        tone: root.tone
        strength: 0.75
        transform: Scale {
            xScale: root.vertical ? 1 : root.spread
            yScale: root.vertical ? root.spread : 1
        }
    }

    Rectangle {      // the mouth itself
        visible: root.showLip
        x: root.vertical ? -root.bore / 2 : -root.lip / 2
        y: root.vertical ? -root.lip / 2 : -root.bore / 2
        width: root.vertical ? root.bore : root.lip
        height: root.vertical ? root.lip : root.bore
        radius: root.lip / 2
        color: Qt.lighter(root.tone, 1.15)
        border.width: 1
        border.color: Qt.darker(root.tone, 1.6)
    }
}
