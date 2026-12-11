pragma Singleton

import Quickshell
import Quickshell.I3
import Quickshell.Io
import Quickshell.Wayland
import QtQuick
import "Popups"
import "Modules/Windows.js" as Windows

// The open windows: what every windows block (Modules/Windows.qml) and its card show. On sway they
// come from sway's tree, each with its workspace (Windows.fromTree), read again on sway's window
// and workspace events; a change of focus or title is applied from the event alone. Elsewhere
// they come from the compositor's list of windows for taskbars (ToplevelManager), with no
// workspace. Made when the frame starts (shell.qml), since that list fills only a moment after it
// is first used. Also the desktop entries and icons the block and the card share.
//
// IPC target "windows": list(), focus(position), toggle(). Positions count from 1 in list()'s order.
Singleton {
    id: root

    readonly property bool sway: (Quickshell.env("SWAYSOCK") ?? "") !== ""
    property var tree: []                 // sway's windows, Windows.fromTree's
    // [{ id, appId, title, focused, workspace, number, screens }], and off sway `toplevel`, the window's own object.
    readonly property var windows: sway ? tree : ToplevelManager.toplevels.values.map((t, index) => ({
        "id": index,
        "appId": t.appId,
        "title": t.title,
        "focused": t.activated,
        "workspace": "",
        "number": -1,
        "screens": Array.prototype.map.call(t.screens, s => s.name),
        "toplevel": t
    }))
    // The `windows.icons` and `windows.glyphs` tokens (Windows.settings).
    readonly property var settings: Windows.settings(Theme.lookup("windows", "icons", null), Theme.lookup("windows", "glyphs", true))
    property int entriesRevision: 0       // counts changes to the desktop entries, which lookups follow
    property bool stale: false            // the tree changed while it was being read

    // The desktop entry of an app id, as the launcher would find it, or null.
    function entryFor(appId) {
        return entriesRevision >= 0 && appId !== "" ? DesktopEntries.heuristicLookup(appId) : null;
    }

    function appName(appId) {
        return Windows.appName(appId, entryFor(appId)?.name ?? "");
    }

    // An icon name or an absolute path as an IconImage source; "" when the theme has no such icon.
    function iconSource(name) {
        if (name.startsWith("/")) {
            return "file://" + name;
        }
        return name !== "" ? Quickshell.iconPath(name, true) : "";
    }

    // The application's own icon for an app id: its desktop entry's, else one named as the app id; "" for none.
    function appIcon(appId) {
        return iconSource(entryFor(appId)?.icon ?? "") || iconSource(appId ?? "");
    }

    // Goes to `win`, one of `windows`: through sway by its container id, elsewhere by the
    // compositor's activation.
    function goTo(win) {
        if (!win) {
            return;
        }
        if (sway) {
            const command = Windows.focusCommand(win.id);
            if (command !== "") {
                I3.dispatch(command);
            }
        } else {
            win.toplevel?.activate();
        }
    }

    function read() {
        if (reader.running) {
            stale = true;
        } else {
            reader.running = true;
        }
    }

    Connections {
        target: DesktopEntries.applications

        function onValuesChanged() {
            root.entriesRevision++;
        }
    }

    Timer {
        id: debounce

        interval: 40
        onTriggered: root.read()
    }

    Process {
        id: reader

        command: ["swaymsg", "-t", "get_tree"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    root.tree = Windows.fromTree(JSON.parse(text));
                } catch (e) {
                    console.warn("WindowList: unreadable tree: " + e);
                }
            }
        }
        onExited: {
            if (root.stale) {
                root.stale = false;
                debounce.restart();
            }
        }
    }

    I3IpcListener {
        subscriptions: root.sway ? ["window", "workspace"] : []
        onIpcEvent: event => {
            if (event.type === "window") {
                const told = JSON.parse(event.data);
                const next = Windows.patch(root.tree, told.change, told.container);
                if (next !== null) {
                    root.tree = next;
                    if (reader.running) {
                        root.stale = true;      // that read may answer with the tree as it was before this event
                    }
                    return;
                }
            }
            debounce.restart();
        }
    }

    Component.onCompleted: {
        if (sway) {
            read();
        }
    }

    IpcHandler {
        target: "windows"

        // JSON [{ position, appId, title, active, workspace }] of every window, on every screen.
        function list(): string {
            return Windows.listing(root.windows);
        }

        // Goes to the window at `position`, as a click on its icon does; "" when it did, else why not.
        function focus(position: int): string {
            const refusal = Windows.refusal(position, root.windows.length);
            if (refusal === "") {
                root.goTo(root.windows[position - 1]);
            }
            return refusal;
        }

        // The card of a windows block in list mode, open or shut.
        function toggle(): void {
            PopupState.toggle("windows");
        }
    }
}
