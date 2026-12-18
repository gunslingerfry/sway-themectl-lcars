pragma Singleton

import Quickshell
import Quickshell.Io
import QtQuick
import "Popups"
import "Modules/Pipelines.js" as PipelinesLib

// GitLab CI pipelines, one answer for the whole frame, from bin/lcars-pipelines with --track. A
// pipelines block asks for it (ask()) at its own pace; asks that come sooner than the interval
// allows after the last one are dropped, so blocks on several screens ask once between them. The
// pointer over a block or its card asks too (look()), once the last ask of any kind is
// `pipelines.hover` seconds old. A
// pipeline the helper saw under way that has since ended is told by one notification (the
// `pipelines.notify` token, default true), whose default action opens its page. While GitLab
// gives no answer the last rows are kept, marked as no answer and with when they were had.
//
// IPC target "pipelines": get(), refresh(), toggle(), open(), close().
Singleton {
    id: root

    readonly property string helper: Quickshell.env("HOME") + "/.config/themes/active/bin/lcars-pipelines"
    readonly property var config: Theme.tokens.pipelines ?? {}
    property var told: null              // the helper's last answer, or null
    property var kept: null              // the last answer that was "ok", for its rows
    property real keptAt: 0              // when `kept` came, in seconds since the epoch
    readonly property var shown: PipelinesLib.shown(told, kept, keptAt)
    readonly property var sum: PipelinesLib.summary(shown)
    readonly property int seconds: PipelinesLib.interval(config.interval, sum.running)
    property real askedAt: 0             // ms since the epoch
    readonly property bool busy: poll.running        // GitLab is being asked now
    readonly property int hoverSeconds: PipelinesLib.hover(config.hover)
    // The helper's arguments, as text: when the token changes them, what was told no longer holds.
    readonly property string asking: JSON.stringify(PipelinesLib.args(config))

    // Asks the helper now, or with `soon` only if the interval has nearly passed since the last ask.
    function ask(soon) {
        if (poll.running || soon && Date.now() - askedAt < 900 * seconds) {
            return;
        }
        askedAt = Date.now();
        poll.command = [helper].concat(PipelinesLib.args(config)).concat(["--track"]);
        poll.running = true;
    }

    // Asks now for the pointer's sake, unless the last ask, whoever made it, is younger than the
    // `hover` token allows. Cheap enough to call every second while the pointer stays.
    function look() {
        if (hoverSeconds > 0 && Date.now() - askedAt >= 1000 * hoverSeconds) {
            ask(false);
        }
    }

    // Takes the helper's answer, and tells of the pipelines that ended.
    function take(text) {
        let answer = null;
        try {
            answer = PipelinesLib.answer(JSON.parse(text));
        } catch (e) {
        }
        if (answer === null) {
            return;
        }
        told = answer;
        if (answer.state === "ok") {
            kept = answer;
            keptAt = Math.floor(Date.now() / 1000);
        }
        if (config.notify !== false && Array.isArray(answer.ended)) {
            answer.ended.forEach(row => Quickshell.execDetached(PipelinesLib.noticeCommand(row, Theme.relabel("Pipelines"))));
        }
    }

    onAskingChanged: {
        told = null;
        kept = null;
        if (PopupState.blocks("pipelines").length > 0) {
            ask(false);
        }
    }

    Process {
        id: poll

        stdout: StdioCollector {
            onStreamFinished: root.take(text)
        }
    }

    IpcHandler {
        target: "pipelines"

        // JSON: the helper's last answer, with the last good rows and their `kept_at` while GitLab gives none; null before the first.
        function get(): string {
            return JSON.stringify(root.shown);
        }

        // Asks again now; "" or why not.
        function refresh(): string {
            if (PopupState.blocks("pipelines").length === 0) {
                return "no pipelines block";
            }
            root.ask(false);
            return "";
        }

        function toggle(): void {
            PopupState.toggle("pipelines");
        }

        function open(): void {
            PopupState.show("pipelines");
        }

        function close(): void {
            PopupState.hide("pipelines");
        }
    }
}
