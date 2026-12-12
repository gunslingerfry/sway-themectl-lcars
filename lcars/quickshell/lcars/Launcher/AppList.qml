import QtQuick
import ".."

// Scrolling list of launcher results with black grout between rows.
// `results` is [{ name, genericName, icon, entry, ... }]; the view is `visibleRows` tall at most.
// An entry's `glyph` and `plain`, where it has them, reach its row.
// So do its `chips`, colours drawn where the icon goes, and its `chipSlots`.
ListView {
    id: root

    property var results: []
    property int visibleRows: 10
    readonly property int rowHeight: 48
    readonly property var current: results[currentIndex] ?? null

    signal activated(var result)

    // Moves the selection by `delta` rows, wrapping at both ends.
    function move(delta) {
        if (results.length > 0) {
            currentIndex = (currentIndex + delta + results.length) % results.length;
        }
    }

    implicitHeight: Math.min(results.length, visibleRows) * (rowHeight + spacing) - spacing
    model: results
    spacing: Theme.geometry("g")
    clip: true
    boundsBehavior: Flickable.StopAtBounds
    highlightMoveDuration: 0
    onCurrentIndexChanged: positionViewAtIndex(currentIndex, ListView.Contain)
    onResultsChanged: {
        currentIndex = 0;
        positionViewAtBeginning();
    }

    delegate: AppRow {
        required property var modelData
        required property int index

        width: root.width
        height: root.rowHeight
        name: modelData.name
        genericName: modelData.genericName
        icon: modelData.icon
        glyph: modelData.entry?.glyph ?? ""
        plain: modelData.entry?.plain === true
        chips: modelData.entry?.chips ?? []
        chipSlots: modelData.entry?.chipSlots ?? 0
        selected: index === root.currentIndex
        onHovered: root.currentIndex = index
        onClicked: root.activated(modelData)
    }
}
