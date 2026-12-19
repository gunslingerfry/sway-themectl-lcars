import QtQuick
import Quickshell
import Quickshell.Io
import "../Sidebar"
import "../Popups"
import ".."
import "Phone.js" as PhoneLib

// A phone paired through KDE Connect: its name beside its battery in per cent, the `phone_charging`
// label ("+") after that while it charges, and a meter of the charge. Not charging, it turns
// warning below 20% and urgent below 10%. While notifications wait on the phone, the
// `phone_notifications` label ("•") and their count follow. With several phones reachable it shows
// the one the `phone.device` token names, by name or id, else the first. A click opens a card with
// every reachable phone and its controls (Popups/PhonePopup); act() does what they ask.
//
// bin/lcars-phone asks kdeconnect-cli and kdeconnectd every `phone.interval` seconds (default 30)
// and never starts the daemon. Each look reads how many notifications wait; their texts, the newest
// `phone.rows` (default 5), only while the card is open and `phone.notifications` is "list" (the
// default); "count" reads no text, and false nothing of them. A mount that works opens the phone's
// files as the frame opens an address. The block is quiet while no phone is reachable, and hidden
// without kdeconnect-cli. It registers with PopupState as "phone" so that shell.qml's IPC target
// "phone" can reach it. `calm` is its colour while nothing is wrong.
MeterCell {
    id: root

    property color calm: Theme.sideColor(0)
    property var told: null              // the helper's last answer kept (Phone.js settle()), or null
    property int misses: 0               // answers passed over since the last one kept
    property var last: null              // the last action's answer, {action, id, done, error}, for a few seconds
    property bool owed: false            // a look was asked for while one was under way
    readonly property var screen: QsWindow.window?.screen ?? null     // the card opens on the block's screen
    readonly property string helper: Quickshell.env("HOME") + "/.config/themes/active/bin/lcars-phone"
    readonly property int seconds: Math.max(5, Math.floor(Number(Theme.lookup("phone", "interval", 30)) || 30))
    readonly property var phones: PhoneLib.devices(told)
    readonly property var phone: PhoneLib.pick(phones, Theme.lookup("phone", "device", ""))
    readonly property string mark: Theme.label("phone_charging", "+")
    readonly property string noteMode: PhoneLib.noteMode(Theme.lookup("phone", "notifications", "list"))
    readonly property string tally: PhoneLib.tally(phone, Theme.label("phone_notifications", "\u2022"))
    readonly property bool busy: actor.running

    // Asks again now, or once the answer on its way has come. The texts of the notifications are
    // asked for only while the card is open.
    function refresh() {
        if (poll.running) {
            owed = true;
        } else {
            poll.command = [helper, "get", "--notifications", PhoneLib.noteArgument(noteMode, PopupState.isOpen("phone"), Theme.lookup("phone", "rows", 5))];
            poll.running = true;
        }
    }

    // Asks for `action` ("ring", "ping", "clip", "lock", "mount", "play", "previous", "next", or
    // "dismiss" with the notification `note`) on the reachable phone with id `id`: "" once asked,
    // else why not.
    function act(action, id, note) {
        const device = phones.find(d => d.id === id) ?? null;
        if (device === null) {
            return "no reachable phone has that id";
        }
        if (!PhoneLib.allows(device, action, note)) {
            return action === "dismiss" ? "that notification cannot be dismissed" : "that phone does not offer " + action;
        }
        if (actor.running) {
            return "busy with another action";
        }
        last = null;
        actor.command = action === "dismiss" ? [helper, action, id, String(note)] : [helper, action, id];
        actor.running = true;
        return "";
    }

    // act() on the phone `who` names, by id or name, or with "" on the phone the block shows.
    function actOn(action, who, note) {
        const picked = String(who ?? "").trim() === "" ? { "device": phone, "reason": "no phone is reachable" } : PhoneLib.find(phones, who);
        return picked.device ? act(action, picked.device.id, note) : picked.reason;
    }

    // The phone's name, cut short so that the label keeps at least 14 px in the narrowest cell. A
    // bare screen is narrower than its block, and MeterCell shrinks a label to the block, so there
    // the label must fit the screen at its full size.
    TextMetrics {
        id: shortName

        readonly property int least: 14
        readonly property real room: root.width - 2 * root.padding - 1 - (root.bareScreen ? root.spine + root.hang : 0)

        font.family: Theme.displayFamily
        font.hintingPreference: Font.PreferFullHinting
        font.pixelSize: Math.min(21, Math.round(Theme.geometry("h") * 0.75))
        text: String(root.phone?.name || Theme.label("phone", "PHONE")).toUpperCase()
        elide: Text.ElideRight
        elideWidth: Math.max(font.pixelSize, room * (root.bareScreen ? 1 : font.pixelSize / least) - tail.advanceWidth)
    }

    TextMetrics {
        id: tail

        font: shortName.font
        text: (" 100%" + root.mark).toUpperCase()
    }

    name: shortName.elidedText
    reading: PhoneLib.reading(phone, mark) + (tally ? " " + tally : "")
    level: PhoneLib.level(phone)
    rising: false
    warnAt: PhoneLib.alarmed(phone) ? 20 : NaN
    critAt: PhoneLib.alarmed(phone) ? 10 : NaN
    baseFill: calm
    available: finder.has("kdeconnect-cli")
    quiet: phone === null
    hoverable: true
    onClicked: PopupState.toggle("phone")
    Component.onCompleted: PopupState.register("phone", root)

    ProgramCheck {
        id: finder

        programs: ["kdeconnect-cli"]
        Component.onCompleted: check()
    }

    // Asks while the block is on screen, or out only for being quiet (it must come back at once),
    // and a sixth as often otherwise, as the agents block does.
    Timer {
        interval: 1000 * root.seconds * (root.visible || root.parent?.hushed === true ? 1 : 6)
        running: root.available
        repeat: true
        triggeredOnStart: true
        onTriggered: root.refresh()
    }

    Process {
        id: poll

        onRunningChanged: {
            if (!running && root.owed) {
                root.owed = false;
                owing.restart();
            }
        }
        stdout: StdioCollector {
            onStreamFinished: {
                let answer = null;
                try {
                    answer = JSON.parse(text);
                } catch (e) {
                }
                const kept = PhoneLib.settle(root.told, answer, root.misses);
                root.told = kept.told;
                root.misses = kept.misses;
            }
        }
    }

    Process {
        id: actor

        stdout: StdioCollector {
            onStreamFinished: {
                let answer = null;
                try {
                    answer = JSON.parse(text);
                } catch (e) {
                }
                const asked = actor.command;
                root.last = answer !== null && typeof answer === "object" ? answer
                    : { "action": asked[1] ?? "", "id": asked[2] ?? "", "done": false, "error": "no answer" };
                if (root.last.action === "mount" && root.last.done === true && PhoneLib.fileUrl(root.last.path) !== "") {
                    Qt.openUrlExternally(PhoneLib.fileUrl(root.last.path));
                }
                forget.restart();
                root.refresh();
                soon.restart();
                later.restart();
            }
        }
    }

    // What an action did shows in the phone's own report a moment after the action is answered:
    // a player that was told to pause still says it plays. So two more looks follow the one at once.
    Timer {
        id: soon

        interval: 1200
        onTriggered: root.refresh()
    }

    Timer {
        id: later

        interval: 3500
        onTriggered: root.refresh()
    }

    // Asks the look that was owed, once the one under way has ended.
    Timer {
        id: owing

        interval: 0
        onTriggered: root.refresh()
    }

    Timer {
        id: forget

        interval: 6000
        onTriggered: root.last = null
    }
}
