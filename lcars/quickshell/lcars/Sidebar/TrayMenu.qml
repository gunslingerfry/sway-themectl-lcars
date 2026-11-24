import QtQuick
import Quickshell
import "../Popups"
import ".."

// Status-notifier menu in the LCARS style on the shared card overlay (platform menus need
// QApplication). It sits beside its icon's block, level with the icon, away from the sidebar, and closes on a click outside,
// Escape, an activated entry, or the overlay's timer. No popup grab: an xdg_popup grab from the
// sidebar leaves sway's pointer stuck on that surface after the menu closes.
// Tall menus (nm-applet lists every network) are capped at half the screen and scroll; a fade with
// an arrow marks the edge that hides rows. Submenus open and close in place (TrayMenuList). The
// card is as wide as the widest row of the menu and all its submenus, up to `maxWidth`, so it
// keeps one width as they open and close; a longer row is cut short with an ellipsis.
CardOverlay {
    id: root

    property var handle
    property bool mirrored: false
    readonly property int minWidth: Theme.geometry("W") - 2 * Theme.geometry("g")
    readonly property int maxWidth: 520
    readonly property int maxHeight: (screen?.height ?? 1440) / 2

    visible: false
    placement: mirrored ? "left" : "beside"
    cardWidth: Math.min(maxWidth, Math.max(minWidth, Math.ceil(list.fullWidth))) + bracketWidth + 4 * grout
    cardHeight: Math.min(list.implicitHeight, maxHeight) + 4 * grout
    onDismissed: visible = false
    onVisibleChanged: {
        if (!visible) {
            list.folds++;       // the next opening starts with every submenu closed
            scroller.contentY = 0;
        }
    }

    Flickable {
        id: scroller

        anchors.fill: parent
        contentHeight: list.implicitHeight
        clip: true
        boundsBehavior: Flickable.StopAtBounds

        TrayMenuList {
            id: list

            width: parent.width
            menu: root.handle
            onActivated: root.visible = false
        }
    }

    ScrollFade {
        flickable: scroller
        atBottom: false
    }

    ScrollFade {
        flickable: scroller
    }
}
