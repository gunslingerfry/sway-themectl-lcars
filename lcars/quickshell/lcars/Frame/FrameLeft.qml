import QtQuick
import QtQuick.Layouts
import ".."
import "../Modules"

// Frame of the leftmost screen: sidebar on the left edge, host elbow at the top-left.
Chrome {
    id: root

    required property var screen
    readonly property int modeWidth: 160
    readonly property int stardateWidth: 260
    readonly property int tinyWidth: Theme.geometry("h")
    readonly property int capWidth: 24

    signal tributeRequested()

    frameMirrored: false
    topLabel: Theme.label("top_left", Theme.hostName(Host.name))

    headContent: [
        Workspaces {
            screen: root.screen
            fill: Theme.blockColor(1)
            Layout.fillHeight: true
        },
        Grout {},
        Block {
            fill: Theme.color("violet")
            Layout.preferredWidth: root.tinyWidth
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
            layout: "left-top"
        },
        Grout { visible: modeBlock.visible },
        Mode {
            id: modeBlock
            // Only shown while a binding mode other than default is active (e.g. resize).
            visible: mode !== "default"
            fill: Theme.blockColor(0)
            Layout.preferredWidth: root.modeWidth
            Layout.fillHeight: true
        },
        Grout {},
        Power {
            fill: Theme.color("lilac")
            label: "PWR"
            labelSize: 12
            centerLabel: true
            Layout.preferredWidth: root.tinyWidth
            Layout.fillHeight: true
        },
        Grout {},
        Block {
            fill: Theme.color("butterscotch")
            capRight: true
            Layout.preferredWidth: root.capWidth
            Layout.fillHeight: true
        }
    ]

    footContent: [
        Registry {
            screen: root.screen
            fill: Theme.color("barley")
            Layout.fillWidth: true
            Layout.fillHeight: true
        },
        StripStack {
            layout: "left-bottom"
        },
        Grout {
            visible: stardate.visible
        },
        Stardate {
            id: stardate

            fill: Theme.blockColor(2)
            Layout.preferredWidth: root.stardateWidth
            Layout.fillHeight: true
            onClicked: root.tributeRequested()
        },
        Grout {},
        Block {
            fill: Theme.color("butterscotch")
            capRight: true
            Layout.preferredWidth: root.capWidth
            Layout.fillHeight: true
        }
    ]

    sideContent: [
        SideStack {
            layout: "left"
            Layout.fillWidth: true
            Layout.fillHeight: true
        }
    ]
}
