import Quickshell
import Quickshell.Wayland
import QtQuick
import "../Sidebar"
import ".."

// Full-screen click-through surface that paints the frame of one screen.
// Only the painted frame pieces receive input; the content area falls through to the windows below.
PanelWindow {
    id: root

    required property bool isLeft
    property bool away: false   // the single-screen frame instead of the left or right one
    property bool middle: false   // the frame without a sidebar, for a screen between two others
    readonly property Item chrome: layout.item as Item

    signal tributeRequested()

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.namespace: "lcars-frame"
    mask: Region {
        Region { item: root.chrome?.topElbowItem?.barHit ?? null }
        Region { item: root.chrome?.topElbowItem?.sideHit ?? null }
        Region { item: root.chrome?.bottomElbowItem?.barHit ?? null }
        Region { item: root.chrome?.bottomElbowItem?.sideHit ?? null }
        Region { item: root.chrome ? root.chrome.headItem : null }
        Region { item: root.chrome ? root.chrome.footItem : null }
        Region { item: root.chrome ? root.chrome.sideItem : null }
        Region { item: root.chrome?.popped ?? null }
    }

    Loader {
        id: layout

        anchors.fill: parent
        sourceComponent: root.away ? awayFrame : root.isLeft ? leftFrame : root.middle ? middleFrame : rightFrame
        layer.enabled: Fx.drift
        layer.effect: Drift {}
    }

    Loader {
        anchors.fill: parent
        active: root.chrome !== null
        sourceComponent: effects
    }

    Connections {
        target: layout.item
        ignoreUnknownSignals: true

        function onTributeRequested() {
            root.tributeRequested();
        }
    }

    // Luminance noise evolving over the cached frame texture, so every piece reads as backlit gel
    // with a lamp of its own. Only `time` changes per tick; depth and period are Fx settings, and
    // `strain` follows the one-minute load so a working box dims its surround and burns its lamps
    // brighter.
    component Drift: ShaderEffect {
        id: drift

        readonly property int tickMs: 100
        // 0 at half the threads busy, 1 at twice oversubscribed, scaled by the gain and capped.
        property real strain: Fx.strain ? Math.min(1, Fx.strainGain * Math.max(0, (SystemStats.load / SystemStats.threads - 0.5) / 1.5)) : 0
        // Mirrors TIME_WRAP in drift.frag: every lamp tempo completes whole cycles by this many
        // periods, so `time` can wrap there without a jump.
        readonly property int timeWrap: 2048
        readonly property double startedAt: Date.now()
        property real time: 0
        property real depth: Fx.driftDepth
        property real period: Fx.driftPeriod

        Behavior on strain {
            NumberAnimation {
                duration: 3000
                easing.type: Easing.InOutSine
            }
        }
        property vector2d resolution: Qt.vector2d(width, height)

        fragmentShader: Qt.resolvedUrl("../shaders/drift.frag.qsb")

        Timer {
            interval: drift.tickMs
            running: Fx.drift && root.visible
            repeat: true
            onTriggered: drift.time = (Date.now() - drift.startedAt) / 1000 % (drift.timeWrap * drift.period)
        }
    }

    Component {
        id: effects

        Item {
            Sweep {
                screen: root.screen
                head: root.chrome.headItem
            }

            RedAlert {
                anchors.fill: parent
                chrome: root.chrome
            }
        }
    }

    Component {
        id: leftFrame

        FrameLeft {
            screen: root.screen
        }
    }

    Component {
        id: rightFrame

        FrameRight {
            screen: root.screen
        }
    }

    Component {
        id: middleFrame

        FrameMiddle {
            screen: root.screen
        }
    }

    Component {
        id: awayFrame

        FrameAway {
            screen: root.screen
        }
    }
}
