import Quickshell
import Quickshell.Io
import QtQuick

// First backlight device under /sys/class/backlight. sysfs raises no change events, so it is polled.
Scope {
    id: root

    readonly property bool available: device !== ""
    property string device: ""
    property real fraction: -1
    property real maximum: 0

    signal changed()

    function sysfs(name) {
        return "/sys/class/backlight/" + device + "/" + name;
    }

    Process {
        command: ["sh", "-c", "ls /sys/class/backlight 2>/dev/null | head -n 1"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: root.device = text.trim()
        }
    }

    FileView {
        path: root.available ? root.sysfs("max_brightness") : ""
        onLoaded: root.maximum = Number(text())
    }

    FileView {
        id: current

        path: root.available ? root.sysfs("brightness") : ""
        onLoaded: {
            if (root.maximum <= 0) {
                return;
            }
            const next = Number(text()) / root.maximum;
            const moved = root.fraction >= 0 && next !== root.fraction;
            root.fraction = next;
            if (moved) {
                root.changed();
            }
        }
    }

    Timer {
        interval: 500
        running: root.available
        repeat: true
        onTriggered: current.reload()
    }
}
