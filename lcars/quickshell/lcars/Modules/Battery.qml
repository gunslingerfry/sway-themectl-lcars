import QtQuick
import Quickshell.Services.UPower
import "../Sidebar"
import ".."

// Laptop battery: charge above the time left or the charge state. Hidden where UPower reports no
// laptop battery, so it can sit in any frame. `calm` is the block colour while nothing is wrong.
ValueBlock {
    id: root

    property color calm: Theme.sideColor(0)
    readonly property var device: UPower.displayDevice
    readonly property bool present: device !== null && device.ready && device.isLaptopBattery
    readonly property int percent: present ? Math.round(device.percentage * 100) : 0   // UPower gives 0..1
    readonly property bool charging: present && device.state !== UPowerDeviceState.Discharging
    readonly property int warnAt: 20
    readonly property int critAt: 10

    function clock(seconds) {
        const h = Math.floor(seconds / 3600);
        const m = Math.floor(seconds % 3600 / 60);
        return h + ":" + (m < 10 ? "0" : "") + m;
    }

    function status() {
        if (!present) {
            return "";
        }
        switch (device.state) {
        case UPowerDeviceState.Charging:
            return device.timeToFull > 0 ? clock(device.timeToFull) + " to full" : "charging";
        case UPowerDeviceState.Discharging:
            return device.timeToEmpty > 0 ? clock(device.timeToEmpty) + " left" : "on battery";
        case UPowerDeviceState.FullyCharged:
            return "full";
        default:
            return UPower.onBattery ? "on battery" : "on mains";
        }
    }

    available: present
    label: "BATT"
    value: percent + "%"
    detail: status()
    fill: charging || percent > warnAt ? calm : percent > critAt ? Theme.role("warning") : Theme.role("urgent")
}
