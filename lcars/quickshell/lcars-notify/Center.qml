import Quickshell
import QtQuick

// Notification centre on the output that has focus when it opens.
Scope {
    id: root

    required property var server
    property bool open: false
    property string screenName: ""

    function toggle() {
        if (open) {
            close();
            return;
        }
        screenName = Quickshell.screens.find(s => Outputs.isFocused(s.name))?.name ?? "";
        server.markAllRead();
        open = true;
    }

    function close() {
        open = false;
    }

    Variants {
        model: Quickshell.screens

        CenterSurface {
            required property var modelData

            screen: modelData
            server: root.server
            open: root.open && modelData.name === root.screenName
            onCloseRequested: root.close()
        }
    }
}
