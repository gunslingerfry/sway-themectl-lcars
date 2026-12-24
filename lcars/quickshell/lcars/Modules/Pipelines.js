.pragma library

// The rules of the pipelines block, from what bin/lcars-pipelines printed. Plain JavaScript that
// touches no QML type, so tests/test_lcars_pipelines.py can run it with node.

const UNDER_WAY = ["created", "waiting_for_resource", "preparing", "waiting_for_callback", "pending", "running", "canceling"];
const ENDED_WORD = { "success": "passed", "failed": "failed", "canceled": "canceled", "skipped": "skipped" };

// Sends one notification, from $1 at urgency $2 with summary $4 and body $5, kept until dismissed
// when $3 is "0", and asks for no sound. notify-send waits for its default action, for a day at
// most; when that is taken, $6, unless empty, is opened.
const NOTICE = 'command -v notify-send >/dev/null || exit 0; w=; command -v timeout >/dev/null && w="timeout 86400"; '
    + 'picked=$($w notify-send -a "$1" -u "$2" ${3:+-t "$3"} -h boolean:suppress-sound:true -A default=Open "$4" "$5" 2>/dev/null) || exit 0; '
    + '[ "$picked" = default ] && [ -n "$6" ] && command -v xdg-open >/dev/null && exec xdg-open "$6"; exit 0';

// Whether a pipeline with GitLab's `status` is under way.
function underWay(status) {
    return UNDER_WAY.indexOf(String(status)) >= 0;
}

// Whether the frame may open `url`: web addresses only.
function openable(url) {
    return /^https?:\/\/[^\s]+$/i.test(String(url));
}

// The helper's answer, or null for anything that is not one.
function answer(told) {
    return told !== null && typeof told === "object" && typeof told.state === "string" ? told : null;
}

// What the frame shows for the helper's last answer `told`: `kept`, the last answer that was "ok"
// (taken at `keptAt`, seconds since the epoch), marked as no answer and with `kept_at`, while
// GitLab gives none; else `told`.
function shown(told, kept, keptAt) {
    const t = answer(told);
    if (t !== null && t.state === "no_answer" && answer(kept) !== null) {
        return Object.assign({}, kept, { "state": "no_answer", "error": t.error, "ended": [], "kept_at": keptAt });
    }
    return told;
}

// What the block shows: { state, running, failed, alert, quiet }. `state` is the helper's, or ""
// before its first answer. `alert` while a newest pipeline has failed, by a fresh answer only.
// Quiet while nothing runs and nothing has failed, unless signed out.
function summary(told) {
    const t = answer(told);
    const running = t ? Math.max(0, Math.floor(Number(t.running) || 0)) : 0;
    const failed = t ? Math.max(0, Math.floor(Number(t.failed) || 0)) : 0;
    const state = t ? t.state : "";
    return { "state": state, "running": running, "failed": failed, "alert": state === "ok" && failed > 0,
             "quiet": state !== "signed_out" && running === 0 && failed === 0 };
}

// The rows of an answer, each with a `key` for a model; [] for anything else.
function rows(told) {
    const t = answer(told);
    const all = t && Array.isArray(t.rows) ? t.rows : [];
    return all.filter(r => r !== null && typeof r === "object").map((r, i) => Object.assign({}, r, { "key": String(r.id || "row" + i) }));
}

// The last part of a project's path.
function shortProject(path) {
    const parts = String(path || "").split("/");
    return parts[parts.length - 1] || "--";
}

// Seconds a pipeline ran, at `now` (seconds since the epoch) for one under way; null when unknown.
// One neither under way nor finished, as one that waits for a person, has GitLab's duration or none.
function took(row, now) {
    if (row.finished !== null && row.finished !== undefined) {
        if (typeof row.duration === "number") {
            return Math.max(0, row.duration);
        }
        return typeof row.started === "number" ? Math.max(0, row.finished - row.started) : null;
    }
    if (!underWay(row.status)) {
        return typeof row.duration === "number" ? Math.max(0, row.duration) : null;
    }
    return typeof row.started === "number" ? Math.max(0, now - row.started) : null;
}

// The time `at` (seconds since the epoch) on the local clock: 14:05 on the day of `now`, else
// 2026-12-10 14:05; "" for none.
function clock(at, now) {
    if (typeof at !== "number" || !isFinite(at) || at <= 0) {
        return "";
    }
    const when = new Date(at * 1000);
    const today = new Date(now * 1000);
    const two = n => (n < 10 ? "0" : "") + n;
    const time = two(when.getHours()) + ":" + two(when.getMinutes());
    return when.toDateString() === today.toDateString() ? time
        : when.getFullYear() + "-" + two(when.getMonth() + 1) + "-" + two(when.getDate()) + " " + time;
}

// A length of time as the card shows it: 45S, 7M, 1H 05M, 2D 03H; "" for null.
function lasted(seconds) {
    if (seconds === null || seconds === undefined || !isFinite(seconds)) {
        return "";
    }
    const s = Math.max(0, Math.floor(seconds));
    const minutes = Math.floor(s / 60);
    const hours = Math.floor(minutes / 60);
    const two = n => (n < 10 ? "0" : "") + n;
    if (hours >= 24) {
        return Math.floor(hours / 24) + "D " + two(hours % 24) + "H";
    }
    if (hours > 0) {
        return hours + "H " + two(minutes % 60) + "M";
    }
    return minutes > 0 ? minutes + "M" : s + "S";
}

