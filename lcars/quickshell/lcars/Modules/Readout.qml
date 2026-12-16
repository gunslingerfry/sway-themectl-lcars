import QtQuick
import "../Frame"
import "../Sidebar"
import ".."

// What a command prints, run again every so often. The `readouts` token holds each readout by
// name, and the sidebar entry "readout:<name>" shows one, for example:
//   "readouts": { "load": { "label": "LOAD", "command": ["cat", "/proc/loadavg"], "interval": 30 } }
// label defaults to the name in capitals. The block is hidden while the token has no readout by
// its name. `shape` chooses how the block is drawn and how tall it is:
//   "value"  (the default) the first line large, then up to `rows` small lines (default 2)
//   "list"   up to `rows` small lines (default 4) and no large one
//   "line"   as tall as a bar: the label and the first line, side by side
//   "meter"  a bar drawn from the first number on the first line, with the line beside the
//            label as its reading. `min` and `max` are the bar's ends (default 0 and 100) and
//            `unit` is added to a reading that is a bare number. Past `warn` and `crit`, in
//            the command's own numbers, the block takes the warning and the urgent colour;
//            give `crit` below `warn` for a gauge where low is bad, such as a battery.
// `rows` is at most 12. How the command is run, and what a click or the wheel does to it, is
// CommandFeed's. On a strip it shows its label and first line, and a meter its level.
Item {
    id: root

    property string key
    property color fill: Theme.role("frame_primary")
    readonly property var config: (Theme.tokens.readouts ?? {})[key] ?? null
    readonly property bool available: config !== null
    readonly property string shape: ["list", "line", "meter"].includes(config?.shape) ? config.shape : "value"
    readonly property string title: config?.label ?? key.toUpperCase()
    readonly property var lines: feed.lines
    readonly property int rows: Math.max(shape === "list" ? 1 : 0, Math.min(12, Math.floor(number(config?.rows, shape === "list" ? 4 : 2))))
    // The meter's: its ends, the number read, and whether its alarm rises with the level.
    readonly property real low: number(config?.min, 0)
    readonly property real high: number(config?.max, 100)
    readonly property real warn: number(config?.warn, NaN)
    readonly property real crit: number(config?.crit, NaN)
    readonly property real reading: {
        const found = /-?\d+(?:\.\d+)?/.exec(lines[0] ?? "");
        return found ? Number(found[0]) : NaN;
    }
    // The first line, with the meter's `unit` after a bare number.
    readonly property string first: {
        const text = (lines[0] ?? "--").trim();
        return shape === "meter" && config?.unit && /^-?\d+(\.\d+)?$/.test(text) ? text + config.unit : text;
    }
    readonly property string line: Theme.relabel(title) + " " + first
    readonly property real level: shape === "meter" && isFinite(reading) ? toLevel(reading) : NaN

    // A press on the block as a whole, as on a strip, goes to the command as one on its shape does.
    signal clicked()
    signal middleClicked()
    signal rightClicked()
    signal wheel(int delta)

    // `value` as a number, or `fallback` where it is not one.
    function number(value, fallback) {
        return typeof value === "number" && isFinite(value) ? value : fallback;
    }

    // Where a reading stands along the bar, 0 to 100. NaN for a reading or a bar that is not there.
    function toLevel(n) {
        return high > low ? 100 * (n - low) / (high - low) : NaN;
    }

    implicitHeight: body.item?.implicitHeight ?? 0
    visible: available
    onClicked: feed.fire(1)
    onMiddleClicked: feed.fire(2)
    onRightClicked: feed.fire(3)
    onWheel: delta => feed.turn(delta)

    CommandFeed {
        id: feed

        key: root.key
        config: root.config
        active: root.visible
    }

    Loader {
        id: body

        anchors.fill: parent
        sourceComponent: root.shape === "meter" ? meter : root.shape === "line" ? lineShape : root.shape === "list" ? list : value
    }

    // Every shape is a Block, and a press on any of them goes to the command.
    Connections {
        target: body.item

        function onClicked() {
            feed.fire(1);
        }

        function onMiddleClicked() {
            feed.fire(2);
        }

        function onRightClicked() {
            feed.fire(3);
        }

        function onWheel(delta) {
            feed.turn(delta);
        }
    }

    Component {
        id: value

        ValueBlock {
            fill: root.fill
            hoverable: feed.runnable
            label: root.title
            value: root.lines[0] ?? "--"
            valueSize: 24
            details: root.lines.slice(1, 1 + root.rows)
        }
    }

    Component {
        id: list

        ValueBlock {
            fill: root.fill
            hoverable: feed.runnable
            label: root.title
            headless: true
            details: root.lines.length > 0 ? root.lines.slice(0, root.rows) : ["--"]
        }
    }

    Component {
        id: lineShape

        Block {
            id: bar

            fill: root.fill
            hoverable: feed.runnable
            centerLabel: true
            implicitHeight: Theme.geometry("h")
            // Cut to the bar's width here: a block's label does not shorten itself.
            label: fit.elidedText((Theme.relabel(root.title) + " " + (root.lines[0] ?? "--")).toUpperCase(), Qt.ElideRight,
                Math.max(0, width - 2 * padding))

            FontMetrics {
                id: fit

                font.family: Theme.displayFamily
                font.hintingPreference: Font.PreferFullHinting
                font.pixelSize: bar.labelSize
            }
        }
    }

    Component {
        id: meter

        MeterCell {
            baseFill: root.fill
            hoverable: feed.runnable
            name: root.title
            reading: root.first
            level: isFinite(root.reading) ? root.toLevel(root.reading) : NaN     // no reading: no bar, and no alarm
            warnAt: root.toLevel(root.warn)
            critAt: root.toLevel(root.crit)
            rising: !(root.crit < root.warn)
        }
    }
}
