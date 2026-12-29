import QtQuick
import Quickshell
import Quickshell.Io
import "Common"

// Everything one output shows while locked, as a plain Item so a harness can host it in a window.
// Contract: auth is an AuthState; every output's panel mirrors auth.code, so typing on whichever
// output holds keyboard focus is visible on all of them. The star streaks, the ducts' motion, and the header sweep run
// when the effective lockfx is on (the sweep also needs the sweep flag): fx.json (the frame's runtime overrides) wins over tokens.effects,
// and both are read once. The wallpaper and the theme's ship stand behind, as on the desktop,
// unless the wallpaper is switched off there; the ship is dimmed so the clock stays readable.
Item {
    id: root

    required property var auth
    property string outputName
    property bool leftmost: false
    property string fxPath: Quickshell.env("HOME") + "/.local/state/lcars/fx.json"
    property var fxOverride: ({})

    readonly property bool lockFx: effectiveFx("lockfx")
    readonly property bool sweepFx: effectiveFx("sweep")
    readonly property bool wallpaperOff: (fxOverride?.wallpaper ?? Theme.tokens.effects?.wallpaper) === "off"
    readonly property string generated: "file://" + Quickshell.env("HOME") + "/.config/themes/active/generated/"

    readonly property string wallpaper: "file://" + Quickshell.env("HOME") + "/.config/themes/active/generated/wallpaper-" + (leftmost ? "left" : "right") + ".png"

    // The effects flag `key` (lockfx, sweep) a settings object states, or undefined. A preset stands in
    // for a flag it does not spell out.
    function fxFlagOf(settings, key) {
        if (!settings) {
            return undefined;
        }
        if (settings[key] !== undefined) {
            return settings[key] === true || settings[key] === "true";
        }
        return ({ "full": true, "low": false })[settings.preset];
    }

    // The flag as fx.json states it, else as the tokens do, else on.
    function effectiveFx(key) {
        const stated = fxFlagOf(fxOverride, key);
        if (stated !== undefined) {
            return stated;
        }
        const fromTokens = fxFlagOf(Theme.tokens.effects, key);
        return fromTokens !== undefined ? fromTokens : true;
    }

    FileView {
        path: root.fxPath
        printErrors: false
        onLoaded: {
            try {
                root.fxOverride = JSON.parse(text());
            } catch (e) {
                console.warn("LockContent: invalid " + root.fxPath + ": " + e);
            }
        }
    }

    Rectangle {
        anchors.fill: parent
        color: Theme.color("black")
    }

    Image {
        anchors.fill: parent
        visible: !root.wallpaperOff
        source: root.wallpaper
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
    }

    // The theme's ship, placed by the rule the desktop's wallpaper follows (Modules/WallpaperView
    // in the frame): `ship_screens` picks the screen of a pair, a lone screen always has it, and
    // the left-hand or lone screen mirrors the position across.
    Image {
        readonly property string screens: Theme.wallpaper("ship_screens", "left")
        readonly property bool paired: Quickshell.screens.length > 1
        readonly property bool here: !paired || screens === "both" || screens === (root.leftmost ? "left" : "right")
        readonly property bool isLeft: root.leftmost || !paired
        readonly property real across: Theme.wallpaper("ship_x", 0.47)
        readonly property bool wanted: Theme.wallpaper("ship", "") !== "" && here && !root.wallpaperOff

        visible: wanted && status === Image.Ready
        opacity: 0.35
        mirror: paired && root.leftmost && screens === "both"
        source: wanted ? root.generated + "ship.png" : ""
        height: Math.round(root.height * Theme.wallpaper("ship_height", 0.7))
        width: implicitHeight > 0 ? Math.round(height * implicitWidth / implicitHeight) : height
        x: Math.round(root.width * (isLeft ? 1 - across : across) - width / 2)
        y: Math.round(root.height * Theme.wallpaper("ship_y", 0.5) - height / 2)
        sourceSize.height: height
        fillMode: Image.PreserveAspectFit
        asynchronous: true
    }

    Starfield {
        anchors.fill: parent
        running: root.lockFx
        color: Theme.role("text_label")
    }

    // Conduit themes frame the screen in ductwork; the others in the LCARS bars.
    readonly property bool conduit: Theme.geometry("conduit") > 0

    DuctFrame {
        visible: root.conduit
        anchors.fill: parent
        barH: Theme.geometry("h")
        outerR: Theme.geometry("R")
        running: root.lockFx
        metal: Theme.lookup("role", "conduit", "#565c58")
        light: Theme.role("frame_secondary")
        plateText: Theme.role("frame_primary")
        plateBack: Theme.color("black")
        fontFamily: Theme.displayFamily
        labelSize: Theme.font("size_label")
        registry: [Theme.lookup("labels", "registry", "LCARS 47"), Theme.hostName(Host.name), root.outputName].join(" · ")
        statusText: Theme.lookup("labels", "locked", "SESSION LOCKED")
        ground: Theme.color("black")
    }

    LockBars {
        visible: !root.conduit
        anchors.fill: parent
        barH: Theme.geometry("h")
        sideW: Theme.geometry("W")
        outerR: Theme.geometry("R")
        innerR: Theme.geometry("r")
        chamfer: Theme.geometry("chamfer") > 0
        grout: Theme.geometry("g")
        fontFamily: Theme.displayFamily
        labelSize: Theme.font("size_label")
        registryName: Theme.label("registry", "LCARS 47")
        host: Theme.hostName(Host.name)
        output: root.outputName
        primary: Theme.role("frame_primary")
        secondary: Theme.role("frame_secondary")
        tertiary: Theme.role("frame_tertiary")
        quaternary: Theme.role("frame_quaternary")
        slate: Theme.color("slate")
        onColor: Theme.role("text_on_color")
        statusColor: Theme.role("text_body")
        sweepOn: root.lockFx && root.sweepFx
        sweepColor: Theme.color("almond")
    }

    Column {
        anchors.centerIn: parent
        spacing: 56

        Clock {
            anchors.horizontalCenter: parent.horizontalCenter
            fontFamily: Theme.displayFamily
            monoFamily: Theme.font("mono")
            stardateWord: Theme.label("stardate", "Stardate")
            unixTime: Theme.label("time", "") === "unix"
            timeColor: Theme.role("text_label")
            dateColor: Theme.role("text_body")
            stardateColor: Theme.role("text_label")
        }

        AuthPanel {
            id: panel

            anchors.horizontalCenter: parent.horizontalCenter
            fontFamily: Theme.displayFamily
            frameColor: Theme.color("orange")
            focusColor: Theme.role("focus")
            glyphColor: Theme.role("text_label")
            textColor: Theme.role("text_body")
            urgentColor: Theme.role("urgent")
            warningColor: Theme.role("warning")
            backgroundColor: Theme.color("black")
            onColor: Theme.role("text_on_color")
            borderWidth: Theme.geometry("border")
            plate: root.conduit
            grout: Theme.geometry("g")
            busy: root.auth.busy
            denied: root.auth.denied
            granted: root.auth.granted
            capsLock: root.auth.caps
            onSubmit: entry => root.auth.submit(entry)
            onCapsHint: on => root.auth.caps = on
            onCodeChanged: {
                if (root.auth.code !== code) {
                    root.auth.code = code;
                }
            }
            Component.onCompleted: focusInput()

            Connections {
                target: root.auth

                function onCodeChanged() {
                    if (panel.code !== root.auth.code) {
                        panel.code = root.auth.code;
                    }
                }
            }
        }
    }
}
