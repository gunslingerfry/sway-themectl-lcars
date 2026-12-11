import Quickshell
import Quickshell.I3
import Quickshell.Io
import QtQuick
import ".."

// The wallpaper of one output: the generated PNG when static, the procedural starfield when
// animated, plain black when off. Fx.wallpaper picks the mode. The build makes the PNGs with
// rsvg-convert; where it made none, the static wallpaper is black and no ship is shown.
Item {
    id: root

    property bool isLeft: true
    property bool middle: false     // neither the leftmost screen nor the rightmost, of three or more
    property string output: ""      // sway output name; a workspace focus on it triggers the warp ("" = any output)
    property real seed: 0           // varies the star layout per output
    property real warpOverride: -1  // >= 0 pins the warp amount (test harness)

    readonly property string generated: Quickshell.env("HOME") + "/.config/themes/active/generated/"
    readonly property string stillPath: generated + "wallpaper-" + (isLeft ? "left" : "right") + ".png"
    readonly property string shipPath: generated + "ship.png"
    // Which of the two PNGs the active theme has; asked again whenever its tokens load.
    property bool hasStill: false
    property bool hasShip: false

    // Plays the 2 s warp ramp (no-op unless animated and Fx.warp).
    function pulse() {
        if (loader.item && loader.item.pulse) {
            loader.item.pulse();
        }
    }

    // The revision makes a new source after a theme switch, which the same path would not.
    component Still: Image {
        source: "file://" + root.stillPath + "?" + Theme.revision
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        cache: false
    }

    // One fullscreen quad. The Timer bounds the repaint cadence: the shader uniforms only change on a tick.
    component Stars: ShaderEffect {
        id: field

        property real time: 0
        property vector2d resolution: Qt.vector2d(width, height)
        property real warp: 0
        property real seed: root.seed
        property real ramp: 0       // animated 0 -> 1 -> 0; copied to `warp` on the next tick
        readonly property double startedAt: Date.now()

        function pulse() {
            if (Fx.warp) {
                warpPulse.restart();
            }
        }

        blending: false
        fragmentShader: Qt.resolvedUrl("../shaders/starfield.frag.qsb")

        Timer {
            interval: Math.round(1000 / Fx.fps)
            running: true
            repeat: true
            onTriggered: {
                field.time = (Date.now() - field.startedAt) / 1000;
                field.warp = root.warpOverride >= 0 ? root.warpOverride : field.ramp;
            }
        }

        SequentialAnimation {
            id: warpPulse

            NumberAnimation {
                target: field
                property: "ramp"
                to: 1
                duration: 1000
                easing.type: Easing.InOutSine
            }

            NumberAnimation {
                target: field
                property: "ramp"
                to: 0
                duration: 1000
                easing.type: Easing.InOutSine
            }
        }

        I3IpcListener {
            subscriptions: ["workspace"]
            onIpcEvent: event => {
                if (event.type !== "workspace") {
                    return;
                }
                const data = JSON.parse(event.data);
                if (data.change === "focus" && (root.output === "" || data.current?.output === root.output)) {
                    field.pulse();
                }
            }
        }
    }

    Loader {
        id: loader

        anchors.fill: parent
        sourceComponent: Fx.wallpaper === "animated" ? starsComponent : Fx.wallpaper === "static" && root.hasStill ? stillComponent : null
    }

    Process {
        id: probe

        command: ["sh", "-c", "test -r \"$1\" && echo still; test -r \"$2\" && echo ship; true", "sh", root.stillPath, root.shipPath]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                const found = text.split("\n");
                root.hasStill = found.includes("still");
                root.hasShip = found.includes("ship");
            }
        }
    }

    Connections {
        target: Theme

        function onRevisionChanged() {
            probe.running = true;
        }
    }

    // The theme's ship, if it names one (`wallpaper.ship`, rendered into generated/ at build time),
    // hanging in the stars. `ship_screens` says which screen of a pair carries it: "left" (the
    // default), "right", or "both", where the left-hand one shows it mirrored so the two face each
    // other across the seam. A lone screen always has it; a middle screen only with "both". `ship_x`
    // and `ship_y` place its centre as a share of the right-hand or a middle screen; the left-hand
    // or lone screen, whose sidebar is on the other edge, mirrors the position across. It never
    // moves, so it costs nothing beyond the stars' own repaint.
    Image {
        readonly property string screens: Theme.wallpaper("ship_screens", "left")
        readonly property bool paired: Quickshell.screens.length > 1
        readonly property bool here: !paired || screens === "both" || !root.middle && screens === (root.isLeft ? "left" : "right")
        readonly property real across: Theme.wallpaper("ship_x", 0.47)

        visible: Theme.wallpaper("ship", "") !== "" && root.hasShip && here && Fx.wallpaper !== "off"
        mirror: paired && root.isLeft && screens === "both"
        source: visible ? "file://" + root.shipPath + "?" + Theme.revision : ""
        height: Math.round(root.height * Theme.wallpaper("ship_height", 0.7))
        width: implicitHeight > 0 ? Math.round(height * implicitWidth / implicitHeight) : height
        x: Math.round(root.width * (root.isLeft ? 1 - across : across) - width / 2)
        y: Math.round(root.height * Theme.wallpaper("ship_y", 0.5) - height / 2)
        sourceSize.height: height
        fillMode: Image.PreserveAspectFit
        asynchronous: true
        cache: false
    }

    Component {
        id: starsComponent

        Stars {}
    }

    Component {
        id: stillComponent

        Still {}
    }
}
