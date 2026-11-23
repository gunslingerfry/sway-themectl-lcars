import Quickshell
import Quickshell.Io
import QtQuick
import "../Frame"
import ".."

// Audio spectrum of whatever plays on the default output, as a row of bars. cava does the
// listening and the maths (assets/cava-spectrum.conf: one line of numbers per frame); this block
// draws them. cava runs only while the block is shown, and the block is hidden without cava.
// When cava exits by itself, for example because it cannot reach PipeWire, the block hides, and
// cava is tried again every retryMs until it plays.
// In a conduit theme the bars are stacked segments.
Block {
    id: root

    property var levels: []            // 0..100 per bar
    readonly property int bars: 28
    readonly property int barsHeight: 44
    readonly property int cell: 4      // conduit segment height, with a 1 px gap
    readonly property int retryMs: 30000
    property bool down: false          // cava exited without being asked to
    property bool resting: false       // waiting out retryMs before the next try
    readonly property bool wanted: finder.has("cava") && (down || visible && height > 4)

    label: "Spectrum"
    available: finder.has("cava") && !down
    implicitHeight: 2 * padding + barsHeight + labelHeight

    ProgramCheck {
        id: finder

        programs: ["cava"]
        Component.onCompleted: check()
    }

    Process {
        running: root.wanted && !root.resting
        command: ["cava", "-p", Quickshell.env("HOME") + "/.config/themes/active/assets/cava-spectrum.conf"]
        onExited: {
            root.levels = [];
            if (root.wanted) {      // not stopped on purpose
                root.down = true;
                root.resting = true;
                retry.restart();
            }
        }
        stdout: SplitParser {
            onRead: line => {
                root.down = false;
                const parts = line.split(";");
                if (parts.length < root.bars) {
                    return;
                }
                // Round each bar to the steps the display can show, and redraw only when one
                // moves: every change repaints the whole frame, so idle frames must cost nothing.
                const steps = Math.max(1, Math.floor(root.barsHeight / (root.cell + 1)));
                const next = parts.slice(0, root.bars).map(v => Math.round(Number(v) / 100 * steps) * 100 / steps);
                if (next.some((v, i) => v !== root.levels[i])) {
                    root.levels = next;
                }
            }
        }
    }

    Timer {
        id: retry

        interval: root.retryMs
        onTriggered: root.resting = false
    }

    Row {
        id: row

        readonly property real pitch: (parent.width - 2 * root.padding) / root.bars

        x: root.padding
        y: root.padding
        height: root.barsHeight

        Repeater {
            model: root.bars

            Item {
                id: bar

                required property int index
                readonly property real level: Math.max(0, Math.min(100, root.levels[index] ?? 0))
                readonly property color tone: Theme.conduit ? Theme.role("frame_secondary") : Theme.role("active")

                width: row.pitch
                height: row.height

                Rectangle {      // flat themes: one solid bar
                    visible: !Theme.conduit
                    x: 1
                    width: parent.width - 2
                    height: Math.max(2, parent.height * bar.level / 100)
                    y: parent.height - height
                    radius: 1
                    color: bar.tone
                }

                Repeater {       // conduit themes: lit segments from the bottom up
                    model: Theme.conduit ? Math.floor(row.height / (root.cell + 1)) : 0

                    Rectangle {
                        required property int index
                        readonly property int count: Math.floor(row.height / (root.cell + 1))
                        readonly property bool on: index < Math.round(bar.level / 100 * count)
                        readonly property color lit: index >= count - 1 ? Theme.role("urgent") : index >= count - 3 ? Theme.role("warning") : bar.tone

                        x: 1
                        y: row.height - (index + 1) * (root.cell + 1)
                        width: bar.width - 2
                        height: root.cell
                        color: on ? lit : Qt.alpha(lit, 0.12)
                    }
                }
            }
        }
    }
}
