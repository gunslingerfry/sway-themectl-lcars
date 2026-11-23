import Quickshell
import Quickshell.Wayland
import QtQuick

// Full-output click catcher with the centre panel sliding down from under the header.
PanelWindow {
    id: root

    required property var server
    property bool open: false
    readonly property int panelWidth: 560

    signal closeRequested()

    visible: open
    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "lcars-popup"
    // Exclusive while open: focus moves to the shade as it drops, so the compositor's inactive dim
    // lands on the content once, not on the dismiss click.
    WlrLayershell.keyboardFocus: open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    MouseArea {
        anchors.fill: parent
        onClicked: root.closeRequested()
    }

    Item {
        id: area

        anchors {
            fill: parent
            topMargin: Outputs.insetTop()
            bottomMargin: Outputs.insetBottom()
            rightMargin: Outputs.insetRight(root.screen) + Outputs.elbowClearance(root.screen)
        }
        clip: true

        Loader {
            id: loader

            active: root.open
            anchors.right: parent.right
            width: root.panelWidth
            height: Math.min(item ? item.implicitHeight : 0, area.height)
            onLoaded: item.forceActiveFocus()

            sourceComponent: CenterPanel {
                server: root.server
                y: -height * (1 - slide.progress)
                onCloseRequested: root.closeRequested()

                QtObject {
                    id: slide

                    property real progress: 0

                    NumberAnimation on progress {
                        from: 0
                        to: 1
                        duration: 150
                        easing.type: Easing.OutCubic
                    }
                }
            }
        }
    }
}
