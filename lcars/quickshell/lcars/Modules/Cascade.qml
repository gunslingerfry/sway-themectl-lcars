import QtQuick
import "../Frame"
import "../Sidebar"
import ".."

// Live readout column on black beside a coloured spine.
// mode "procs" lists the busiest processes; "counters" lists load, GPU and uptime.
Item {
    id: root

    property color fill
    property string mode: "procs"
    readonly property int spineWidth: Theme.geometry("h") * 2 / 3
    readonly property bool mirrored: spine.mirrored

    Rectangle {
        visible: !Theme.conduit
        anchors.fill: parent
        color: Theme.color("black")
    }

    Block {
        id: spine

        anchors {
            top: parent.top
            bottom: parent.bottom
            left: root.mirrored ? undefined : parent.left
            right: root.mirrored ? parent.right : undefined
        }
        // In a conduit theme the readout is one big bare screen, so the block spans the module
        // and the list sits inside its panel.
        width: Theme.conduit ? parent.width : root.spineWidth
        fill: root.fill
        tilt: Theme.conduit ? (root.mode === "counters" ? -0.5 : 0.8) : 0   // knocked about, each its own way
    }

    Loader {
        rotation: spine.tilt
        transformOrigin: Item.Center
        opacity: spine.picture          // the list stutters with the screen it sits on
        antialiasing: true
        layer.enabled: spine.tilt !== 0
        layer.smooth: true
        layer.sourceRect: Qt.rect(-2, -2, width + 4, height + 4)   // a clear rim, so the edge itself is filtered
        readonly property int housing: Theme.conduit ? spine.spine + spine.hang + spine.padding : 0

        anchors {
            top: parent.top
            bottom: parent.bottom
            left: root.mirrored || Theme.conduit ? parent.left : spine.right
            right: !root.mirrored || Theme.conduit ? parent.right : spine.left
            leftMargin: Theme.conduit ? (root.mirrored ? 2 * spine.padding : housing) : spine.padding
            rightMargin: Theme.conduit ? (root.mirrored ? housing : 2 * spine.padding) : spine.padding
            topMargin: Theme.conduit ? spine.padding : 0
            bottomMargin: Theme.conduit ? spine.padding : 0
        }
        clip: true
        sourceComponent: root.mode === "counters" ? counters : procs
    }

    Component {
        id: procs

        ProcessList {}
    }

    Component {
        id: counters

        CounterList {}
    }
}
