import Quickshell
import QtQuick
import "../Frame"
import ".."

// Opens the power menu on this block's screen.
Block {
    label: "Power"
    hoverable: true
    implicitHeight: Theme.geometry("h") * 2
    onClicked: Menus.open("power", QsWindow.window?.screen ?? null)
}
