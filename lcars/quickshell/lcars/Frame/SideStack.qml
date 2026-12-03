import QtQuick
import QtQuick.Layouts
import ".."

// The sidebar column of one layout: the modules Slots lists for it, in order, one grout apart,
// coloured by visible slot (and by the slow walk of that order, where a theme turns it on). Optional entries drop out lowest-priority-last when the column cannot
// also keep `cascadeMinRows` of the filling module. A dropped module stays in the layout at zero
// height with its width intact, so the measurements the decision reads never depend on it. It is
// hidden, so whatever it polls only while visible stops. A module that cannot work here says so
// with its `available` property (Frame/Block.qml), and the column leaves it out.
// A name the catalog lacks is a block of the user's own, a file in Modules/ that an overlay lays
// over the theme: see describe(). One whose file is missing or does not load is left out.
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
        "agents": { "source": "../Modules/Agents.qml" },
        "readout": { "source": "../Modules/Readout.qml", "argProperty": "key" },
        "cascade": { "source": "../Modules/Cascade.qml", "fills": true, "argProperty": "mode" }
    })
    readonly property var entries: Slots.entries(layout).filter(entry => {
        if (describe(entry.name)) {
            return true;
        }
        console.warn("SideStack: '" + entry.name + "' in " + layout + " is not a block's name");
        return false;
    })
    property var shown: []    // per entry, the fit's verdict
    property var slotOf: []   // per entry, its visible index for the colour rotation, -1 when off

    // What the column needs to know of the module called `name`: the catalog's entry, or for any
    // other name the user's own block of that name. Its file is Modules/<Name>.qml, the name with
    // each dash-separated word capitalised and the dashes dropped: "disk-io" is Modules/DiskIo.qml.
    // What follows the colon in the list reaches it as `arg`, if it has such a property.
    // Null for a name that could not be a file's: anything but lower-case letters, digits, and
    // single dashes, starting with a letter.
    function describe(name) {
        if (catalog[name]) {
            return catalog[name];
        }
        if (!/^[a-z][a-z0-9]*(-[a-z0-9]+)*$/.test(name)) {
            return null;
        }
        return {
            "source": "../Modules/" + name.split("-").map(word => word[0].toUpperCase() + word.slice(1)).join("") + ".qml",
            "own": true
        };
    }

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
            if (!entries[i].hidden && !entries[i].optional && describe(entries[i].name).fills) {
                reserve += cascadeMinRows * cascadeRowHeight;
            }
        }
        const flags = [];
        let used = 0;
        for (let i = 0; i < count; i++) {
            const entry = entries[i];
            if (entry.hidden || !present[i]) {
                flags.push(false);
            } else if (describe(entry.name).fills) {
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
            if (flags[i] === true && entries[i].optional && describe(entries[i].name).fills) {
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
                readonly property var meta: root.describe(modelData.name)
                readonly property bool on: root.shown[index] ?? !modelData.hidden
                readonly property bool first: root.slotOf[index] === 0
                readonly property bool present: loader.status !== Loader.Error && (loader.item?.available ?? true)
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
                        // A block of the user's own takes its colour and its argument only if it
                        // has the properties for them.
                        const tint = slot.meta.color ?? "fill";
                        if (!slot.meta.own || tint in item) {
                            item[tint] = Qt.binding(() => Surge.sideColor(Math.max(0, root.slotOf[slot.index] ?? slot.index)));
                        }
                        if (slot.meta.own && slot.modelData.arg && "arg" in item) {
                            item.arg = slot.modelData.arg;      // with no colon, the block keeps its own
                        }
                        refit.restart();
                    }
                    onStatusChanged: {
                        if (status === Loader.Error) {
                            console.warn("SideStack: no block '" + slot.modelData.name + "' in " + root.layout + ": " + slot.meta.source.slice(3) + " did not load");
                            refit.restart();
                        }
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
