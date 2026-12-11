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

    readonly property int grout: Theme.geometry("g")
    readonly property int barH: Theme.geometry("h")
    readonly property int sideW: sided ? Theme.geometry("W") : 0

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
}
