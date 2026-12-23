import QtQuick
import "../Sidebar"
import ".."

// One timer as a gauge: `unit`, a TimerUnit of the frame's two. A meter of the share of the run
// that is left, and the time left as its reading. Idle, it shows the length a click starts, a
// little dimmed; paused, the time left and HOLD, dimmed as much (in a narrow cell the dimming
// alone says it, to keep the time legible); at zero, DONE, lit in the warning colour until
// clicked. A click starts, pauses, resumes, or clears it, and a right click stops it.
// The length is set in the cell: while the pointer is over it, two tabs show at the end away
// from its label and reading, which stay in sight: the upper adds a step and the lower takes one
// off, and the wheel does the same a notch at a time (Countdown.nudge()). `said` is its one line
// for a strip: its name and reading, or HOLD and the time left while it is paused, which a strip
// has no room to add to the name. `calm` is its colour while it runs.
MeterCell {
    id: root

    required property var unit
    property color calm: Theme.sideColor(0)
    readonly property color shade: Theme.role("bg")
    readonly property string phase: unit.phase
    readonly property bool narrow: width < Theme.geometry("W") * 0.75
    readonly property string said: phase === "paused" ? Theme.label("timer_paused", "HOLD") + " " + unit.clock
        : Theme.relabel(name) + " " + root.reading
    // The tabs show while the pointer is over the cell or over one of them, but not on a timer
    // that is done, which a click anywhere clears.
    readonly property bool tabbed: phase !== "done" && (containsMouse || less.containsMouse || more.containsMouse)

    name: unit.tag === "" ? "TIMER" : "TIMER " + unit.tag
    hoverable: true
    quiet: phase === "idle"
    baseFill: phase === "done" ? Theme.role("warning")
        : phase === "idle" || phase === "paused" ? Qt.tint(calm, Qt.rgba(shade.r, shade.g, shade.b, 0.25)) : calm
    level: unit.share
    warnAt: NaN
    critAt: NaN
    reading: phase === "done" ? Theme.label("timer_done", "DONE")
        : phase === "paused" && !narrow ? unit.clock + " " + Theme.label("timer_paused", "HOLD") : unit.clock
    onClicked: unit.press()
    onRightClicked: unit.stop()
    onWheel: delta => unit.wheel(delta)

    // One of the two tabs: `notch` steps at a click, `glyph` drawn on a plate.
    component Tab: MouseArea {
        id: tab

        property int notch
        property string glyph

        width: parent.width
        enabled: root.phase !== "done"
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton
        onClicked: root.unit.nudge(notch)
        onWheel: event => root.wheel(event.angleDelta.y)

        Rectangle {
            visible: root.tabbed
            anchors.fill: parent
            anchors.margins: 2
            color: Qt.alpha(root.shade, 0.88)
            border.width: tab.containsMouse ? 2 : 1
            border.color: tab.containsMouse ? Theme.role("hover") : Qt.alpha(root.tone, 0.7)

            Text {
                anchors.centerIn: parent
                text: tab.glyph
                textFormat: Text.PlainText
                color: tab.containsMouse ? Theme.role("hover") : root.tone
                font.family: Theme.displayFamily
                font.pixelSize: Math.max(12, Math.min(20, parent.height - 4))
                font.bold: true
            }
        }
    }

    // The tabs, in the room a theme gives a block's content, at the end the label is not at: a
    // theme puts a block's label at either end.
    Item {
        x: root.labelItem.x + root.labelItem.width / 2 > root.width / 2 ? 0 : parent.width - width
        width: Math.max(24, Math.round(parent.width * 0.22))
        height: parent.height

        Tab {
            id: more

            height: Math.floor(parent.height / 2)
            notch: 1
            glyph: "+"
        }

        Tab {
            id: less

            y: more.height
            height: parent.height - more.height
            notch: -1
            glyph: "\u2212"
        }
    }
}
