import Quickshell
import Quickshell.Wayland
import QtQuick
import ".."

// Full-screen transparent overlay on one screen for a card that takes the keyboard: the launcher and
// the command menus. While `shown` it has the keyboard to itself. A click outside the card, or the
// keyboard going anywhere else, emits dismissed(); the owner decides what closing means.
// centreX and centreY are the middle of the content area the frame leaves free (sidebar on the outer
// edge, none on a middle screen, bars top and bottom), for the owner to centre its card on.
PanelWindow {
    id: root

    property bool shown: false
    readonly property bool isLeft: screen.x === Math.min(...Quickshell.screens.map(s => s.x))
    // Neither the leftmost screen nor the rightmost, of three or more: no sidebar.
    readonly property bool middle: Quickshell.screens.length > 2 && !isLeft && screen.x !== Math.max(...Quickshell.screens.map(s => s.x))
    readonly property int sideW: middle ? 0 : Theme.geometry("W")
    readonly property real centreX: (isLeft ? sideW : 0) + (width - sideW) / 2
    readonly property real centreY: height / 2

    signal dismissed()

    visible: shown
    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: shown ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    onShownChanged: {
        if (shown) {
            focusGrace.restart();
        }
    }

    // Keyboard focus arrives a moment after the surface maps; ignore inactivity inside that window.
    Timer {
        id: focusGrace

        interval: 400
    }

    MouseArea {
        anchors.fill: parent
        onClicked: root.dismissed()

        // Anything else taking the keyboard (another menu, a click into a window) dismisses the overlay.
        // Only after the window has been active once: a surface that never reports activity must not self-dismiss.
        property bool activatedOnce: false
        Window.onActiveChanged: {
            if (Window.active) {
                activatedOnce = true;
            } else if (activatedOnce && root.shown && !focusGrace.running) {
                root.dismissed();
            }
        }
    }
}
