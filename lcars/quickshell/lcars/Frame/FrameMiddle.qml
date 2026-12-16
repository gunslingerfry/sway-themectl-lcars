import QtQuick
import QtQuick.Layouts
import ".."
import "../Popups"
import "../Modules"

// Frame of a screen between the leftmost and the rightmost: no sidebar and no elbows, and both
// bars run straight from edge to edge, no end caps, as one stretch of the bars on either side.
// The foot bar's first block shows the date and time the elbows show elsewhere, and opens the
// calendar card for this screen.
Chrome {
    id: root

    required property var screen
    readonly property int modeWidth: 160
    readonly property int tinyWidth: Theme.geometry("h")

    sided: false

    headContent: [
        // A short plain piece first: in a conduit theme it is a run of duct, which joins the plate
        // that ends the bar of a middle screen on the left.
        Block {
            fill: Theme.blockColor(0)
            Layout.preferredWidth: root.tinyWidth
            Layout.fillHeight: true
        },
        Grout {},
        Workspaces {
            screen: root.screen
            fill: Theme.blockColor(1)
            Layout.fillHeight: true
        },
        Grout {},
        Title {
            screen: root.screen
            fill: Theme.blockColor(3)
            Layout.fillWidth: true
            Layout.fillHeight: true
        },
        StripStack {
            layout: "middle-top"
        },
        Grout { visible: modeBlock.visible },
        Mode {
            id: modeBlock
            // Only shown while a binding mode other than default is active (e.g. resize).
            visible: mode !== "default"
            fill: Theme.blockColor(0)
            Layout.preferredWidth: root.modeWidth
            Layout.fillHeight: true
        }
    ]

    footContent: [
        Block {
            id: clockBlock

            readonly property var screen: root.screen

            fill: Theme.color("orange")
            label: root.bottomLabel
            Layout.preferredWidth: root.bottomArm
            Layout.fillHeight: true
            onClicked: PopupState.toggle("clock")
            Component.onCompleted: PopupState.register("clock", clockBlock)
        },
        Grout {},
        Registry {
            screen: root.screen
            fill: Theme.color("barley")
            Layout.fillWidth: true
            Layout.fillHeight: true
        },
        StripStack {
            layout: "middle-bottom"
        }
    ]
}
