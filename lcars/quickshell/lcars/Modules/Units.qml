import QtQuick
import Quickshell
import Quickshell.Io
import "../Sidebar"
import "../Popups"
import ".."
import "UnitLines.js" as UnitLines

// Failed systemd units, the system manager's and the user's: their count, and under it their
// names, as many as `rows` lines hold and then "+N" (Modules/UnitLines.js). A user unit's name
// starts with the `units_user` label, "~" unless a theme says otherwise. The block is drawn in
// the warning colour and shows only while a unit has failed.
//
// bin/lcars-units asks systemctl every `units.interval` seconds (default 60), and at once on a
// click or refresh(). `units.ignore` is a list of shell patterns for units not to count. Without
// systemctl, or while no manager can be asked, nothing is counted and the block stays hidden.
// It registers with PopupState as "units" so that shell.qml's IPC target "units" can reach it.
ValueBlock {
    id: root

    property color calm                  // the sidebar's colour for this place; unused, as the block only shows a fault
    property var told: null              // the helper's last answer, or null
    readonly property var screen: QsWindow.window?.screen ?? null
    readonly property var config: Theme.tokens.units ?? {}
    readonly property int seconds: Math.max(5, Math.floor(Number(config.interval) || 60))
    readonly property var ignore: (Array.isArray(config.ignore) ? config.ignore : []).map(String).filter(p => p.trim() !== "")
    readonly property int count: Math.max(0, Math.floor(Number(told?.count) || 0))
    readonly property int rows: 4

    // Asks again now, unless an answer is already on its way.
    function refresh() {
        poll.running = true;
    }

    label: "Failed"
    fill: Theme.role("warning")
    available: count > 0
    quiet: !available
    hoverable: true
    value: count
    details: UnitLines.lines(told, rows, Theme.label("units_user", "~"))
    onClicked: refresh()
    Component.onCompleted: PopupState.register("units", root)

    // Hidden for want of a failure, it must go on asking to learn of the next one; shown, or with
    // failures but hidden or left out by the sidebar, as the agents block does.
    Timer {
        interval: 1000 * root.seconds * (root.visible || !root.available ? 1 : 6)
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: root.refresh()
    }

    Process {
        id: poll

        command: [Quickshell.env("HOME") + "/.config/themes/active/bin/lcars-units"].concat(root.ignore.reduce((args, p) => args.concat(["--ignore", p]), []))
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const answer = JSON.parse(text);
                    root.told = answer !== null && typeof answer === "object" ? answer : null;
                } catch (e) {
                    root.told = null;
                }
            }
        }
    }
}
