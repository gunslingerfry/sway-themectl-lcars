pragma Singleton

import Quickshell
import Quickshell.Io
import QtQuick

// The frame's command menus, and which one is open on which screen. One menu is open at a time.
// A menu is { prompt, needs, entries }; an entry is { id, name, genericName, icon, command }, the
// shape the launcher's list shows. A menu whose `needs` program is not on PATH offers no entries;
// the check runs when the shell starts and again each time a menu opens.
// A chosen command runs a moment after the menu has closed, so a screenshot never shows the menu.
Singleton {
    id: root

    property string shown: ""        // the open menu's name, or ""
    property var screen: null        // the screen it is open on
    property var pending: []         // the chosen command, waiting for the menu to leave the screen

    readonly property string bin: Quickshell.env("HOME") + "/.config/themes/active/bin/"
    readonly property var menus: ({
        "power": {
            "prompt": "POWER",
            "needs": "",
            "entries": [
                entry("LOCK", "Lock the screen", "system-lock-screen", [bin + "lcars-lockman.sh"]),
                entry("LOGOUT", "End the sway session", "system-log-out", ["swaymsg", "exit"]),
                entry("SUSPEND", "Sleep", "system-suspend", ["systemctl", "suspend"]),
                entry("REBOOT", "Restart", "system-reboot", ["systemctl", "reboot"]),
                entry("SHUTDOWN", "Power off", "system-shutdown", ["systemctl", "poweroff", "-i"])
            ]
        },
        "screenshot": {
            "prompt": "SHOT",
            "needs": "grimshot",
            "entries": [
                shot("ACTIVE", "The focused window", "window"),
                shot("SCREEN", "Every output", "view-fullscreen"),
                shot("OUTPUT", "The focused output", "video-display"),
                shot("AREA", "An area you drag out", "image-crop"),
                shot("WINDOW", "A window you click", "focus-windows")
            ]
        }
    })
    readonly property var programs: Object.keys(menus).map(name => menus[name].needs).filter(p => p !== "")

    function entry(name, genericName, icon, command) {
        return {
            "id": name,
            "name": name,
            "genericName": genericName,
            "icon": icon,
            "command": command
        };
    }

    // A grimshot entry: saves the target named by `name` and says where in a notification.
    function shot(name, genericName, icon) {
        return entry(name, genericName, icon, ["grimshot", "--notify", "save", name.toLowerCase()]);
    }

    // Whether `menu` can offer its entries.
    function ready(menu) {
        return checker.has(menu.needs);
    }

    function open(name, onScreen) {
        if (!menus[name] || !onScreen) {
            return;
        }
        checker.check();
        screen = onScreen;
        shown = name;
    }

    // Closes `name`, or whichever menu is open when no name is given.
    function close(name) {
        if (name === undefined || shown === name) {
            shown = "";
        }
    }

    function run(chosen) {
        close();
        pending = chosen.command;
        runLater.restart();
    }

    Timer {
        id: runLater

        interval: 150
        onTriggered: Quickshell.execDetached(root.pending)
    }

    ProgramCheck {
        id: checker

        programs: root.programs
        Component.onCompleted: check()
    }
}
