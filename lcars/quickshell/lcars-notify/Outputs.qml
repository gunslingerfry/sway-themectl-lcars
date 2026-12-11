pragma Singleton

import Quickshell
import Quickshell.I3
import QtQuick

// Which output is focused and how far the frame reserves on each of its edges.
Singleton {
    id: root

    readonly property string focusedName: I3.focusedMonitor ? I3.focusedMonitor.name : ""

    // Takes a screen name rather than the screen: a window that reads its own screen in its
    // visible binding triggers a binding loop when it maps. Falls back to the first screen until sway reports a focus.
    function isFocused(screenName) {
        return focusedName === "" ? screenName === Quickshell.screens[0].name : focusedName === screenName;
    }

    // The leftmost screen carries the sidebar on its left edge.
    function isLeft(screen) {
        return screen.x === Math.min(...Quickshell.screens.map(s => s.x));
    }

    // Every other screen carries it on its right edge, but for a middle one of three or more,
    // which has none.
    function sideOnRight(screen) {
        return !isLeft(screen) && (Quickshell.screens.length < 3 || screen.x === Math.max(...Quickshell.screens.map(s => s.x)));
    }

    // Distance from the screen edge to the free area, plus one grout.
    function insetTop() {
        return Theme.geometry("h") + Theme.geometry("g");
    }

    function insetBottom() {
        return Theme.geometry("h") + Theme.geometry("g");
    }

    function insetRight(screen) {
        return Theme.geometry("g") + (sideOnRight(screen) ? Theme.geometry("W") : 0);
    }

    // Horizontal room the top elbow's inner curve takes from the free area, plus one grout, on
    // screens whose sidebar is on the right. Zero where the right edge has no elbow.
    function elbowClearance(screen) {
        return sideOnRight(screen) ? Theme.geometry("r") + Theme.geometry("g") : 0;
    }
}
