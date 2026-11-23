import Quickshell
import QtQuick

// Popup stack on every output; only the focused output shows it.
Variants {
    id: root

    required property var server

    model: Quickshell.screens
    PopupSurface {
        required property var modelData

        screen: modelData
        outputName: modelData.name
        server: root.server
    }
}
