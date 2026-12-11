.pragma library

// Going to a Claude Code session's window: which session the agents IPC target's `focus` names,
// and what sway is told. Plain JavaScript that touches no QML type, so tests/test_agent_window.py
// can run it with node. A session is an item of bin/lcars-agents' list; `window` is the sway
// container id it found for the session, 0 when it found none.

// The session `who` names: { session, reason }, reason "" when exactly one is found, else why
// none is. `who` is a session's name (its case need not match when nothing matches exactly) or,
// written in digits, its pid.
function pick(sessions, who) {
    const list = Array.isArray(sessions) ? sessions : [];
    const asked = String(who ?? "").trim();
    if (asked === "") {
        return { "session": null, "reason": "name a session or a pid" };
    }
    let found = /^[0-9]+$/.test(asked) ? list.filter(s => s && s.pid === Number(asked)) : [];
    if (found.length === 0) {
        found = list.filter(s => s && s.name === asked);
    }
    if (found.length === 0) {
        found = list.filter(s => s && typeof s.name === "string" && s.name.toLowerCase() === asked.toLowerCase());
    }
    if (found.length === 0) {
        return { "session": null, "reason": "no session '" + asked + "'" };
    }
    if (found.length > 1) {
        return { "session": null, "reason": found.length + " sessions are named '" + asked + "'; give a pid" };
    }
    return { "session": found[0], "reason": "" };
}

// The sway command that focuses the session's window, or "" when no window is known for it.
function focusCommand(session) {
    const con = session ? session.window : 0;
    return Number.isInteger(con) && con > 0 ? "[con_id=" + con + "] focus" : "";
}
