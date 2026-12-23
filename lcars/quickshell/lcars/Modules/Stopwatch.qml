import QtQuick
import "../Sidebar"
import ".."

// The stopwatch: the frame's one count upwards (StopwatchState), the same on every screen. The
// time counted as its reading, and a meter that fills once a minute. Idle, it shows 0:00, a
// little dimmed; paused, the time counted and HOLD, dimmed as much (in a narrow cell of a row the
// dimming alone says it, to keep the time legible). Its label is short, CHRONO, so that the time
// still fits beside it on a strip. A click starts, pauses, or resumes it, and a right click clears
// it. `calm` is the block's colour while it counts.
MeterCell {
    id: root

    property color calm: Theme.sideColor(0)
    readonly property color shade: Theme.role("bg")
    readonly property string phase: StopwatchState.phase
    readonly property bool narrow: width < Theme.geometry("W") * 0.75

    name: "CHRONO"
    hoverable: true
    quiet: phase === "idle"
    baseFill: phase === "running" ? calm : Qt.tint(calm, Qt.rgba(shade.r, shade.g, shade.b, 0.25))
    level: StopwatchState.share
    warnAt: NaN
    critAt: NaN
    reading: phase === "paused" && !narrow ? StopwatchState.clock + " " + Theme.label("timer_paused", "HOLD") : StopwatchState.clock
    onClicked: StopwatchState.press()
    onRightClicked: StopwatchState.stop()
}
