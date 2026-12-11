import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.UPower
import "../Sidebar"
import "../Popups"
import ".."

// Laptop battery: a meter of the charge, with the charge beside the label and after it the time
// left, or the time until it is full. On battery the block turns warning below 20% and urgent
// below 10%. A click opens a card with the rest (Popups/BatteryPopup). Hidden where UPower
// reports no laptop battery, so it can sit in any frame. `calm` is the block's colour while
// nothing is wrong.
//
// The charge, its state, the times, and the rate come from UPower. What UPower does not pass on
// (the capacities that give its health, voltage, cycles, the charge limits, what is plugged in) comes from
// bin/lcars-power, asked twice a minute while the block shows; `extras` is its answer.
MeterCell {
    id: root

    property color calm: Theme.sideColor(0)
    readonly property var screen: QsWindow.window?.screen ?? null     // the card opens on the block's screen
    property var device: UPower.displayDevice
    property bool onBattery: UPower.onBattery
    readonly property bool present: device !== null && device.ready && device.isLaptopBattery
    readonly property int percent: present ? Math.round(device.percentage * 100) : 0   // UPower gives 0..1
    readonly property int chargeState: present ? device.state : UPowerDeviceState.Unknown
    readonly property bool charging: chargeState === UPowerDeviceState.Charging || chargeState === UPowerDeviceState.PendingCharge
    readonly property bool draining: chargeState === UPowerDeviceState.Discharging || chargeState === UPowerDeviceState.PendingDischarge
    // Whether a low charge is trouble: the battery is feeding the machine, or is spent.
    readonly property bool alarmed: present && !charging && (draining || onBattery || chargeState === UPowerDeviceState.Empty)
    // Seconds until empty, or until full, or 0 where UPower has no estimate.
    readonly property real seconds: !present ? 0 : charging ? Math.max(0, device.timeToFull) : draining ? Math.max(0, device.timeToEmpty) : 0
    property var extras: ({})

    // A length of time as 3:07.
    function clock(span) {
        const h = Math.floor(span / 3600);
        const m = Math.floor(span % 3600 / 60);
        return h + ":" + (m < 10 ? "0" : "") + m;
    }

    // What the battery is doing, in a few words.
    function status() {
        if (!present) {
            return "";
        }
        if (chargeState === UPowerDeviceState.PendingCharge) {
            return "not charging";      // plugged in and held, as at a charge limit
        }
        if (charging) {
            return seconds > 0 ? clock(seconds) + " to full" : "charging";
        }
        if (draining) {
            return seconds > 0 ? clock(seconds) + " left" : "on battery";
        }
        if (chargeState === UPowerDeviceState.Empty) {
            return "empty";
        }
        return chargeState === UPowerDeviceState.FullyCharged ? "full" : onBattery ? "on battery" : "on mains";
    }

    name: "BATT"
    baseFill: calm
    available: present
    quiet: present && !onBattery && percent >= 95     // on mains and as good as full
    hoverable: true
    level: percent
    rising: false
    warnAt: alarmed ? 20 : NaN        // no alarm while it charges or holds
    critAt: alarmed ? 10 : NaN
    reading: percent + "%" + (seconds > 0 ? " " + (charging ? "+" : "") + clock(seconds) : "")
    onClicked: PopupState.toggle("battery")
    Component.onCompleted: PopupState.register("battery", root)

    Timer {
        interval: 30000
        running: root.present && root.visible
        repeat: true
        triggeredOnStart: true
        onTriggered: ask.running = true
    }

    Process {
        id: ask

        command: [Quickshell.env("HOME") + "/.config/themes/active/bin/lcars-power", root.device?.nativePath ?? ""]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const told = JSON.parse(text);
                    root.extras = told !== null && typeof told === "object" ? told : {};
                } catch (e) {
                    root.extras = {};
                }
            }
        }
    }
}
