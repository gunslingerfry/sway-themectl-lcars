import QtQuick
import Quickshell
import Quickshell.Bluetooth
import "../Sidebar"
import ".."

// Adapter power state and connected devices, from BlueZ. Hidden on a machine without a Bluetooth
// adapter. A click opens blueman-manager where it is installed.
ValueBlock {
    id: root

    readonly property var adapter: Bluetooth.defaultAdapter
    readonly property var connected: Bluetooth.devices.values.filter(device => device.connected)

    available: adapter !== null
    quiet: adapter !== null && (!adapter.enabled || connected.length === 0)
    label: "BT"
    value: !adapter || !adapter.enabled ? "OFF" : connected.length + (connected.length === 1 ? " DEVICE" : " DEVICES")
    detail: adapter && adapter.enabled ? connected.map(device => device.name).join(", ") : ""
    hoverable: finder.has("blueman-manager")

    onClicked: {
        if (finder.has("blueman-manager")) {
            Quickshell.execDetached(["blueman-manager"]);
        }
    }

    ProgramCheck {
        id: finder

        programs: ["blueman-manager"]
        Component.onCompleted: check()
    }
}
