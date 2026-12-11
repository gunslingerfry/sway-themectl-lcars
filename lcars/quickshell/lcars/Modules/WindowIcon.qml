import QtQuick
import Quickshell.Widgets
import ".."
import "Windows.js" as Windows

// What stands for a window (Windows.look), in a square `size` wide: its workspace's icon or its
// application's glyph, drawn as text in `ink` in the face the workspaces block draws workspace
// icons in; else the application's own icon, in its own colours; else a mark in `ink` with the
// first letter of the application's name. Used by the windows block and its card.
Item {
    id: root

    required property var win            // one of WindowList.windows, or null for none
    property color ink: Theme.blockInk
    property int size: 24
    readonly property string appId: win?.appId ?? ""
    readonly property string source: WindowList.appIcon(appId)
    readonly property var look: Windows.look(win, WindowList.settings, source !== "", WindowList.appName(appId))
    readonly property bool lettered: look.kind === "workspace" || look.kind === "glyph"
    // The glyphs' ink at 100 px, which the drawn text is scaled to fit and centred by: a Nerd Font
    // glyph is often wider than its advance.
    readonly property rect inkBox: inkMetrics.tightBoundingRect
    readonly property real inkScale: inkBox.width > 0 && inkBox.height > 0 ? Math.min(0.88 * size / inkBox.width, 0.88 * size / inkBox.height, size / 100) : size / 100

    implicitWidth: size
    implicitHeight: size

    TextMetrics {
        id: inkMetrics

        font.family: Theme.nerdFamily
        font.pixelSize: 100
        text: root.lettered ? root.look.text : ""
    }

    Text {
        id: glyphText

        visible: root.win !== null && root.lettered
        x: (root.size - root.inkBox.width * root.inkScale) / 2 - root.inkBox.x * root.inkScale
        y: (root.size - root.inkBox.height * root.inkScale) / 2 - root.inkBox.y * root.inkScale - baselineOffset
        text: root.lettered ? root.look.text : ""
        textFormat: Text.PlainText
        color: root.ink
        font.family: Theme.nerdFamily
        font.pixelSize: Math.max(1, Math.round(100 * root.inkScale))
    }

    IconImage {
        anchors.fill: parent
        visible: root.win !== null && root.look.kind === "own"
        source: visible ? root.source : ""
    }

    Rectangle {
        anchors.fill: parent
        visible: root.win !== null && root.look.kind === "letter"
        radius: Math.round(root.size / 6)
        color: "transparent"
        border.width: 2
        border.color: root.ink

        Text {
            anchors.centerIn: parent
            text: root.look.kind === "letter" ? root.look.text : ""
            textFormat: Text.PlainText
            color: root.ink
            font.family: Theme.displayFamily
            font.hintingPreference: Font.PreferFullHinting
            font.pixelSize: Math.round(root.size * 2 / 3)
        }
    }
}
