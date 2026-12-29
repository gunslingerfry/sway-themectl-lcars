pragma ComponentBehavior: Bound

import QtQuick
import "Common"
import "." as Lcars

// One output's login screen. Pure presentation: the host (Main.qml) supplies the SDDM models and
// capabilities, and answers login() by calling fail() or succeed().
// Contract: Left/Right cycle the user while the code field is empty; F3 cycles the session.
// Only a `primary` screen shows the login form and takes keyboard input; any other screen shows
// the wallpaper, bars, and clock plus a pointer to the primary display.
Rectangle {
    id: root

    property url background
    property string hostName
    // The theme's `host` label when it sets one, as in the frames, else the name SDDM reports.
    readonly property string shownHost: tokens.host || hostName
    property var userSource
    property var sessionSource
    property int lastUserIndex: 0
    property int lastSessionIndex: 0
    property bool capsLock: false
    property bool canSuspend: false
    property bool canReboot: false
    property bool canPowerOff: false
    property bool primary: true
    property bool busy: false
    property bool denied: false
    property bool granted: false

    // Layout is authored for designWidth x designHeight and scales down on smaller outputs.
    property int designWidth: 3440
    property int designHeight: 1440
    readonly property real unit: Math.min(1, width / designWidth, height / designHeight)
    readonly property int pillH: px(tokens.pillH)
    readonly property int pillFont: Math.round(pillH * 0.55)
    property int userIndex: 0
    property int sessionIndex: 0
    readonly property string userName: users.names[userIndex] ?? ""
    readonly property string sessionName: sessions.names[sessionIndex] ?? ""

    signal login(string user, string password, int session)
    signal suspend
    signal reboot
    signal powerOff

    function px(value) {
        return Math.max(1, Math.round(value * unit));
    }

    function cycle(index, count, step) {
        return count > 0 ? (index + step + count) % count : 0;
    }

    function focusPanel() {
        if (primary) {
            panel.focusInput();
        }
    }

    function fail() {
        busy = false;
        denied = true;
        panel.clear();
        focusPanel();
    }

    function succeed() {
        busy = false;
        granted = true;
    }

    color: tokens.bg
    focus: true

    Keys.onPressed: event => {
        if (!primary || busy || granted) {
            return;
        }
        if (event.key === Qt.Key_F3) {
            sessionIndex = cycle(sessionIndex, sessions.count, 1);
            event.accepted = true;
        } else if ((event.key === Qt.Key_Left || event.key === Qt.Key_Right) && panel.code.length === 0) {
            userIndex = cycle(userIndex, users.count, event.key === Qt.Key_Right ? 1 : -1);
            event.accepted = true;
        }
    }

    Component.onCompleted: {
        userIndex = lastUserIndex;
        sessionIndex = lastSessionIndex;
        focusPanel();
    }

    // Qualified because QtQuick has its own Palette type.
    Lcars.Palette {
        id: tokens
    }

    NameList {
        id: users

        model: root.userSource
    }

    NameList {
        id: sessions

        model: root.sessionSource
    }

    Image {
        anchors.fill: parent
        source: root.background
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
    }

    // The theme's ship, where the desktop's wallpaper puts it on a lone screen, dimmed so the
    // clock stays readable. bin/sync-sddm.sh copies ship.png here when the build made one.
    Image {
        visible: tokens.ship !== "" && status === Image.Ready
        opacity: 0.35
        source: tokens.ship !== "" ? Qt.resolvedUrl("ship.png") : ""
        height: Math.round(root.height * tokens.shipHeight)
        width: implicitHeight > 0 ? Math.round(height * implicitWidth / implicitHeight) : height
        x: Math.round(root.width * (1 - tokens.shipX) - width / 2)
        y: Math.round(root.height * tokens.shipY - height / 2)
        sourceSize.height: height
        fillMode: Image.PreserveAspectFit
        asynchronous: true
    }

    MouseArea {
        anchors.fill: parent
        onPressed: root.focusPanel()
    }

    DuctFrame {
        visible: tokens.conduit > 0
        anchors.fill: parent
        barH: root.px(tokens.barH)
        outerR: root.px(tokens.outerR)
        metal: tokens.metal
        light: tokens.frameSecondary
        plateText: tokens.framePrimary
        plateBack: tokens.black
        fontFamily: tokens.displayFamily
        labelSize: tokens.sizeLabel
        registry: [tokens.registry, root.shownHost, "LOGIN"].join(" · ")
        statusText: root.primary ? "AUTHORIZATION REQUIRED" : "STANDBY"
    }

    LockBars {
        visible: tokens.conduit === 0
        anchors.fill: parent
        barH: root.px(tokens.barH)
        sideW: root.px(tokens.sideW)
        outerR: root.px(tokens.outerR)
        innerR: root.px(tokens.innerR)
        chamfer: tokens.chamfer > 0
        grout: tokens.grout
        fontFamily: tokens.displayFamily
        labelSize: tokens.sizeLabel
        registryName: tokens.registry
        host: root.shownHost
        output: "LOGIN"
        statusText: root.primary ? "AUTHORIZATION REQUIRED" : "STANDBY"
        primary: tokens.framePrimary
        secondary: tokens.frameSecondary
        tertiary: tokens.frameTertiary
        quaternary: tokens.frameQuaternary
        slate: tokens.slate
        onColor: tokens.textOnColor
        statusColor: tokens.textBody
    }

    Column {
        anchors.centerIn: parent
        spacing: root.px(56)

        Clock {
            anchors.horizontalCenter: parent.horizontalCenter
            fontFamily: tokens.displayFamily
            monoFamily: tokens.monoFont
            stardateWord: tokens.stardate
            unixTime: tokens.time === "unix"
            timeColor: tokens.textLabel
            dateColor: tokens.textBody
            stardateColor: tokens.textLabel
            timeSize: root.px(180)
            dateSize: root.px(40)
            stardateSize: root.px(32)
        }

        Pill {
            anchors.horizontalCenter: parent.horizontalCenter
            visible: !root.primary
            enabled: false
            height: root.pillH
            plate: tokens.conduit > 0
            text: "AUTHORIZATION ON PRIMARY DISPLAY"
            fontFamily: tokens.displayFamily
            fontSize: root.pillFont
            fill: tokens.slate
            hoverFill: tokens.slate
            labelColor: tokens.textBody
        }

        Row {
            anchors.horizontalCenter: parent.horizontalCenter
            visible: root.primary
            spacing: tokens.grout

            Pill {
                height: root.pillH
                plate: tokens.conduit > 0
                text: "USER · " + root.userName
                fontFamily: tokens.displayFamily
                fontSize: root.pillFont
                fill: tokens.framePrimary
                hoverFill: tokens.hover
                labelColor: tokens.textOnColor
                onClicked: {
                    root.userIndex = root.cycle(root.userIndex, users.count, 1);
                    panel.focusInput();
                }
            }

            Pill {
                height: root.pillH
                plate: tokens.conduit > 0
                text: "SESSION · " + root.sessionName
                fontFamily: tokens.displayFamily
                fontSize: root.pillFont
                fill: tokens.frameTertiary
                hoverFill: tokens.hover
                labelColor: tokens.textOnColor
                onClicked: {
                    root.sessionIndex = root.cycle(root.sessionIndex, sessions.count, 1);
                    panel.focusInput();
                }
            }
        }

        AuthPanel {
            id: panel

            anchors.horizontalCenter: parent.horizontalCenter
            visible: root.primary
            fontFamily: tokens.displayFamily
            frameColor: tokens.orange
            focusColor: tokens.focus
            glyphColor: tokens.textLabel
            textColor: tokens.textBody
            urgentColor: tokens.urgent
            warningColor: tokens.warning
            backgroundColor: tokens.black
            onColor: tokens.textOnColor
            borderWidth: tokens.borderWidth
            plate: tokens.conduit > 0
            grout: tokens.grout
            fieldWidth: root.px(760)
            fieldHeight: root.px(80)
            glyphSize: root.px(26)
            statusSize: root.px(30)
            busy: root.busy
            denied: root.denied
            granted: root.granted
            capsLock: root.capsLock
            onSubmit: entry => {
                root.denied = false;
                root.busy = true;
                root.login(root.userName, entry, root.sessionIndex);
            }
            onCodeChanged: {
                if (code.length > 0) {
                    root.denied = false;
                }
            }
        }
    }

    Row {
        visible: root.primary
        anchors {
            horizontalCenter: parent.horizontalCenter
            bottom: parent.bottom
            bottomMargin: root.px(tokens.barH) + 3 * tokens.grout
        }
        spacing: tokens.grout

        component PowerAction: PowerPill {
            plate: tokens.conduit > 0
            height: root.pillH
            fontFamily: tokens.displayFamily
            fontSize: root.pillFont
            idleHoverFill: tokens.hover
            labelColor: tokens.textOnColor
            armColor: tokens.urgent
        }

        PowerAction {
            visible: root.canSuspend
            action: "SUSPEND"
            idleFill: tokens.frameTertiary
            onConfirmed: root.suspend()
        }

        PowerAction {
            visible: root.canReboot
            action: "REBOOT"
            idleFill: tokens.frameSecondary
            onConfirmed: root.reboot()
        }

        PowerAction {
            visible: root.canPowerOff
            action: "SHUTDOWN"
            idleFill: tokens.framePrimary
            onConfirmed: root.powerOff()
        }
    }
}
