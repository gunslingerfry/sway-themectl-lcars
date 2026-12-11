pragma Singleton

import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import QtQuick
import "Modules/Windows.js" as Windows

// The open windows, as sway announces them through wlr-foreign-toplevel-management, in its order:
// what every windows block (Modules/Windows.qml) shows. Made when the frame starts (shell.qml),
// since the manager fills its list only a moment after it is first used.
//
// IPC target "windows": list(), focus(position). Positions count from 1 in list()'s order.
Singleton {
    id: root

    readonly property var toplevels: ToplevelManager.toplevels.values

    IpcHandler {
        target: "windows"

        // JSON [{ position, appId, title, active }] of every window, on every screen.
        function list(): string {
            return Windows.listing(root.toplevels.map(t => ({ "appId": t.appId, "title": t.title, "active": t.activated })));
        }

        // Goes to the window at `position`, as a click on its icon does; "" when it did, else why not.
        function focus(position: int): string {
            const refusal = Windows.refusal(position, root.toplevels.length);
            if (refusal === "") {
                root.toplevels[position - 1].activate();
            }
            return refusal;
        }
    }
}
