import QtQuick
import Quickshell.Services.Pipewire
import "../Sidebar"
import ".."
import "Privacy.js" as Privacy

// The microphone, a camera, or the screen in use, and the programs using each, in the warning
// colour. Shown only while one of them is in use. What counts is Privacy.js's to say, from the
// PipeWire links into capture streams.
ValueBlock {
    id: root

    property color slotFill        // the colour the sidebar would give this place: unused, it always warns
    // Links into anything but a sink, among them every capture. Each is bound with both its ends,
    // so that its state and their properties fill in: unbound, a group's state stays Unlinked.
    readonly property var captures: Pipewire.linkGroups.values.filter(group => group.source && group.target && !group.target.isSink)
    readonly property var used: Privacy.uses(
        captures.reduce((all, group) => all.concat([group.source, group.target]), []).map(node => ({ "id": node.id, "properties": node.properties })),
        captures.map(group => ({ "source": group.source.id, "target": group.target.id, "active": group.state === PwLinkState.Active })))
    readonly property var shown: Privacy.describe(used, {
        "mic": Theme.relabel("Mic"),
        "camera": Theme.relabel("Cam"),
        "screen": Theme.relabel("Screen")
    })

    // The value at full size, to shrink it to the width, down to the size of the lines under it,
    // before it is cut short.
    TextMetrics {
        id: valueMetrics

        font.family: Theme.displayFamily
        font.hintingPreference: Font.PreferFullHinting
        font.pixelSize: 30
        text: root.shown.value.toUpperCase()
    }

    label: "Privacy"
    available: used.length > 0
    quiet: !available
    fill: Theme.role("warning")
    value: shown.value
    valueSize: Math.max(detailSize, Math.min(30, Math.floor(30 * (width - 2 * padding - 1) / Math.max(1, valueMetrics.advanceWidth))))
    details: shown.details

    PwObjectTracker {
        objects: root.captures.reduce((all, group) => all.concat([group, group.source, group.target]), [])
    }
}
