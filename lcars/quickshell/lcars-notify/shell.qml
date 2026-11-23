import Quickshell
import Quickshell.Io
import QtQuick
import "Samples.js" as Samples

// Notification daemon, popups, centre and OSD of the LCARS theme.
// IPC: qs ipc -c lcars-notify call notifs <toggleCenter|dnd|dismissAll|test|testKind>
ShellRoot {
    id: root

    // Touch the singleton first so sway IPC is connected before any window binds to it.
    readonly property string focusedOutput: Outputs.focusedName

    Server {
        id: server
    }

    Popups {
        server: server
    }

    Center {
        id: center

        server: server
    }

    Osd {}

    // The reload command of this config's sway-themectl process: after a theme switch, colours follow the new `active` target.
    IpcHandler {
        target: "theme"

        function reload(): void {
            Theme.reload();
        }
    }

    IpcHandler {
        target: "notifs"

        function toggleCenter(): void {
            center.toggle();
        }

        function dnd(): void {
            server.toggleDnd();
        }

        function dismissAll(): void {
            server.dismissAll();
        }

        // Injects the next canned notification: normal, critical, actions, image, progress, low, long.
        function test(): void {
            server.inject(Samples.next(Quickshell.iconPath("folder-pictures")));
        }

        function testKind(kind: string): void {
            server.inject(Samples.make(kind, Quickshell.iconPath("folder-pictures")));
        }
    }
}
