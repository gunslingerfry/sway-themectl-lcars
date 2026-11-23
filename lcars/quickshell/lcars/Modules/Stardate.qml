import Quickshell
import QtQuick
import "../Frame"
import ".."
import "Format.js" as Format

// Stardate; clicked() is emitted by Block and wired by the left frame.
Block {
    label: "Stardate " + Format.stardate(clock.date)
    implicitHeight: Theme.geometry("h")

    SystemClock {
        id: clock

        precision: SystemClock.Minutes
    }
}
