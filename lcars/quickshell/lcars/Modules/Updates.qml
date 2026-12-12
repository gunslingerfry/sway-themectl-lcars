import QtQuick
import Quickshell
import Quickshell.Io
import "../Sidebar"
import "../Popups"
import ".."
import "Updates.js" as UpdatesLib

// How many package updates wait, from bin/lcars-updates. While any of them is a security fix the
// block takes the urgent colour and says how many are; STALE says the last look failed and the
// count is the last good one. "--" until a look has succeeded. Quiet until an answer says that
// something waits. A click opens the card (Popups/UpdatesPopup), which lists them, looks again,
// and starts an upgrade.
//
// The helper keeps its answer in ~/.local/state/lcars and looks again only every
// `updates.interval` minutes (default 60, never under 15), so the block may ask it as often as it
// likes. `updates.check` is a command of the person's own in place of the Arch programs, and
// `updates.upgrade` the upgrade command, run in a terminal (the `terminal.float` token). Available
// with checkupdates and fakeroot on PATH, or with `updates.check`. It registers with PopupState as
// "updates" so that shell.qml's IPC target "updates" can reach it.
ValueBlock {
    id: root

    property color calm: Theme.sideColor(0)
    property var told: null              // the helper's last answer, or null
    readonly property var screen: QsWindow.window?.screen ?? null
    readonly property string helper: Quickshell.env("HOME") + "/.config/themes/active/bin/lcars-updates"
    readonly property var config: Theme.tokens.updates ?? {}
    readonly property string check: typeof config.check === "string" ? config.check.trim() : ""
    readonly property string upgradeCommand: typeof config.upgrade === "string" && config.upgrade.trim() !== "" ? config.upgrade.trim() : String(told?.upgrade ?? "")
    readonly property var shown: UpdatesLib.summary(told)
    readonly property bool looking: poll.running
    property bool forceNext: false       // a look asked for while the helper was busy

    // Asks the helper for its answer, which it gives from what it kept unless that is due; with
    // `force`, has it look now. One question at a time: a forced one asked meanwhile follows.
    function refresh(force) {
        if (poll.running) {
            forceNext = forceNext || force === true;
            return;
        }
        poll.command = UpdatesLib.args(helper, config.interval, check, force === true);
        poll.running = true;
    }

    // Opens a terminal running the upgrade command, through the helper, which notes when it ends;
    // "" or why not. The terminal is detached: a reload of the frame never stops an upgrade.
    function upgrade() {
        if (upgradeCommand === "") {
            return "no upgrade command";
        }
        Quickshell.execDetached(UpdatesLib.terminal(Theme.lookup("terminal", "float", "foot"), helper, upgradeCommand));
        upgradeWatch.left = 240;
        upgradeWatch.restart();
        return "";
    }

    label: "Updates"
    fill: shown.security > 0 ? Theme.role("urgent") : calm
    available: check !== "" || finder.has(["checkupdates", "fakeroot"])
    quiet: !shown.known || shown.count === 0
    hoverable: true
    value: shown.known ? shown.count : "--"
    detail: shown.security > 0 ? shown.security + " " + Theme.relabel("SECURITY") : shown.stale ? Theme.relabel("STALE") : ""
    detail2: shown.security > 0 && shown.stale ? Theme.relabel("STALE") : ""
    onClicked: PopupState.toggle("updates")
    onAvailableChanged: {
        if (available && told === null) {
            refresh(false);
        }
    }
    Component.onCompleted: {
        PopupState.register("updates", root);
        if (available) {
            refresh(false);
        }
    }

    ProgramCheck {
        id: finder

        programs: ["checkupdates", "fakeroot"]
        Component.onCompleted: check()
    }

    // Asks again when the helper's answer falls due; it looks only then, so this is cheap.
    Timer {
        id: next

        interval: UpdatesLib.wait(root.told, root.config.interval, Date.now())
        running: root.available && !poll.running
        onTriggered: root.refresh(false)
    }

    // For two hours after an upgrade starts, asks every half minute: the helper looks again as
    // soon as the upgrade has ended. A longer one is seen at the next look the interval brings.
    Timer {
        id: upgradeWatch

        property int left: 0

        interval: 30000
        repeat: true
        onTriggered: {
            root.refresh(false);
            if (--left <= 0) {
                stop();
            }
        }
    }

    // A forced look asked for while another question ran, a turn of the event loop after it.
    Timer {
        id: again

        interval: 1
        onTriggered: root.refresh(true)
    }

    Process {
        id: poll

        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const answer = JSON.parse(text);
                    if (answer !== null && typeof answer === "object") {
                        root.told = answer;
                    }
                } catch (e) {
                }
            }
        }
        onRunningChanged: {
            if (!running && root.forceNext) {
                root.forceNext = false;
                again.restart();
            }
        }
    }
}
