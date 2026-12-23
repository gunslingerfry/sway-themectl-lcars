import QtQuick
import ".."
import "Rows.js" as Rows

// A block's one line, as a strip shows it: a Block that shows `lineBlock`, a block as loaded. It
// draws the block's `lineItem` as the whole form draws it, while `lineIcons` allows that, or else
// the block's text (Rows.stripLine()) cut with an ellipsis, beside a LevelBar of its `level` on the
// side away from the label. `lineName` is the block as its list names it, the text of last resort.
// Its host sizes it, one bar high.
Block {
    id: root

    property Item lineBlock: null
    property string lineName
    property bool lineIcons: true      // false where the block's own items cannot be drawn: another window
    readonly property Item drawnItem: lineIcons ? (lineBlock?.lineItem ?? null) : null

    clip: true
    raised: true
    label: fit.elidedText

    // The text cut to the room the label has, measured at `labelSize` in the display face, the most
    // a label is drawn at, as Modules/Windows.qml does.
    TextMetrics {
        id: fit

        font.family: Theme.displayFamily
        font.pixelSize: root.labelSize
        font.hintingPreference: Font.PreferFullHinting
        text: root.lineBlock && !root.drawnItem ? Rows.stripLine({
            "line": root.lineBlock.line,
            "label": root.lineBlock.label === undefined ? undefined : Theme.relabel(root.lineBlock.label),
            "value": root.lineBlock.value,
            "name": root.lineName
        }).toUpperCase() : ""
        elide: Qt.ElideRight
        elideWidth: Math.max(0, root.width - 2 * root.padding - (level.visible ? level.width + root.padding : 0))
    }

    LevelBar {
        id: level

        x: root.mirrored ? root.width - width - root.padding : root.padding
        anchors.verticalCenter: parent.verticalCenter
        width: Math.round(Theme.geometry("W") / 3)
        height: 12
        level: root.lineBlock && !root.drawnItem && typeof root.lineBlock.level === "number" ? root.lineBlock.level : NaN
        tone: root.tone
    }

    ShaderEffectSource {
        visible: root.drawnItem !== null
        sourceItem: root.drawnItem
        x: root.mirrored ? root.width - width - root.padding : root.padding
        anchors.verticalCenter: parent.verticalCenter
        width: Math.min(root.drawnItem?.width ?? 0, root.width - 2 * root.padding)
        height: Math.min(root.drawnItem?.height ?? 0, Theme.geometry("h"))
        sourceRect: Qt.rect(0, 0, width, height)
    }
}
