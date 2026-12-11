import Quickshell
import Quickshell.Wayland
import QtQuick
import ".."

// Click-through surface beneath every window that shows the wallpaper of one screen.
PanelWindow {
    id: root

    required property bool isLeft
    property bool middle: false   // neither the leftmost screen nor the rightmost

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }
    exclusionMode: ExclusionMode.Ignore
    color: Theme.role("bg")
    mask: Region {}
    // Bottom, not Background: sway paints its own plain background there (`output * bg`), and
    // restarts it on every reload, which would land on top of this window and hide it.
    WlrLayershell.layer: WlrLayer.Bottom
    WlrLayershell.namespace: "lcars-wallpaper"

    WallpaperView {
        anchors.fill: parent
        isLeft: root.isLeft
        middle: root.middle
        output: root.screen.name
        seed: root.isLeft ? 1 : root.middle ? 2 + root.screen.x / root.screen.width : 2
    }
}
