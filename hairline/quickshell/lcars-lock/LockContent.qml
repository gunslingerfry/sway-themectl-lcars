import QtQuick
import Quickshell
import Quickshell.Io
import "Common"

// Hairline theme: everything one output shows while locked, as a plain Item so a harness can host
// it in a window. The wallpaper and the theme's drawing stand behind, as on the desktop, unless
// the wallpaper is switched off there; the drawing is dimmed. The screen is framed by the hairline
// bars and corner arcs (LockBars), and the clock and the authorization field sit together in one
// bracketed panel at its centre, all in the theme's hairline values.
// Keeps the members and contract of lcars-lock/LockContent.qml: auth is an AuthState; every
// output's panel mirrors auth.code, so typing on whichever output holds keyboard focus is visible
// on all of them; fx.json (the frame's runtime overrides) wins over tokens.effects, and both are
// read once. Dropped here: the star streaks (Starfield) and the conduit ductwork (DuctFrame),
// which a theme without conduit never shows; `lockFx` now only gates the bars' sweep, which the
// hairline bars do not draw.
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

    // Conduit themes frame the screen in ductwork; this one never does.
    readonly property bool conduit: Theme.geometry("conduit") > 0

    // The hairline values every piece below is drawn with.
    readonly property string labelFamily: Theme.lookup("hairline", "label_font", Theme.displayFamily)
    readonly property int labelSize: Theme.lookup("hairline", "label_size", 10)
    readonly property int line: Theme.lookup("hairline", "line", 1)
    readonly property int bracket: Theme.lookup("hairline", "bracket", 12)
    readonly property real outline: Theme.lookup("hairline", "outline", 0.6)
    readonly property real track: Theme.lookup("hairline", "track", 0.24)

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
        color: Theme.role("bg")
    }

    Image {
        anchors.fill: parent
        visible: !root.wallpaperOff
        source: root.wallpaper
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
    }

    // The theme's drawing, placed by the rule the desktop's wallpaper follows (Modules/WallpaperView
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

    LockBars {
        anchors.fill: parent
        barH: Theme.geometry("h")
        sideW: Theme.geometry("W")
        outerR: Theme.geometry("R")
        innerR: Theme.geometry("r")
        chamfer: Theme.geometry("chamfer") > 0
        grout: Theme.geometry("g")
        fontFamily: root.labelFamily
        labelSize: root.labelSize
        host: Theme.hostName(Host.name)
        output: root.outputName
        registryName: Theme.lookup("labels", "registry", "LCARS 47")
        primary: Theme.role("frame_primary")
        secondary: Theme.role("frame_secondary")
        tertiary: Theme.role("frame_tertiary")
        quaternary: Theme.role("frame_quaternary")
        slate: Theme.color("slate")
        onColor: Theme.role("text_on_color")
        statusColor: Theme.role("text_body")
        statusText: Theme.lookup("labels", "locked", "SESSION LOCKED")
        outline: root.outline
        track: root.track
        sweepOn: root.lockFx && root.sweepFx
        sweepColor: Theme.color("almond")
    }

    Panel {
        anchors.centerIn: parent
        width: stack.width + 2 * 56
        height: stack.height + 2 * 44
        tone: Theme.role("frame_primary")
        groundColor: Theme.role("bg")
        ground: 0.85
        line: root.line
        bracket: 2 * root.bracket
        outline: root.outline

        Column {
            id: stack

            anchors.centerIn: parent
            spacing: 40

            Clock {
                anchors.horizontalCenter: parent.horizontalCenter
                fontFamily: Theme.displayFamily
                monoFamily: Theme.font("mono")
                labelFamily: root.labelFamily
                stardateWord: Theme.label("stardate", "Stardate")
                unixTime: Theme.label("time", "") === "unix"
                timeColor: Theme.role("text_label")
                dateColor: Theme.role("text_body")
                stardateColor: Theme.role("text_label")
                timeSize: 150
                timeWeight: Font.Light
                dateSize: 16
                stardateSize: 12
                track: root.track
            }

            AuthPanel {
                id: panel

                anchors.horizontalCenter: parent.horizontalCenter
                fontFamily: Theme.displayFamily
                labelFamily: root.labelFamily
                frameColor: Theme.role("frame_primary")
                focusColor: Theme.role("focus")
                glyphColor: Theme.role("text_label")
                textColor: Theme.role("text_body")
                urgentColor: Theme.role("urgent")
                warningColor: Theme.role("warning")
                backgroundColor: Theme.role("bg")
                onColor: Theme.role("text_on_color")
                borderWidth: root.line
                plate: root.conduit
                grout: Theme.geometry("g")
                fieldWidth: 600
                fieldHeight: 56
                glyphSize: 10
                statusSize: 12
                bracket: root.bracket
                outline: root.outline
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
}
