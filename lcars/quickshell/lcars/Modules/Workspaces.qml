import Quickshell
import Quickshell.I3
import QtQuick
import "../Frame"
import "../Sway"
import ".."
import "Format.js" as Format

// One pill per workspace on this screen, ordered by number.
// Focused: white. Visible on the other screen: almond. Other: `fill`. No windows: outline only.
// Pill.active is unused: its colour is the frame colour, which `fill` often matches.
Item {
    id: root

    required property var screen
    property color fill: Theme.color("butterscotch")

    readonly property var monitorName: screen.name
    // Pills come from sway's own workspace list (see SwayTree.list); I3.workspaces is not used for
    // the model because it keeps stale objects after autoname renames.
    readonly property var workspaces: SwayTree.list
        .filter(w => w.output === root.monitorName)
        .sort((a, b) => a.number - b.number)
    readonly property int padding: Theme.geometry("g")
    property real wheelRemainder: 0

    implicitWidth: row.implicitWidth + 2 * padding
    implicitHeight: Theme.geometry("h")

    function step(direction) {
        const count = workspaces.length;
        if (count === 0) {
            return;
        }
        const current = workspaces.findIndex(w => w.active || w.focused);
        const target = workspaces[((current < 0 ? 0 : current) + direction + count) % count];
        I3.dispatch("workspace number " + target.number);
    }

    WheelHandler {
        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
        onWheel: event => {
            root.wheelRemainder += event.angleDelta.y;
            if (Math.abs(root.wheelRemainder) >= 120) {
                root.step(root.wheelRemainder > 0 ? -1 : 1);
                root.wheelRemainder = 0;
            }
        }
    }

    Row {
        id: row

        anchors.verticalCenter: parent.verticalCenter
        x: root.padding
        spacing: root.padding

        Repeater {
            model: ScriptModel {
                values: root.workspaces
            }

            delegate: Pill {
                id: pill

                required property var modelData

                text: String(modelData.number)
                detail: Format.workspaceLabel(modelData.name)
                fill: modelData.focused ? Theme.role("active") : modelData.active ? Theme.role("text_label") : root.fill
                urgent: modelData.urgent
                cracked: modelData.number === 0
                fault: (modelData.number * 0.377 + 0.11) % 1
                empty: !modelData.focused && !modelData.active && SwayTree.countFor(modelData.number) === 0
                onClicked: I3.dispatch("workspace number " + modelData.number)
            }
        }
    }
}
