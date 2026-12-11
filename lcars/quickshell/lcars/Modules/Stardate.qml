import Quickshell
import QtQuick
import "../Frame"
import ".."
import "Format.js" as Format

// Stardate; clicked() is emitted by Block and wired by the left frame. A theme whose `stardate`
// label is empty has none: the block and the grout beside it take no room.
Block {
    readonly property string word: Theme.label("stardate", "Stardate")

    visible: word !== ""
    label: word + " " + Format.stardate(clock.date)
    implicitHeight: Theme.geometry("h")

    SystemClock {
        id: clock

        precision: SystemClock.Minutes
    }
}
