import QtQuick
import "../Sway"
import ".."

// Soft almond band that crosses the header bar of the focused output every 10 to 12 seconds.
// Sits over `head` (the header bar item); nothing is drawn or animated between sweeps.
Item {
    id: root

    required property var screen
    required property Item head

    readonly property int bandWidth: 140
    readonly property real bandAlpha: 0.25
    readonly property int sweepMs: 2400
    readonly property int minGapMs: 10000
    readonly property int maxGapMs: 12000
    readonly property bool focusedHere: SwayTree.list.some(w => w.focused && w.output === screen.name)
    readonly property color almond: Theme.color("almond")
    readonly property color edge: Qt.rgba(almond.r, almond.g, almond.b, 0)
    readonly property color core: Qt.rgba(almond.r, almond.g, almond.b, bandAlpha)

    x: head.x
    y: head.y
    width: head.width
    height: head.height
    clip: true
    visible: animation.running

    function nextGap() {
        return minGapMs + Math.random() * (maxGapMs - minGapMs);
    }

    function sweep() {
        animation.restart();
    }

    Timer {
        id: timer

        running: Fx.sweep && root.focusedHere && !Alert.active && !Theme.conduit   // conduit themes sweep the ducts instead
        repeat: true
        interval: root.nextGap()
        onTriggered: {
            root.sweep();
            interval = root.nextGap();
        }
    }

    Rectangle {
        id: band

        width: root.bandWidth
        height: parent.height
        x: -width
        gradient: Gradient {
            orientation: Gradient.Horizontal

            GradientStop { position: 0; color: root.edge }
            GradientStop { position: 0.5; color: root.core }
            GradientStop { position: 1; color: root.edge }
        }
    }

    NumberAnimation {
        id: animation

        target: band
        property: "x"
        from: -root.bandWidth
        to: root.width
        duration: root.sweepMs
        easing.type: Easing.InOutSine
    }
}
