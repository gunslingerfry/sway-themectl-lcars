import QtQuick
import "../Sidebar"
import ".."

// The timer: the frame's one countdown (TimerState), the same on every screen. A meter of the
// share of the run that is left, and the time left as its reading. Idle, it shows the length a
// click starts, dimmed; paused, the time left and HOLD, dimmed too (in a narrow cell of a row the
// dimming alone says it, to keep the time legible); at zero, DONE, lit in the warning colour
// until clicked. A click starts, pauses, resumes, or clears it, a right click stops it, and the
// wheel adds or takes a minute a notch. `calm` is the block's colour while it runs.
MeterCell {
    id: root

    property color calm: Theme.sideColor(0)
    readonly property color shade: Theme.role("bg")
    readonly property string phase: TimerState.phase
    readonly property bool narrow: width < Theme.geometry("W") * 0.75

    name: "TIMER"
    hoverable: true
    quiet: phase === "idle"
    baseFill: phase === "done" ? Theme.role("warning")
        : phase === "idle" || phase === "paused" ? Qt.tint(calm, Qt.rgba(shade.r, shade.g, shade.b, 0.55)) : calm
    level: TimerState.share
    warnAt: NaN
    critAt: NaN
    reading: phase === "done" ? Theme.label("timer_done", "DONE")
        : phase === "paused" && !narrow ? TimerState.clock + " " + Theme.label("timer_paused", "HOLD") : TimerState.clock
    onClicked: TimerState.press()
    onRightClicked: TimerState.stop()
    onWheel: delta => TimerState.wheel(delta)
}
