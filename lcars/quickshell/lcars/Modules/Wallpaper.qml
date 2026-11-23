import Quickshell
import Quickshell.Wayland
import QtQuick
import ".."

// Click-through surface beneath every window that shows the wallpaper of one screen.
PanelWindow {
    id: root

    required property bool isLeft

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
        output: root.screen.name
        seed: root.isLeft ? 1 : 2
    }
}
