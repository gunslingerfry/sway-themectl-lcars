import QtQuick
import ".."

// The face of a conduit theme's bare screen: a dark panel outlined in `tone`, with scanlines and
// a faint band that rolls down the tube. `lit` (0..1) brightens it while the sweep's light passes,
// and `flare` lifts it for a moment. `seed` (0..1) sets the band's speed and timing, so two
// screens do not roll together. The band stands still while `running` is false, for a screen
// that is not being shown.
Rectangle {
    id: root

    property color tone: Theme.role("frame_primary")
    property real lit: 0
    property real flare: 0
    property real seed: 0
    property bool running: true
    readonly property real glow: 0.1 + 0.15 * lit + 0.6 * flare

    color: Qt.rgba(tone.r * glow, tone.g * glow, tone.b * glow, 1)
    border.width: Theme.geometry("border")
    border.color: Qt.lighter(tone, 1 + 0.6 * lit)
    clip: true

    // Scanlines, painted once per size.
    Canvas {
        anchors.fill: parent
        anchors.margins: parent.border.width
        onPaint: {
            const ctx = getContext("2d");
            ctx.clearRect(0, 0, width, height);
            ctx.fillStyle = Qt.rgba(0, 0, 0, 0.28);
            for (let y = 0; y < height; y += 3) {
                ctx.fillRect(0, y, width, 1);
            }
        }
    }

    Rectangle {
        // It rolls down the tube at a fixed speed, read off the shared clock: about 5 px a
        // step. After leaving the bottom it stays away for a stretch.
        readonly property real speed: 46 + 8 * root.seed            // px per second
        readonly property real lap: root.height + height + 260 + 400 * root.seed

        width: parent.width
        height: 34
        y: root.running ? -height + (Surge.beat * speed + root.seed * 900) % lap : -height
        visible: y < root.height
        gradient: Gradient {
            GradientStop { position: 0; color: Qt.alpha(root.tone, 0) }
            // It flares when the outer sweep's light is on this screen at the same moment.
            GradientStop { position: 0.8; color: Qt.alpha(root.tone, 0.09 + 0.14 * root.lit) }
            GradientStop { position: 1; color: Qt.alpha(root.tone, 0) }
        }
    }
}
