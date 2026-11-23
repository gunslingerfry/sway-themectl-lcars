import Quickshell
import Quickshell.Wayland

// One lock surface. Created and destroyed by WlSessionLock as outputs come and go, so nothing
// here may hold state the lock needs; that all lives in auth. screen may be null while the
// output is going away.
WlSessionLockSurface {
    id: root

    required property var auth

    readonly property real leftEdge: Math.min(...Quickshell.screens.map(s => s.x))

    color: Theme.color("black")

    LockContent {
        anchors.fill: parent
        auth: root.auth
        outputName: root.screen ? root.screen.name : ""
        leftmost: root.screen ? root.screen.x === root.leftEdge : false
    }
}
