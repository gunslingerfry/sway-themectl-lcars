import QtQuick
import "../Frame"
import ".."

// Identification strip: "LCARS 47 · HOST · OUTPUT" in the outer corner, geometry and sector opposite.
Block {
    id: root

    required property var screen

    label: [Theme.label("registry", "LCARS 47"), Theme.hostName(Host.name), screen.name].join(" · ")
    implicitHeight: Theme.geometry("h")

    ElidedLabel {
        mirrored: !root.mirrored
        text: [root.screen.width + "×" + root.screen.height, Theme.label("sector", "Sector 001")].join(" · ")
    }
}
