import Quickshell.I3
import Quickshell.Io
import QtQuick
import "../Frame"
import ".."

// Current sway binding mode; the block blinks slowly while it is not "default".
Block {
    id: root

    property string mode: "default"
    readonly property bool blinking: mode !== "default"

    label: mode
    implicitHeight: Theme.geometry("h")

    Process {
        command: ["swaymsg", "-t", "get_binding_state"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    root.mode = JSON.parse(text).name;
                } catch (e) {
                    console.warn("Mode: unreadable binding state: " + e);
                }
            }
        }
    }

    I3IpcListener {
        subscriptions: ["mode"]
        onIpcEvent: event => {
            if (event.type === "mode") {
                const change = JSON.parse(event.data).change;
                if (typeof change === "string") {
                    root.mode = change;
                }
            }
        }
    }

    SequentialAnimation on opacity {
        running: root.blinking
        loops: Animation.Infinite
        onStopped: root.opacity = 1

        NumberAnimation {
            to: 0.3
            duration: 900
            easing.type: Easing.InOutSine
        }

        NumberAnimation {
            to: 1
            duration: 900
            easing.type: Easing.InOutSine
        }
    }
}
