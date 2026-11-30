import QtQuick
import Quickshell
import Quickshell.Io
import "Common"

// Everything one output shows while locked, as a plain Item so a harness can host it in a window.
// Contract: auth is an AuthState; every output's panel mirrors auth.code, so typing on whichever
// output holds keyboard focus is visible on all of them. The star streaks run when the effective
// lockfx is on: fx.json (the frame's runtime overrides) wins over tokens.effects, and both are read once.
Item {
    id: root

    required property var auth
    property string outputName
    property bool leftmost: false
    property string fxPath: Quickshell.env("HOME") + "/.local/state/lcars/fx.json"
    property var fxOverride: ({})

    readonly property bool lockFx: effectiveLockFx()

    readonly property string wallpaper: "file://" + Quickshell.env("HOME") + "/.config/themes/active/generated/wallpaper-" + (leftmost ? "left" : "right") + ".png"

    // The lockfx a settings object states, or undefined. A preset stands in for a lockfx it does not spell out.
    function lockFxOf(settings) {
        if (!settings) {
            return undefined;
        }
        if (settings.lockfx !== undefined) {
            return settings.lockfx === true || settings.lockfx === "true";
        }
        return ({ "full": true, "low": false })[settings.preset];
    }

    function effectiveLockFx() {
        const stated = lockFxOf(fxOverride);
        if (stated !== undefined) {
            return stated;
        }
        const fromTokens = lockFxOf(Theme.tokens.effects);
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
        source: root.wallpaper
        fillMode: Image.PreserveAspectCrop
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
        metal: Theme.lookup("role", "conduit", "#565c58")
        light: Theme.role("frame_secondary")
        plateText: Theme.role("frame_secondary")
        plateBack: Theme.color("black")
        fontFamily: Theme.displayFamily
        labelSize: Theme.font("size_label")
        registry: [Theme.lookup("labels", "registry", "LCARS 47"), Theme.hostName(Host.name), root.outputName].join(" · ")
        statusText: Theme.lookup("labels", "locked", "SESSION LOCKED")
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
        host: Theme.hostName(Host.name)
        output: root.outputName
        primary: Theme.role("frame_primary")
        secondary: Theme.role("frame_secondary")
        tertiary: Theme.role("frame_tertiary")
        quaternary: Theme.role("frame_quaternary")
        slate: Theme.color("slate")
        onColor: Theme.role("text_on_color")
        statusColor: Theme.role("text_body")
    }

    Column {
        anchors.centerIn: parent
        spacing: 56

        Clock {
            anchors.horizontalCenter: parent.horizontalCenter
            fontFamily: Theme.displayFamily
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
