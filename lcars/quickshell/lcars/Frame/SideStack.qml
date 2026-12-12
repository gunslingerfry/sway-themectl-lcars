import QtQuick
import QtQuick.Layouts
import ".."
import "Rows.js" as Rows

// The sidebar column of one layout: the modules Slots lists for it, in order, one grout apart,
// coloured by visible slot (and by the slow walk of that order, where a theme turns it on). Optional entries drop out lowest-priority-last when the column cannot
// also keep `cascadeMinRows` of the filling module. A dropped module stays in the layout at zero
// height with its width intact, so the measurements the decision reads never depend on it. It is
// hidden, so whatever it polls only while visible stops. A module that cannot work here says so
// with its `available` property (Frame/Block.qml), and the column leaves it out.
// A name the catalog lacks is a block of the user's own, a file in Modules/ that an overlay lays
// over the theme: see describe(). One whose file is missing or does not load is left out.
// An entry may be a row of blocks side by side (Frame/Rows.js): the blocks shown share the width,
// one grout apart, and take the height of the tallest. The fit takes the row as one unit, and its
// blocks take the next colours in order. A conduit theme stacks a row's blocks at full width, as if
// they were listed one after the other.
// An entry marked "~" leaves its block out, as one not available, once the block has been `quiet`
// for `quietAfter` (the `quiet.after` token), and brings it back as soon as it is not.
Item {
    id: root

    required property string layout
    readonly property int grout: Theme.geometry("g")
    readonly property int cascadeMinRows: 8
    readonly property int cascadeLeastRows: 5    // an optional filling module shows only with room for this many
    readonly property int cascadeRowHeight: 22   // ReadoutList.rowHeight
    readonly property int quietAfter: Rows.quietAfter(Theme.lookup("quiet", "after", null))   // ms
    readonly property var catalog: ({
        "battery": { "source": "../Modules/Battery.qml", "color": "calm" },
        "notify": { "source": "../Modules/Notify.qml" },
        "privacy": { "source": "../Modules/Privacy.qml", "color": "slotFill" },
        "audio": { "source": "../Modules/Audio.qml" },
        "bluetooth": { "source": "../Modules/Bluetooth.qml" },
        "spectrum": { "source": "../Modules/Spectrum.qml" },
        "meters": { "source": "../Modules/Meters.qml", "argProperty": "only" },
        "net": { "source": "../Modules/Net.qml" },
        "tray": { "source": "../Modules/Tray.qml" },
        "actions": { "source": "../Modules/Actions.qml" },
        "weather": { "source": "../Modules/Weather.qml" },
        "disks": { "source": "../Modules/Disks.qml" },
        "todo": { "source": "../Modules/Todo.qml" },
        "agents": { "source": "../Modules/Agents.qml" },
        "awake": { "source": "../Modules/Awake.qml", "color": "calm" },
        "units": { "source": "../Modules/Units.qml", "color": "calm" },
        "timer": { "source": "../Modules/Countdown.qml", "color": "calm" },
        "backlight": { "source": "../Modules/Backlight.qml", "color": "calm" },
        "windows": { "source": "../Modules/Windows.qml", "argProperty": "mode" },
        "updates": { "source": "../Modules/Updates.qml", "color": "calm" },
        "phone": { "source": "../Modules/Phone.qml", "color": "calm" },
        "pipelines": { "source": "../Modules/Pipelines.qml", "color": "calm" },
        "readout": { "source": "../Modules/Readout.qml", "argProperty": "key" },
        "cascade": { "source": "../Modules/Cascade.qml", "fills": true, "argProperty": "mode" }
    })
    readonly property var rows: {
        const out = [];
        Slots.entries(layout).forEach(entry => {
            const members = entry.members.filter(member => {
                if (describe(member.name)) {
                    return true;
                }
                console.warn("SideStack: '" + member.name + "' in " + layout + " is not a block's name");
                return false;
            });
            if (members.length > 1 && stacked) {
                members.forEach(member => out.push({ "members": [member] }));
            } else if (members.length > 0) {
                out.push({ "members": members });
            }
        });
        return out;
    }
    property var shown: []    // per row, the fit's verdict
    property var slotOf: []   // per row, each block's visible index for the colour rotation, -1 when off
    // Whether a row's blocks stand one above the other: Theme.conduit, followed one turn of the event
    // loop late, so that the blocks a switch destroys have finished placing themselves.
    property bool stacked: Theme.conduit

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
    onRowsChanged: schedule()
    Component.onCompleted: stacked = Theme.conduit      // from here on, set by `restack`

    Connections {
        target: Theme

        function onConduitChanged() {
            restack.restart();
        }
    }

    // Deferred through a child timer rather than Qt.callLater, so nothing fires on a stack that a
    // layout switch has already torn down. Delegates poke the timer directly rather than calling
    // this, since a declared function cannot be invoked on an object whose context is gone.
    function schedule() {
        refit.restart();
    }

    // Mandatory rows first, then optional ones in list order while they fit beside the filling
    // module's reserve. A filling module marked optional gives way first: it reserves nothing,
    // takes whatever height is left over, and goes when that is under `cascadeLeastRows`
    // (Rows.fit()). Publishes the verdicts and a report for `slots fit`.
    function recompute() {
        const units = rows.map((row, r) => {
            const slot = repeater.itemAt(r);
            return {
                "members": row.members.map((member, m) => {
                    const cell = slot ? slot.cells.itemAt(m) : null;
                    return {
                        "need": cell ? cell.need : 0,
                        "hidden": member.hidden,
                        "optional": member.optional,
                        "present": cell ? cell.present : true,
                        "quiet": cell ? cell.hushed : false,
                        "fills": describe(member.name).fills === true
                    };
                })
            };
        });
        const verdict = Rows.fit(units, height, grout, cascadeMinRows * cascadeRowHeight, cascadeLeastRows * cascadeRowHeight);
        shown = verdict.shown;
        slotOf = verdict.slotOf;
        // A block as before; a row as its blocks joined by "+", with each of them below it.
        // A block marked "~" also says whether it is hidden for being quiet.
        const describeMember = (member, unit, on) => Object.assign({
            "name": member.name + (member.arg ? ":" + member.arg : ""),
            "need": unit.need,
            "shown": on,
            "hidden": member.hidden,
            "optional": member.optional
        }, member.hush ? { "quiet": unit.quiet } : {});
        Slots.report(layout, {
            "height": height,
            "reserve": verdict.reserve,
            "used": verdict.used,
            "modules": rows.map((row, r) => {
                if (row.members.length === 1) {
                    return describeMember(row.members[0], units[r].members[0], verdict.shown[r]);
                }
                return {
                    "name": row.members.map(member => member.name + (member.arg ? ":" + member.arg : "")).join("+"),
                    "need": verdict.needs[r],
                    "shown": verdict.shown[r],
                    "optional": row.members.every(member => member.hidden || member.optional),
                    "members": row.members.map((member, m) => describeMember(member, units[r].members[m], verdict.slotOf[r][m] >= 0))
                };
            })
        });
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: 0

        Repeater {
            id: repeater

            model: root.rows

            delegate: Item {
                id: slot

                required property int index
                required property var modelData
                readonly property bool sidebarRow: true     // the span a card from any block in it stands clear of (Rows.span)
                readonly property var slots: root.slotOf[index] ?? null
                readonly property bool on: root.shown[index] ?? modelData.members.some(member => !member.hidden)
                readonly property bool first: slots !== null && slots.indexOf(0) >= 0
                // Per block, whether it shows: the fit's verdict, or until there is one, not hidden.
                readonly property var showing: modelData.members.map((member, m) => slots !== null ? slots[m] >= 0 : !member.hidden)
                readonly property var spans: Rows.split(width, root.grout, showing)
                readonly property bool fills: modelData.members.some((member, m) => showing[m] && root.describe(member.name).fills === true)
                readonly property real need: {
                    let most = 0;
                    for (let i = 0; i < children.length; i++) {
                        if (children[i].showing === true) {
                            most = Math.max(most, children[i].need);
                        }
                    }
                    return most;
                }
                readonly property int lead: first ? 0 : root.grout
                property alias cells: cellRepeater

                Layout.fillWidth: true
                Layout.fillHeight: fills && on
                Layout.preferredHeight: on ? need + lead : 0
                Layout.minimumHeight: fills ? 0 : Layout.preferredHeight

                Repeater {
                    id: cellRepeater

                    model: slot.modelData.members

                    delegate: Loader {
                        id: loader

                        required property int index
                        required property var modelData
                        readonly property var meta: root.describe(modelData.name)
                        readonly property bool showing: slot.showing[index] === true
                        // Marked "~" and not hidden: it then follows its block's `quiet`.
                        readonly property bool hushes: modelData.hush === true && !modelData.hidden
                        readonly property bool quiet: hushes && item?.quiet === true
                        // Left out for being quiet: quiet for `quietAfter`, or quiet when it loaded. A
                        // block that polls only while visible also polls while this is true, to learn
                        // when to come back.
                        property bool hushed: false
                        readonly property bool present: status !== Loader.Error && (item?.available ?? true) && !hushed
                        readonly property real need: item ? item.implicitHeight : 0
                        // Shown, as tall as its row; not shown, as tall as it is, as a dropped block always was.
                        readonly property bool stretched: showing ? slot.fills : meta.fills === true

                        x: slot.spans[index].x
                        y: slot.lead
                        width: slot.spans[index].width
                        height: stretched ? Math.max(0, slot.height - slot.lead) : showing ? slot.need : need
                        visible: showing
                        clip: slot.modelData.members.length > 1 && width < slot.width   // a block beside another keeps to its own rectangle
                        onNeedChanged: refit.restart()
                        onPresentChanged: refit.restart()
                        onQuietChanged: {
                            if (!quiet) {
                                hush.stop();
                                hushed = false;
                            } else if (!hushed) {
                                hush.restart();
                            }
                        }
                        Component.onCompleted: {
                            const props = {};
                            if (meta.argProperty && modelData.arg) {
                                props[meta.argProperty] = modelData.arg;
                            }
                            setSource(meta.source, props);
                        }
                        onLoaded: {
                            // A block of the user's own takes its colour and its argument only if it
                            // has the properties for them.
                            const tint = meta.color ?? "fill";
                            if (!meta.own || tint in item) {
                                item[tint] = Qt.binding(() => Surge.sideColor(Math.max(0, (root.slotOf[slot.index] ?? [])[loader.index] ?? slot.index)));
                            }
                            if (meta.own && modelData.arg && "arg" in item) {
                                item.arg = modelData.arg;      // with no colon, the block keeps its own
                            }
                            hush.stop();
                            hushed = quiet;
                            refit.restart();
                        }
                        onStatusChanged: {
                            if (status === Loader.Error) {
                                console.warn("SideStack: no block '" + modelData.name + "' in " + root.layout + ": " + meta.source.slice(3) + " did not load");
                                refit.restart();
                            }
                        }

                        Timer {
                            id: hush

                            interval: root.quietAfter
                            onTriggered: loader.hushed = loader.quiet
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

    Timer {
        id: restack

        interval: 0
        onTriggered: root.stacked = Theme.conduit
    }
}
