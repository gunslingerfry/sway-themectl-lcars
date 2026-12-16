import QtQuick
import "../Popups"
import QtQuick.Layouts
import Quickshell
import ".."

// Skeleton of one screen's frame: two elbows, a header bar, a footer bar and a sidebar column,
// all flush with the screen edges and separated by one grout.
// frameMirrored puts the sidebar on the right edge; Blocks read it to flip their labels.
// The five painted items are exposed so the window mask can be built from them.
// sided false leaves out the sidebar and both elbows (their items are then null), and the bars
// run from edge to edge.
// While a block is pulled (Frame/Pull.qml) its one line follows the pointer over this screen, the
// strip block popped here closes, and the right button pressed here ends the pull.
Item {
    id: root

    property bool frameMirrored: false
    property bool sided: true
    property string topLabel
    // `labels.time` = "unix" shows the epoch second, counting, instead of a date.
    readonly property bool unixTime: Theme.label("time", "") === "unix"
    property string bottomLabel: unixTime ? String(Math.floor(clock.date.getTime() / 1000))
                                                                    : Qt.formatDateTime(clock.date, "yyyy-MM-dd HH:mm")
    property int topArm: 200
    property int bottomArm: 200
    property int elbowDrop: Theme.geometry("R")

    property alias headContent: headRow.data
    property alias footContent: footRow.data
    property alias sideContent: sideCol.data

    readonly property Item topElbowItem: sided ? topElbow : null
    readonly property Item bottomElbowItem: sided ? bottomElbow : null
    readonly property Item headItem: headRow
    readonly property Item footItem: footRow
    readonly property Item sideItem: sideCol
    // The whole form of the one strip block open on this screen, or null (Frame/StripStack.qml).
    // The frame's input region takes it in.
    property Item popped: null
    // Whether the pointer is over this frame's input region, and where, in this item's coordinates.
    readonly property bool pointerIn: pointerWatch.hovered
    readonly property point pointerAt: pointerWatch.point.position

    readonly property int grout: Theme.geometry("g")
    readonly property int barH: Theme.geometry("h")
    readonly property int sideW: sided ? Theme.geometry("W") : 0

    HoverHandler {
        id: pointerWatch
    }

    // The right button pressed anywhere on this frame during a pull ends the pull with nothing
    // changed. Off the frame, the grip that holds the pull learns of it itself (Frame/PullGrip.qml).
    TapHandler {
        acceptedButtons: Qt.RightButton
        enabled: Pull.active
        onPressedChanged: {
            if (pressed) {
                Pull.cancel();
            }
        }
    }

    Connections {
        target: Pull

        function onActiveChanged() {
            if (Pull.active) {
                root.popped = null;
            }
        }
    }

    SystemClock {
        id: clock

        precision: root.unixTime ? SystemClock.Seconds : SystemClock.Minutes
    }

    Elbow {
        id: topElbow

        visible: root.sided
        x: root.frameMirrored ? root.width - width : 0
        y: 0
        corner: root.frameMirrored ? "topRight" : "topLeft"
        arm: root.topArm
        drop: root.elbowDrop
        label: root.topLabel
        fill: Theme.color("orange")
    }

    Elbow {
        id: bottomElbow

        visible: root.sided
        x: root.frameMirrored ? root.width - width : 0
        y: root.height - height
        corner: root.frameMirrored ? "bottomRight" : "bottomLeft"
        arm: root.bottomArm
        drop: root.elbowDrop
        label: root.bottomLabel
        labelMono: root.unixTime
        labelLead: root.unixTime ? "0" : ""     // room for the digit the count has yet to reach
        fill: Theme.color("orange")

        // The date/time corner opens the calendar card for this screen.
        readonly property var screen: QsWindow.window?.screen ?? null
        onClicked: PopupState.toggle("clock")
        Component.onCompleted: {
            if (root.sided) {
                PopupState.register("clock", bottomElbow);
            }
        }
    }

    RowLayout {
        id: headRow

        x: root.frameMirrored || !root.sided ? 0 : topElbow.width + root.grout
        y: 0
        width: root.width - (root.sided ? topElbow.width + root.grout : 0)
        height: root.barH
        spacing: 0
    }

    RowLayout {
        id: footRow

        readonly property bool conduitFlip: true   // a footer's outer edge is its bottom

        x: root.frameMirrored || !root.sided ? 0 : bottomElbow.width + root.grout
        y: root.height - root.barH
        width: root.width - (root.sided ? bottomElbow.width + root.grout : 0)
        height: root.barH
        spacing: 0
    }

    ColumnLayout {
        id: sideCol

        x: root.frameMirrored ? root.width - root.sideW : 0
        y: topElbow.height + root.grout
        width: root.sideW
        height: bottomElbow.y - root.grout - y
        spacing: 0
    }

    // The block being pulled, one line high, centred on the pointer while it is on this screen, on
    // a plate of the ground colour one grout larger all round and ringed in the block's colour, so
    // that it stands clear of what lies under it even where a theme draws in lines only.
    // Its own icons are drawn only in the window that holds it, so here it shows its text.
    Item {
        id: held

        readonly property var screen: QsWindow.window?.screen ?? null
        readonly property point at: Qt.point(Pull.point.x - (screen?.x ?? 0), Pull.point.y - (screen?.y ?? 0))
        readonly property color ink: Pull.block?.fill ?? Pull.tint

        visible: Pull.active && Pull.block !== null && at.x >= 0 && at.y >= 0 && at.x < root.width && at.y < root.height
        x: Math.round(at.x - width / 2)
        y: Math.round(at.y - height / 2)
        z: 1
        width: Theme.geometry("W") + 2 * root.grout
        height: root.barH + 2 * root.grout

        Rectangle {
            anchors.fill: parent
            color: Theme.role("bg")
            radius: Theme.geometry("radius")
            border.width: Math.max(1, Theme.geometry("border"))
            border.color: held.ink
        }

        OneLine {
            x: root.grout
            y: root.grout
            width: Theme.geometry("W")
            height: root.barH
            lineBlock: held.visible ? Pull.block : null
            lineName: Pull.member ? Pull.member.name + (Pull.member.arg ? ":" + Pull.member.arg : "") : ""
            lineIcons: false
            fill: held.ink
        }
    }
}
