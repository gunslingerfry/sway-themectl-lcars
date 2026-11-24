import QtQuick
import QtQuick.Layouts
import ".."

// The sidebar column of one layout: the modules Slots lists for it, in order, one grout apart,
// coloured by visible slot (and by the slow walk of that order, where a theme turns it on). Optional entries drop out lowest-priority-last when the column cannot
// also keep `cascadeMinRows` of the filling module. A dropped module stays in the layout at zero
// height with its width intact, so the measurements the decision reads never depend on it. It is
// hidden, so whatever it polls only while visible stops. A module that cannot work here says so
// with its `available` property (Frame/Block.qml), and the column leaves it out.
Item {
    id: root

    required property string layout
    readonly property int grout: Theme.geometry("g")
    readonly property int cascadeMinRows: 8
    readonly property int cascadeLeastRows: 5    // an optional filling module shows only with room for this many
    readonly property int cascadeRowHeight: 22   // ReadoutList.rowHeight
    readonly property var catalog: ({
        "battery": { "source": "../Modules/Battery.qml", "color": "calm" },
        "notify": { "source": "../Modules/Notify.qml" },
        "audio": { "source": "../Modules/Audio.qml" },
        "bluetooth": { "source": "../Modules/Bluetooth.qml" },
        "spectrum": { "source": "../Modules/Spectrum.qml" },
        "meters": { "source": "../Modules/Meters.qml" },
        "net": { "source": "../Modules/Net.qml" },
        "tray": { "source": "../Modules/Tray.qml" },
        "actions": { "source": "../Modules/Actions.qml" },
        "weather": { "source": "../Modules/Weather.qml" },
        "disks": { "source": "../Modules/Disks.qml" },
        "todo": { "source": "../Modules/Todo.qml" },
        "readout": { "source": "../Modules/Readout.qml", "argProperty": "key" },
        "cascade": { "source": "../Modules/Cascade.qml", "fills": true, "argProperty": "mode" }
    })
    readonly property var entries: Slots.entries(layout).filter(entry => {
        if (catalog[entry.name]) {
            return true;
        }
        console.warn("SideStack: unknown module '" + entry.name + "' in " + layout);
        return false;
    })
    property var shown: []    // per entry, the fit's verdict
    property var slotOf: []   // per entry, its visible index for the colour rotation, -1 when off

    onHeightChanged: schedule()
    onEntriesChanged: schedule()

    // Deferred through a child timer rather than Qt.callLater, so nothing fires on a stack that a
    // layout switch has already torn down. Delegates poke the timer directly rather than calling
    // this, since a declared function cannot be invoked on an object whose context is gone.
    function schedule() {
        refit.restart();
    }

    // Mandatory modules first, then optional ones in list order while they fit beside the
    // filling module's reserve. A filling module marked optional gives way first: it reserves
    // nothing, takes whatever height is left over, and goes when that is under `cascadeLeastRows`.
    // Publishes the verdicts and a report for `slots fit`.
    function recompute() {
        const count = entries.length;
        const needs = [];
        const present = [];
        let reserve = 0;
        for (let i = 0; i < count; i++) {
            const slot = repeater.itemAt(i);
            needs.push(slot ? slot.need : 0);
            present.push(slot ? slot.present : true);
            if (!entries[i].hidden && !entries[i].optional && catalog[entries[i].name].fills) {
                reserve += cascadeMinRows * cascadeRowHeight;
            }
        }
        const flags = [];
        let used = 0;
        for (let i = 0; i < count; i++) {
            const entry = entries[i];
            if (entry.hidden || !present[i]) {
                flags.push(false);
            } else if (catalog[entry.name].fills) {
                flags.push(true);
            } else if (!entry.optional) {
                flags.push(true);
                used += needs[i] + grout;
            } else {
                flags.push(null);
            }
        }
        for (let i = 0; i < count; i++) {
            if (flags[i] === null) {
                flags[i] = used + needs[i] + grout + reserve <= height;
                if (flags[i]) {
                    used += needs[i] + grout;
                }
            }
        }
        for (let i = 0; i < count; i++) {
            if (flags[i] === true && entries[i].optional && catalog[entries[i].name].fills) {
                flags[i] = height - used - grout >= cascadeLeastRows * cascadeRowHeight;
            }
        }
        let index = 0;
        shown = flags;
        slotOf = flags.map(on => on ? index++ : -1);
        Slots.report(layout, {
            "height": height,
            "reserve": reserve,
            "used": used,
            "modules": entries.map((entry, i) => ({
                "name": entry.name + (entry.arg ? ":" + entry.arg : ""),
                "need": needs[i],
                "shown": flags[i],
                "hidden": entry.hidden,
                "optional": entry.optional
            }))
        });
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: 0

        Repeater {
            id: repeater

            model: root.entries

            delegate: Item {
                id: slot

                required property int index
                required property var modelData
                readonly property var meta: root.catalog[modelData.name]
                readonly property bool on: root.shown[index] ?? !modelData.hidden
                readonly property bool first: root.slotOf[index] === 0
                readonly property bool present: loader.item?.available ?? true
                readonly property real need: loader.item ? loader.item.implicitHeight : 0
                readonly property int lead: first ? 0 : root.grout

                Layout.fillWidth: true
                Layout.fillHeight: meta.fills === true && on
                Layout.preferredHeight: on ? need + lead : 0
                Layout.minimumHeight: meta.fills ? 0 : Layout.preferredHeight
                onNeedChanged: refit.restart()
                onPresentChanged: refit.restart()

                Loader {
                    id: loader

                    anchors {
                        left: parent.left
                        right: parent.right
                        top: parent.top
                        topMargin: slot.lead
                    }
                    height: slot.meta.fills ? Math.max(0, slot.height - slot.lead) : slot.need
                    visible: slot.on
                    Component.onCompleted: {
                        const props = {};
                        if (slot.meta.argProperty && slot.modelData.arg) {
                            props[slot.meta.argProperty] = slot.modelData.arg;
                        }
                        setSource(slot.meta.source, props);
                    }
                    onLoaded: {
                        item[slot.meta.color ?? "fill"] = Qt.binding(() => Surge.sideColor(Math.max(0, root.slotOf[slot.index] ?? slot.index)));
                        refit.restart();
                    }
                }
            }
        }
    }

    Timer {
        id: refit

        interval: 0
        onTriggered: root.recompute()
    }
}
