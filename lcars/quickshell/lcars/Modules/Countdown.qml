import QtQuick
import ".."

// The timer block: the frame's countdowns (TimerState), the same on every screen. Where it has
// room, as alone in a sidebar, it shows both timers side by side; in a row of a layout, the first
// one. `timer:2` in a layout is the second timer alone (`which`). Each timer is a TimerCell, which
// says what it shows and what a click, a right click, the wheel, and its two tabs do.
// To a strip it is one timer, `lead`: the first, or the second while that one alone is not idle,
// with that timer's own line for a strip (TimerCell.said).
// `calm` is the block's colour while a timer runs.
Item {
    id: root

    property color calm: Theme.sideColor(0)
    property string which: ""
    property bool available: true
    readonly property bool pair: which === "" && width >= Theme.geometry("W") * 0.75
    readonly property int gap: Theme.geometry("g")
    readonly property var lead: pair && one.phase === "idle" && two.phase !== "idle" ? two : one
    readonly property bool quiet: one.quiet && (!pair || two.quiet)
    readonly property string line: lead.said
    readonly property real level: lead.level
    readonly property color fill: lead.fill

    signal clicked()
    signal rightClicked()
    signal middleClicked()
    signal wheel(int delta)

    implicitHeight: one.implicitHeight
    onClicked: lead.clicked()
    onRightClicked: lead.rightClicked()
    onWheel: delta => lead.wheel(delta)

    TimerCell {
        id: one

        width: root.pair ? Math.floor((root.width - root.gap) / 2) : root.width
        height: root.height
        unit: root.which === "2" ? TimerState.second : TimerState.first
        calm: root.calm
    }

    TimerCell {
        id: two

        visible: root.pair
        x: root.width - width
        width: one.width
        height: root.height
        unit: TimerState.second
        calm: root.calm
    }
}
