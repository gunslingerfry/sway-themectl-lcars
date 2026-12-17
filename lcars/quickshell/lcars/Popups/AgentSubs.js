.pragma library

// A Claude Code session's subagents on the agents card: the line that unfolds their list, each
// one's row, and its details. Plain JavaScript that touches no QML type, so
// tests/test_agent_subs.py can run it with node. A subagent is an item of a session's
// `subagents` in bin/lcars-agents' list; lengths of time are left to the card.

// True for a subagent that is no longer taken to be running: done, ended, or quiet.
function finished(sub) {
    return !sub || sub.state !== "running";
}

// The words of the line that unfolds the list: "1 subagent", "6 subagents  ·  2 finished".
function summary(subs) {
    const list = Array.isArray(subs) ? subs : [];
    const over = list.filter(finished).length;
    return list.length + (list.length === 1 ? " subagent" : " subagents") + (over > 0 ? "  ·  " + over + " finished" : "");
}

// The subagents' keys for a list model, in the list's order: each one's id, given once.
function keys(subs) {
    const out = [];
    const seen = {};
    for (const sub of Array.isArray(subs) ? subs : []) {
        const id = String(sub?.id ?? "");
        if (id !== "" && !seen[id]) {
            seen[id] = true;
            out.push(id);
        }
    }
    return out;
}

// The subagents by keys()' key; the first of two with one id.
function byKey(subs) {
    const out = {};
    for (const sub of Array.isArray(subs) ? subs : []) {
        const id = String(sub?.id ?? "");
        if (id !== "" && out[id] === undefined) {
            out[id] = sub;
        }
    }
    return out;
}

// A model's name in short, its family: "sonnet" for "claude-sonnet-4-5-20250929",
// "claude-3-7-sonnet-20250219", "us.anthropic.claude-sonnet-4-5-20250929-v1:0", or "sonnet".
function shortModel(model) {
    const text = String(model ?? "").toLowerCase();
    const family = text.match(/haiku|sonnet|opus/);
    return family ? family[0] : text.replace(/^claude-/, "").split(/[-\[ ]/)[0];
}

// The name a row shows: the words it was started with, else its kind.
function name(sub) {
    return sub?.label || sub?.kind || "subagent";
}

// What a row says of what the subagent is doing: with waits, the call it waits for you to allow;
// the tool it is running; or how it stopped.
function now(sub, waits) {
    if (!sub) {
        return "";
    }
    if (sub.state === "running") {
        return waits && sub.wants ? sub.wants : sub.doing || "running";
    }
    return ({ "done": "done", "ended": "ended without a word", "quiet": "quiet" })[sub.state] ?? sub.state;
}

// An opened row's details, [{ label, text }], each only where there is something to say: the
// words it was started with, as written (the row shows them in capitals, and cut), its kind,
// phase, and model, its tool calls, the call it waits for you to allow (with waits) or the tool
// it is running, and how it ended or its last lines.
function details(sub, waits) {
    if (!sub) {
        return [];
    }
    const tools = (sub.tools || 0) + (sub.tools === 1 ? " tool call" : " tool calls") + (sub.failed > 0 ? ", " + sub.failed + " failed" : "");
    const out = [
        { "label": "About", "text": sub.label || "" },
        { "label": "Kind", "text": sub.kind || "" },
        { "label": "Phase", "text": sub.phase || "" },
        { "label": "Model", "text": sub.model || "" },
        { "label": "Tools", "text": tools },
        { "label": "Wants", "text": sub.state === "running" && waits ? sub.wants || "" : "" },
        { "label": "Now", "text": sub.state === "running" && !(waits && sub.wants) ? sub.doing || "" : "" },
        { "label": "Ended", "text": sub.state === "ended" ? "without a word: interrupted or killed" : "" },
        { "label": "Quiet", "text": sub.state === "quiet" ? "no event for over 30 minutes" : "" },
        { "label": "Last", "text": sub.state === "done" ? sub.last || "" : "" }
    ];
    return out.filter(line => line.text !== "");
}
