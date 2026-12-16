import QtQuick
import QtQuick.Layouts
import ".."
import "../Modules"

// Frame of the rightmost screen: mirror image of FrameLeft, rows listed from the inner edge outward.
Chrome {
    id: root

    required property var screen
    readonly property int tinyWidth: Theme.geometry("h")
    readonly property int modeWidth: 160
    readonly property int mprisWidth: 520
    readonly property int capWidth: 24

    frameMirrored: true
    topLabel: Theme.label("top_right", "LCARS 47")

    headContent: [
        Block {
            fill: Theme.color("butterscotch")
            capLeft: true
            Layout.preferredWidth: root.capWidth
            Layout.fillHeight: true
        },
        Grout {},
        Block {
            fill: Theme.color("lilac")
            Layout.preferredWidth: root.tinyWidth
            Layout.fillHeight: true
        },
        Grout {},
        Mode {
            id: modeBlock
            // Only shown while a binding mode other than default is active (e.g. resize).
            visible: mode !== "default"
            fill: Theme.blockColor(0)
            Layout.preferredWidth: root.modeWidth
            Layout.fillHeight: true
        },
        Grout { visible: modeBlock.visible },
        StripStack {
            layout: "right-top"
        },
        Title {
            screen: root.screen
            fill: Theme.blockColor(3)
            Layout.fillWidth: true
            Layout.fillHeight: true
        },
        Grout { visible: mprisBlock.visible },
        Mpris {
            id: mprisBlock
            fill: Theme.blockColor(2)
            Layout.preferredWidth: root.mprisWidth
            Layout.fillHeight: true
        },
        Grout {},
        Workspaces {
            screen: root.screen
            fill: Theme.blockColor(1)
            Layout.fillHeight: true
        }
    ]

    footContent: [
        Block {
            fill: Theme.color("butterscotch")
            capLeft: true
            Layout.preferredWidth: root.capWidth
            Layout.fillHeight: true
        },
        Grout {},
        StripStack {
            layout: "right-bottom"
        },
        Registry {
            screen: root.screen
            fill: Theme.color("barley")
            Layout.fillWidth: true
            Layout.fillHeight: true
        }
    ]

    sideContent: [
        SideStack {
            layout: "right"
            Layout.fillWidth: true
            Layout.fillHeight: true
        }
    ]
}
