pragma ComponentBehavior: Bound

import QtQuick
import "Common"
import "." as Lcars

// Hairline theme: one output's login screen, laid out as this theme's lock screen is: the hairline
// bars and corner arcs round the screen (LockBars), and one bracketed panel at its centre with the
// clock, the user and session buttons, and the authorization field. The power buttons stand over
// the bottom bar.
// Keeps the members and contract of lcars/sddm/lcars/LoginScreen.qml, which Main.qml binds to the
// greeter: the host answers login() by calling fail() or succeed(); Left/Right cycle the user while
// the code field is empty; F3 cycles the session; only a `primary` screen shows the login form and
// takes keyboard input. Dropped here: the conduit ductwork (DuctFrame), which this theme never shows.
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

    // The sizes are the lock screen's, in pixels. The greeter has no output scale, so a screen with
    // room for the design one and a half times over, or twice, gets it that much larger, in steps
    // of a half to keep the lettering crisp; one too small for it gets it smaller.
    property int designWidth: 1920
    property int designHeight: 1080
    readonly property real unit: {
        const room = Math.min(width / designWidth, height / designHeight);
        return room >= 1 ? Math.floor(room * 2) / 2 : Math.min(1, width / 1280, height / 720);
    }
    property int userIndex: 0
    property int sessionIndex: 0
    readonly property string userName: users.names[userIndex] ?? ""
    readonly property string sessionName: sessions.names[sessionIndex] ?? ""

    // The theme's label face, when the system has it or it came along in fonts/, else the display face.
    readonly property string labelFamily: carried.status !== FontLoader.Loading && Qt.fontFamilies().indexOf(tokens.labelFont) >= 0 ? tokens.labelFont : tokens.displayFamily

    signal login(string user, string password, int session)
    signal suspend
    signal reboot
    signal powerOff

    function px(value) {
        return Math.max(1, Math.round(value * unit));
    }

    // A letter size: never too small to read.
    function type(value) {
        return Math.max(8, px(value));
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

    // The sddm user cannot read the fonts in a home directory, so the theme's own comes along:
    // bin/sync-sddm.sh copies fonts/ here.
    FontLoader {
        id: carried

        source: Qt.resolvedUrl("fonts/Michroma-Regular.ttf")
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

    // The theme's drawing, where the desktop's wallpaper puts it on a lone screen, dimmed as on the
    // lock screen. bin/sync-sddm.sh copies ship.png here when the build made one.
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

    LockBars {
        anchors.fill: parent
        barH: root.px(tokens.barH)
        sideW: root.px(tokens.sideW)
        outerR: root.px(tokens.outerR)
        innerR: root.px(tokens.innerR)
        chamfer: tokens.chamfer > 0
        grout: root.px(tokens.grout)
        fontFamily: root.labelFamily
        labelSize: root.type(tokens.labelSize)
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
        outline: tokens.outline
        track: tokens.track
    }

    component Button: Pill {
        height: root.px(32)
        fontFamily: root.labelFamily
        fontSize: root.type(tokens.labelSize + 1)
        ground: tokens.bg
        hoverFill: tokens.hover
    }

    Panel {
        anchors.centerIn: parent
        width: stack.width + 2 * root.px(56)
        height: stack.height + 2 * root.px(44)
        tone: tokens.framePrimary
        groundColor: tokens.bg
        ground: 0.85
        line: tokens.line
        bracket: 2 * root.px(tokens.bracket)
        outline: tokens.outline

        Column {
            id: stack

            anchors.centerIn: parent
            spacing: root.px(36)

            Clock {
                anchors.horizontalCenter: parent.horizontalCenter
                fontFamily: tokens.displayFamily
                monoFamily: tokens.monoFont
                labelFamily: root.labelFamily
                stardateWord: tokens.stardate
                unixTime: tokens.time === "unix"
                timeColor: tokens.textLabel
                dateColor: tokens.textBody
                stardateColor: tokens.textLabel
                timeSize: root.px(150)
                timeWeight: Font.Light
                dateSize: root.type(16)
                stardateSize: root.type(12)
                track: tokens.track
            }

            Button {
                anchors.horizontalCenter: parent.horizontalCenter
                visible: !root.primary
                enabled: false
                text: "AUTHORIZATION ON PRIMARY DISPLAY"
                fill: tokens.textBody
            }

            Row {
                anchors.horizontalCenter: parent.horizontalCenter
                visible: root.primary
                spacing: root.px(tokens.grout)

                Button {
                    text: "USER · " + root.userName
                    fill: tokens.framePrimary
                    onClicked: {
                        root.userIndex = root.cycle(root.userIndex, users.count, 1);
                        panel.focusInput();
                    }
                }

                Button {
                    text: "SESSION · " + root.sessionName
                    fill: tokens.frameTertiary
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
                labelFamily: root.labelFamily
                frameColor: tokens.framePrimary
                focusColor: tokens.focus
                glyphColor: tokens.textLabel
                textColor: tokens.textBody
                urgentColor: tokens.urgent
                warningColor: tokens.warning
                backgroundColor: tokens.bg
                onColor: tokens.textOnColor
                borderWidth: tokens.line
                grout: root.px(tokens.grout)
                fieldWidth: root.px(600)
                fieldHeight: root.px(56)
                glyphSize: root.px(10)
                statusSize: root.type(12)
                bracket: root.px(tokens.bracket)
                outline: tokens.outline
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
    }

    Row {
        visible: root.primary
        anchors {
            horizontalCenter: parent.horizontalCenter
            bottom: parent.bottom
            bottomMargin: root.px(tokens.barH + 3 * tokens.grout)
        }
        spacing: root.px(tokens.grout)

        component PowerAction: PowerPill {
            alarm: armed
            height: root.px(32)
            fontFamily: root.labelFamily
            fontSize: root.type(tokens.labelSize + 1)
            ground: tokens.bg
            idleHoverFill: tokens.hover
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
