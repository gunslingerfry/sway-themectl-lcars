import QtQuick
import Quickshell
import ".."

// One-line Block label that elides to the Block's width instead of growing it.
// Sits in the bottom-right corner, or bottom-left when mirrored; elides at the far end.
Text {
    id: root

    property bool mirrored: false

    // What it shows comes from outside the frame, a window's title for one, and is never markup.
    textFormat: Text.PlainText

    // Where it lies round the sweep's loop, and how lit it is as the light passes (conduit themes).
    property real place: 0
    readonly property real lit: Theme.conduit ? Surge.near(place) : 0

    function locate() {
        const mid = mapToItem(null, width / 2, height / 2);
        place = Surge.place(mid.x + (QsWindow.window?.screen?.x ?? 0), mid.y);
    }

    // Layout can move this after it was first placed, so find the spot again as each lap begins.
    Connections {
        target: Surge

        function onSweepingChanged() {
            if (Surge.sweeping) {
                root.locate();
            }
        }
    }

    Component.onCompleted: Qt.callLater(locate)
    onXChanged: Qt.callLater(locate)
    onWidthChanged: Qt.callLater(locate)

    readonly property int padding: Theme.geometry("g")

    anchors {
        left: parent.left
        right: parent.right
        bottom: parent.bottom
        leftMargin: padding
        rightMargin: padding
    }
    horizontalAlignment: mirrored ? Text.AlignLeft : Text.AlignRight
    elide: mirrored ? Text.ElideRight : Text.ElideLeft
    color: Theme.conduit ? Qt.lighter(Theme.blockInk, 1 + 0.5 * lit) : Theme.blockInk
    font.family: Theme.displayFamily
    font.hintingPreference: Font.PreferFullHinting
    font.pixelSize: Math.min(20, Math.round(Theme.geometry("h") * 0.72))
    font.capitalization: Font.AllUppercase

    // On a run of pipes the text needs a plate behind it to stay readable.
    Rectangle {
        z: -1
        visible: Theme.conduit && parent.text.length > 0
        x: (parent.mirrored ? 0 : parent.width - parent.contentWidth) - parent.padding
        y: -1
        width: parent.contentWidth + 2 * parent.padding
        height: parent.height + 2
        color: Qt.rgba(Theme.role("frame_primary").r * 0.22 * parent.lit, Theme.role("frame_primary").g * 0.22 * parent.lit, Theme.role("frame_primary").b * 0.22 * parent.lit, 1)
        border.width: 1
        border.color: Qt.lighter(Theme.role("frame_primary"), 1 + 0.8 * parent.lit)
    }
}
