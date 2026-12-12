import QtQuick
import Quickshell
import "../Sidebar"
import "../Popups"
import ".."
import "Pipelines.js" as PipelinesLib

// GitLab CI pipelines (PipelinesState): how many are under way, and how many merge requests and
// projects have a newest pipeline that failed, with those pipelines named under them, as many as
// `rows` lines hold and then "+N". While one has failed the block takes the theme's alert colour
// (the `urgent` role), by a fresh answer only. Signed out of GitLab it says SIGN IN; while GitLab
// gives no answer it says NO ANSWER, calm, and shows no old counts. A click opens the card
// (Popups/PipelinesPopup). Quiet while nothing runs and nothing has failed, unless signed out;
// hidden without the program of the `pipelines.program` token (default glab).
// It asks every `pipelines.interval` seconds, by default 60 while anything runs and 300 otherwise,
// also while out for being quiet, and a sixth as often while the sidebar leaves it out for room.
// It registers with PopupState as "pipelines" for the card and the IPC target.
ValueBlock {
    id: root

    property color calm                  // the sidebar's colour for this place
    readonly property var screen: QsWindow.window?.screen ?? null
    readonly property var sum: PipelinesState.sum
    readonly property string program: String(PipelinesState.config.program || "glab").trim().replace(/^~(?=\/)/, Quickshell.env("HOME"))
    readonly property int rows: 3

    label: "Pipelines"
    fill: sum.alert ? Theme.role("urgent") : calm
    available: finder.has(program) && sum.state !== "no_program"
    quiet: sum.quiet
    hoverable: true
    value: sum.state === "signed_out" ? Theme.relabel("SIGN IN") : sum.state === "ok" ? sum.running + " " + Theme.relabel("RUN") : "--"
    detail: sum.state === "no_answer" ? Theme.relabel("NO ANSWER") : sum.alert ? sum.failed + " " + Theme.relabel("FAILED") : ""
    details: PipelinesLib.lines(PipelinesState.shown, rows)
    onClicked: PopupState.toggle("pipelines")
    onProgramChanged: finder.check()
    Component.onCompleted: PopupState.register("pipelines", root)

    ProgramCheck {
        id: finder

        programs: [root.program]
        Component.onCompleted: check()
    }

    Timer {
        interval: 1000 * PipelinesState.seconds * (root.visible || root.parent?.hushed === true ? 1 : 6)
        running: root.available
        repeat: true
        triggeredOnStart: true
        onTriggered: PipelinesState.ask(true)
    }
}