// A length of time in words, for a notification: 45 s, 7 min, 1 h 5 min.
function spoken(seconds) {
    const s = Math.max(0, Math.round(Number(seconds) || 0));
    if (s < 60) {
        return s + " s";
    }
    const minutes = Math.round(s / 60);
    return minutes < 60 ? minutes + " min" : Math.floor(minutes / 60) + " h" + (minutes % 60 > 0 ? " " + minutes % 60 + " min" : "");
}

// The colour role of a status's mark.
function tone(status) {
    if (status === "success") {
        return "ok";
    }
    if (status === "failed") {
        return "urgent";
    }
    if (status === "running" || status === "canceling") {
        return "link";
    }
    if (underWay(status)) {
        return "warning";
    }
    return status === "manual" || status === "scheduled" ? "frame_tertiary" : "inactive";
}

// A status as the card writes it: GitLab's word, spaced.
function word(status) {
    return String(status || "--").replace(/_/g, " ");
}

// The second line of a pipeline on the card, from the stage, its place, and the job the helper
// told: "stage 3 of 5: test, job unit-tests", and for one that failed "failed in stage 2 of 4:
// build, job compile-arm". "" when the helper told no stage.
function stageLine(row) {
    const name = row !== null && typeof row === "object" && typeof row.stage === "string" ? row.stage : "";
    if (name === "") {
        return "";
    }
    const at = Math.floor(Number(row.stage_at));
    const of = Math.floor(Number(row.stages));
    // Without a count that can be trusted, the place alone; without a place, the name alone.
    const place = !(isFinite(at) && at >= 1) ? "stage: " : isFinite(of) && of >= at ? "stage " + at + " of " + of + ": " : "stage " + at + ": ";
    const job = typeof row.job === "string" && row.job !== "" ? ", job " + row.job : "";
    return (row.status === "failed" ? "failed in " : "") + place + name + job;
}

// The line under a failed pipeline that says how other people's pipelines of its project fared:
// "others: 4 of their last 10 here failed". "" when the helper told none.
function othersLine(row) {
    const o = row !== null && typeof row === "object" ? row.others : null;
    if (o === null || typeof o !== "object") {
        return "";
    }
    const failed = Math.floor(Number(o.failed));
    const of = Math.floor(Number(o.of));
    if (!isFinite(failed) || !isFinite(of) || of < 1 || failed < 0 || failed > of) {
        return "";
    }
    return "others: " + failed + " of their last " + of + " here failed";
}

// The block's small lines: the failed pipelines that are newest of their kind, then those under
// way, each its project's last part and its ref; with more than `room`, the first room - 1 and
// "+N" for the rest. None but from a fresh answer.
function lines(told, room) {
    const t = answer(told);
    const all = t !== null && t.state === "ok" ? rows(told) : [];
    const picked = all.filter(r => r.newest === true && r.status === "failed").concat(all.filter(r => underWay(r.status)));
    const out = picked.map(r => shortProject(r.project) + " " + (r.ref || ""));
    const most = Math.max(1, Math.floor(room));
    return out.length <= most ? out : out.slice(0, most - 1).concat(["+" + (out.length - most + 1)]);
}

// The notification for a pipeline that has ended: { summary, body, critical }. Its project and
// ref as the summary; "passed after 7 min" and the like as the body. A failure is critical, so
// that it stays until dismissed.
function notice(row) {
    const ran = took(row, typeof row.finished === "number" ? row.finished : 0);
    const what = ENDED_WORD[row.status] || word(row.status);
    return {
        "summary": String(row.project || "") + (row.ref ? " · " + row.ref : ""),
        "body": ran === null ? what : what + " after " + spoken(ran),
        "critical": row.status === "failed"
    };
}

// The command that sends notice(row) with the name `app`, for Quickshell.execDetached.
function noticeCommand(row, app) {
    const n = notice(row);
    return ["sh", "-c", NOTICE, "sh", String(app), n.critical ? "critical" : "normal", n.critical ? "0" : "",
            n.summary, n.body, openable(row.url) ? String(row.url) : ""];
}

// Seconds between looks: the `pipelines.interval` token, at least 30; without it 60 while
// anything runs and 300 otherwise.
function interval(token, running) {
    const n = Number(token);
    if (token !== null && token !== undefined && token !== "" && isFinite(n)) {
        return Math.max(30, Math.floor(n));
    }
    return running > 0 ? 60 : 300;
}

// How old, in seconds, the last ask must be before the pointer brings on another, from the `hover`
// token: 15 without it, at least 5 and at most a day, and 0, which is never, for `false`, 0, or less.
function hover(token) {
    if (token === false) {
        return 0;
    }
    const n = typeof token === "number" || typeof token === "string" && token.trim() !== "" ? Number(token) : NaN;
    if (!isFinite(n)) {
        return 15;
    }
    return n <= 0 ? 0 : Math.min(86400, Math.max(5, Math.floor(n)));
}

// The helper's arguments for the `pipelines` token, `config`.
function args(config) {
    const c = config !== null && typeof config === "object" ? config : {};
    const out = ["--program", typeof c.program === "string" && c.program.trim() !== "" ? c.program.trim() : "glab"];
    if (typeof c.host === "string" && c.host.trim() !== "") {
        out.push("--host", c.host.trim());
    }
    (Array.isArray(c.projects) ? c.projects : []).map(String).filter(p => p.trim() !== "").forEach(p => out.push("--project", p.trim()));
    const n = Math.floor(Number(c.rows));
    out.push("--rows", String(isFinite(n) && n >= 1 ? Math.min(20, n) : 3));
    out.push("--scope", c.scope === "all" ? "all" : "mine");
    return out;
}
