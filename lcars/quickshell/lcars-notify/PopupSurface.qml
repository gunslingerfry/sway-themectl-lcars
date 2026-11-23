import Quickshell
import Quickshell.Wayland
import QtQuick

// Popup stack of one output: top-right inside the frame, sized to the cards.
PanelWindow {
    id: root

    required property var server
    required property string outputName
    readonly property int cardWidth: 480

    readonly property bool wanted: Outputs.isFocused(outputName) && server.popups.length > 0

    visible: wanted
    anchors {
        top: true
        right: true
    }
    margins {
        top: Outputs.insetTop()
        right: Outputs.insetRight(screen) + Outputs.elbowClearance(screen)
    }
    implicitWidth: cardWidth
    implicitHeight: stack.implicitHeight
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    mask: Region {
        item: stack
    }
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "lcars-popup"

    Column {
        id: stack

        width: parent.width
        spacing: Theme.geometry("g")

        Repeater {
            model: ScriptModel {
                values: root.server.popups
            }

            Card {
                id: card

                required property var modelData

                width: stack.width
                entry: modelData

                Binding {
                    target: card.entry
                    property: "hovered"
                    value: card.hovered
                }
            }
        }
    }
}
