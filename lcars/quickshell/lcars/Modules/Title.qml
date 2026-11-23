import Quickshell.I3
import Quickshell.Wayland
import QtQuick
import "../Frame"
import ".."
import "Format.js" as Format

// Focused window ("APP – TITLE", cut on the left at maxChars) when this screen owns focus,
// otherwise the label of the workspace showing on this screen. A busy spinner glyph at the head of
// the title (Claude Code rotates ◐◓◑◒ there) is dropped and a pulsing pill stands in for it.
Block {
    id: root

    required property var screen
    readonly property int maxChars: 60
    readonly property var toplevel: ToplevelManager.activeToplevel
    readonly property bool ownsFocus: toplevel !== null && I3.focusedMonitor !== null && I3.focusedMonitor.name === screen.name
    readonly property var workspace: I3.monitorFor(screen)?.activeWorkspace ?? null
    readonly property var busyMatch: (toplevel?.title ?? "").match(/^[◐◓◑◒✳✶✻✽✢⠋⠙⠹⠸⠼⠴⠦⠧⠇⠏]\s*/)
    readonly property bool busy: ownsFocus && busyMatch !== null
    readonly property string title: busyMatch ? (toplevel?.title ?? "").slice(busyMatch[0].length) : toplevel?.title ?? ""
    readonly property string windowText: [toplevel?.appId ?? "", title].filter(s => s.length > 0).join(" – ")
    readonly property int pillWidth: 16
    readonly property int pillHeight: 8
    readonly property string workspaceText: workspace ? "Workspace " + Format.workspaceText(workspace.number, workspace.name) : ""

    implicitHeight: Theme.geometry("h")

    ElidedLabel {
        id: label

        mirrored: root.mirrored
        anchors.leftMargin: padding + (root.busy && root.mirrored ? root.pillWidth + padding : 0)
        anchors.rightMargin: padding + (root.busy && !root.mirrored ? root.pillWidth + padding : 0)
        text: Format.clipLeft(root.ownsFocus ? root.windowText : root.workspaceText, root.maxChars)
    }

    Rectangle {
        id: pulse

        visible: root.busy
        anchors {
            left: root.mirrored ? parent.left : undefined
            right: root.mirrored ? undefined : parent.right
            leftMargin: root.padding
            rightMargin: root.padding
            verticalCenter: label.verticalCenter
        }
        width: root.pillWidth
        height: root.pillHeight
        radius: height / 2
        color: Theme.color("black")

        SequentialAnimation on opacity {
            running: pulse.visible
            loops: Animation.Infinite
            onStopped: pulse.opacity = 1

            NumberAnimation {
                to: 0.2
                duration: 700
                easing.type: Easing.InOutSine
            }

            NumberAnimation {
                to: 1
                duration: 700
                easing.type: Easing.InOutSine
            }
        }
    }
}
