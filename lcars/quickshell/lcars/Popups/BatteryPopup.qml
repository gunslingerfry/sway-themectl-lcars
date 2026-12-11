import QtQuick
import Quickshell.Io
import Quickshell.Services.UPower
import "../Frame"
import "../Sidebar"
import ".."

// The battery block's card: the charge as a wide meter with the charge limit marked on it, then
// a line for each thing that is known of the battery: what it is doing, the rate, the energy it
// holds, its health against new, its charge limits, cycles, voltage, make, and what feeds the
// machine. Under those, the power profile, which a click changes where power-profiles-daemon
// runs, and the charge of other devices UPower knows, such as a mouse or a headset.
// Everything comes from the anchored Battery block (device, extras, status()) and from UPower.
CardOverlay {
    id: root

    kind: "battery"
    // The block on this screen, while it has a battery to show.
    readonly property var battery: anchorItem !== null && anchorItem.present ? anchorItem : null
    readonly property var device: battery?.device ?? null
    readonly property var extras: battery?.extras ?? ({})
    readonly property int percent: battery?.percent ?? 0
    readonly property int lineHeight: 24
    readonly property int nameWidth: 132
    // The colour of trouble, or none: the block's own thresholds.
    readonly property string alarm: !battery || !battery.alarmed ? "" : percent < battery.critAt ? "urgent" : percent < battery.warnAt ? "warning" : ""
    readonly property color tone: alarm !== "" ? Theme.role(alarm) : Theme.role("focus")
    readonly property var facts: {
        const out = [];
        const d = device, x = extras;
        if (!battery || !d) {
            return out;
        }
        out.push({ "name": "State", "value": battery.status() });
        const rate = Math.abs(d.changeRate);
        if (rate >= 0.05) {
            out.push({ "name": battery.charging ? "Charging at" : "Drawing", "value": rate.toFixed(1) + " W" });
        }
        if (d.energyCapacity > 0) {
            out.push({ "name": "Energy", "value": d.energy.toFixed(1) + " of " + d.energyCapacity.toFixed(1) + " Wh" });
        }
        // Health: what it holds when full against what it held when new. The kernel's two capacities
        // say it; UPower's own figure is absent from its combined device, and is the fallback.
        const told = d.healthSupported && d.healthPercentage > 0 ? (d.healthPercentage <= 1 ? d.healthPercentage * 100 : d.healthPercentage) : 0;   // either scale
        const health = x.design_wh > 0 && x.full_wh > 0 ? Math.min(100, x.full_wh / x.design_wh * 100) : told;
        if (health > 0) {
            out.push({ "name": "Health", "value": Math.round(health) + "% of new" + (x.design_wh > 0 ? ", " + x.design_wh.toFixed(1) + " Wh" : "") });
        }
        if (x.stop > 0 && (x.stop < 100 || x.start > 0)) {
            out.push({ "name": "Charge limits", "value": (x.start > 0 ? "from " + x.start + "% " : "") + "to " + x.stop + "%" });
        }
        if (x.cycles > 0) {
            out.push({ "name": "Cycles", "value": String(x.cycles) });
        }
        if (x.voltage > 0) {
            out.push({ "name": "Voltage", "value": x.voltage.toFixed(2) + " V" });
        }
        const cell = [x.technology, x.model || d.model].filter(part => part).join(" · ");
        if (cell !== "") {
            out.push({ "name": "Cell", "value": cell });
        }
        const fed = supply(x.supplies);
        if (fed !== "") {
            out.push({ "name": "Supply", "value": fed });
        }
        return out;
    }
    // Other things with a battery of their own.
    readonly property var others: (UPower.devices?.values ?? []).filter(d => d.ready && d.isPresent && !d.isLaptopBattery
        && d.type !== UPowerDeviceType.LinePower && d.type !== UPowerDeviceType.Battery && d.percentage > 0)

    // What is plugged in, from lcars-power's list: the strongest USB supply with its watts, else mains.
    function supply(list) {
        const all = Array.isArray(list) ? list : [];
        const usb = all.filter(s => s.kind === "usb").sort((a, b) => b.watts - a.watts)[0];
        if (usb) {
            return "USB" + (usb.watts > 0 ? ", up to " + usb.watts + " W" : "");
        }
        return all.some(s => s.kind === "mains") ? "mains" : "";
    }

    anchorItem: PopupState.anchorOn(kind, screen)
    visible: PopupState.isOpen(kind) && battery !== null
    // A battery that is gone takes its card with it, pinned or not.
    onBatteryChanged: {
        if (battery === null && anchorItem !== null && PopupState.isOpen(kind)) {
            PopupState.hide(kind);
        }
    }
    placement: anchorItem?.mirrored ? "left" : "beside"
    cardWidth: 420
    cardHeight: 4 * grout + column.implicitHeight
    displaySeconds: 60
    onDismissed: PopupState.hide(kind)

    // Whether power-profiles-daemon answers, asked each time the card opens. Its own program is
    // asked, so that the frame goes to the service only where it runs.
    property bool profiles: false
    onVisibleChanged: {
        if (visible) {
            probe.running = true;
        }
    }

    Process {
        id: probe

        command: ["sh", "-c", "command -v powerprofilesctl >/dev/null && powerprofilesctl get >/dev/null 2>&1"]
        onExited: (code, status) => root.profiles = code === 0
    }

    Column {
        id: column

        width: parent.width
        spacing: root.grout

        Item {
            width: parent.width
            height: root.pillHeight

            TitlePill {
                text: Theme.relabel("BATT") + "  " + root.percent + "%"
                fill: root.tone
            }

            PopupText {
                anchors.right: parent.right
                height: parent.height
                verticalAlignment: Text.AlignVCenter
                text: root.battery?.onBattery ? "On battery" : "On mains"
                color: root.alarm !== "" ? root.tone : Theme.role("text_dim")
            }
        }

        // The charge, and where charging stops.
        Item {
            width: parent.width
            height: 14

            SegmentMeter {
                visible: Theme.plates
                anchors.fill: parent
                fraction: root.percent / 100
                rising: false
                warnAt: root.battery ? root.battery.warnAt / 100 : NaN
                critAt: root.battery ? root.battery.critAt / 100 : NaN
            }

            Rectangle {
                visible: !Theme.plates
                anchors.fill: parent
                radius: height / 2
                color: Qt.alpha(root.tone, 0.25)

                Rectangle {
                    width: Math.max(parent.height, parent.width * root.percent / 100)
                    height: parent.height
                    radius: height / 2
                    color: root.tone
                }
            }

            Rectangle {
                visible: (root.extras.stop ?? 0) > 0 && root.extras.stop < 100
                x: Math.round(parent.width * (root.extras.stop ?? 0) / 100) - 1
                y: -3
                width: 2
                height: parent.height + 6
                color: Theme.role("text_body")
            }
        }

        Column {
            width: parent.width

            Repeater {
                model: root.facts

                Item {
                    id: fact

                    required property var modelData

                    width: parent.width
                    height: root.lineHeight

                    PopupText {
                        width: root.nameWidth
                        height: parent.height
                        verticalAlignment: Text.AlignVCenter
                        text: fact.modelData.name
                        color: Theme.role("text_dim")
                    }

                    PopupText {
                        anchors {
                            left: parent.left
                            leftMargin: root.nameWidth
                            right: parent.right
                        }
                        height: parent.height
                        verticalAlignment: Text.AlignVCenter
                        horizontalAlignment: Text.AlignRight
                        text: fact.modelData.value
                        textFormat: Text.PlainText      // a model name is whatever its maker wrote
                        elide: Text.ElideRight
                    }
                }
            }
        }

        // The power profile: the one in force is lit, and a click chooses another. Loaded only
        // where power-profiles-daemon answers.
        Loader {
            active: root.profiles
            visible: active

            sourceComponent: Item {
                width: column.width
                height: root.pillHeight

                PopupText {
                    id: profileName

                    visible: choices.named
                    height: parent.height
                    verticalAlignment: Text.AlignVCenter
                    text: "Profile"
                    color: Theme.role("text_dim")
                }

                // The choices stand at the card's right edge, each as wide as its name asks. Where
                // a theme's pills are too wide to fit beside "Profile", that word goes; if they are
                // wider than the card itself, they narrow together.
                Row {
                    id: choices

                    readonly property real beside: parent.width - profileName.implicitWidth - 2 * root.grout
                    readonly property real gaps: spacing * Math.max(0, shown() - 1)
                    readonly property bool named: wanted() + gaps <= beside
                    readonly property real squeeze: Math.min(1, ((named ? beside : parent.width) - gaps) / Math.max(1, wanted()))

                    function shown() {
                        let count = 0;
                        for (let i = 0; i < pills.count; i++) {
                            count += pills.itemAt(i)?.visible ? 1 : 0;
                        }
                        return count;
                    }

                    function wanted() {
                        let sum = 0;
                        for (let i = 0; i < pills.count; i++) {
                            const pill = pills.itemAt(i);
                            sum += pill?.visible ? pill.implicitWidth : 0;
                        }
                        return sum;
                    }

                    anchors.right: parent.right
                    spacing: root.grout

                    Repeater {
                        id: pills

                        model: [{
                                "name": "Saver",
                                "profile": PowerProfile.PowerSaver
                            }, {
                                "name": "Balanced",
                                "profile": PowerProfile.Balanced
                            }, {
                                "name": "Performance",
                                "profile": PowerProfile.Performance
                            }]

                        TitlePill {
                            id: choice

                            required property var modelData

                            visible: modelData.profile !== PowerProfile.Performance || PowerProfiles.hasPerformanceProfile
                            width: Math.floor(implicitWidth * choices.squeeze)
                            text: modelData.name
                            fill: PowerProfiles.profile === modelData.profile ? Theme.role("focus") : Theme.role("inactive")

                            MouseArea {
                                anchors.fill: parent
                                onClicked: {
                                    PowerProfiles.profile = choice.modelData.profile;
                                    root.keepOpen();
                                }
                            }
                        }
                    }
                }
            }
        }

        Column {
            visible: root.others.length > 0
            width: parent.width

            Repeater {
                model: root.others

                Item {
                    id: other

                    required property var modelData

                    width: parent.width
                    height: root.lineHeight

                    PopupText {
                        anchors {
                            left: parent.left
                            right: charge.left
                            rightMargin: root.grout
                        }
                        height: parent.height
                        verticalAlignment: Text.AlignVCenter
                        text: other.modelData.model || "Device"
                        textFormat: Text.PlainText
                        color: Theme.role("text_dim")
                        elide: Text.ElideRight
                    }

                    PopupText {
                        id: charge

                        anchors.right: parent.right
                        height: parent.height
                        verticalAlignment: Text.AlignVCenter
                        text: Math.round(other.modelData.percentage * 100) + "%"
                    }
                }
            }
        }
    }
}
