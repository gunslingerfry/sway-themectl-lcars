import QtQuick
import QtQuick.Particles

// Slow, dim star streaks drifting outward from a clear ring around the centre. Pure QtQuick.Particles;
// the streak image is streak.png beside this file.
// Contract: while running is false the item is hidden and the particle system is stopped, so it costs
// nothing; setting it true again starts from an empty sky. The ring (clearWidth x clearHeight) is
// where streaks are born, which keeps the middle of the screen free for the clock.
Item {
    id: root

    property bool running: true
    property color color: "#fcc19f"
    property real clearWidth: width * 0.3
    property real clearHeight: height * 0.75
    property real emitRate: 12
    property int lifeSpan: 8000
    property real speed: 80
    property real alpha: 0.3

    // 32x32 white streak, 2 px core with a soft edge, transparent tail on the left and bright head on the right.
    // Drawn for this set, by:
    //   magick -size 32x32 xc:white -alpha set -channel A -fx 'i/(w-1)*exp(-pow((j-15.5)/0.9,2))' +channel -strip PNG32:streak.png
    readonly property url streak: Qt.resolvedUrl("streak.png")

    visible: running
    clip: true

    ParticleSystem {
        id: system

        running: root.running
    }

    Emitter {
        id: emitter

        system: system
        anchors.centerIn: parent
        width: root.clearWidth
        height: root.clearHeight
        shape: EllipseShape {
            fill: false
        }
        emitRate: root.emitRate
        lifeSpan: root.lifeSpan
        lifeSpanVariation: root.lifeSpan / 4
        size: 14
        sizeVariation: 6
        endSize: 40
        velocity: TargetDirection {
            targetItem: emitter
            targetVariation: 0
            magnitude: -root.speed
            magnitudeVariation: root.speed / 3
        }
    }

    ImageParticle {
        system: system
        source: root.streak
        color: root.color
        alpha: root.alpha
        alphaVariation: root.alpha / 3
        autoRotation: true
        entryEffect: ImageParticle.Fade
    }
}
