import QtQuick

// SDDM entry point: binds the greeter's context objects to LoginScreen.
// SDDM instantiates this once per output.
LoginScreen {
    id: screen

    // `primaryScreen` is a per-window bool context property; test mode and older greeters may not
    // define it, and a lone window must always present the form.
    readonly property bool isPrimary: typeof primaryScreen === "undefined" ? true : primaryScreen

    primary: isPrimary

    background: config.background ? Qt.resolvedUrl(config.background) : ""
    hostName: sddm.hostName
    userSource: userModel
    sessionSource: sessionModel
    lastUserIndex: userModel.lastIndex
    lastSessionIndex: sessionModel.lastIndex
    capsLock: keyboard.capsLock
    canSuspend: sddm.canSuspend
    canReboot: sddm.canReboot
    canPowerOff: sddm.canPowerOff
    onLogin: (user, password, session) => sddm.login(user, password, session)
    onSuspend: sddm.suspend()
    onReboot: sddm.reboot()
    onPowerOff: sddm.powerOff()

    Connections {
        target: sddm

        function onLoginFailed() {
            screen.fail();
        }

        function onLoginSucceeded() {
            screen.succeed();
        }
    }
}
