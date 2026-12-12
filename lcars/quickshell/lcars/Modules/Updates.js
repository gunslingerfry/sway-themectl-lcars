.pragma library

// The rules of the updates block and its card, from what bin/lcars-updates printed. Plain
// JavaScript that touches no QML type, so tests/test_lcars_updates.py can run it with node.

// The minutes between looks: the token's, 60 without one, never under 15.
function interval(value) {
    const minutes = Math.floor(Number(value));
    return isFinite(minutes) && minutes > 0 ? Math.max(15, minutes) : 60;
}

// The helper's command line: get, or with `force` check, and the token's command when there is one.
function args(helper, minutes, check, force) {
    const own = String(check ?? "").trim();
    return [helper, "--interval", String(interval(minutes))].concat(own !== "" ? ["--check", own] : []).concat([force ? "check" : "get"]);
}

// What the block shows of `told`: `known` once a look has succeeded, else `count` means nothing.
function summary(told) {
    const ok = told !== null && typeof told === "object";
    const count = ok ? told.count : null;
    const known = typeof count === "number" && isFinite(count) && count >= 0;
    return {
        "known": known,
        "count": known ? Math.floor(count) : 0,
        "security": known ? Math.max(0, Math.floor(Number(told.security) || 0)) : 0,
        "stale": ok && told.stale === true,
        "checked": ok ? Math.max(0, Number(told.checked) || 0) : 0
    };
}

// Milliseconds until the block should ask again: a few seconds after the helper's `due`, at least
// a minute, and at most the interval. `now` in milliseconds since the epoch.
function wait(told, minutes, now) {
    const most = 60000 * interval(minutes);
    const due = told !== null && typeof told === "object" ? Number(told.due) : NaN;
    if (!isFinite(due) || due <= 0) {
        return most;
    }
    return Math.max(60000, Math.min(most, due * 1000 - now + 5000));
}

// How long ago `seconds` (since the epoch) was, in words: JUST NOW, 12 MIN AGO, 3 H AGO, 2 D AGO,
// or NEVER for 0. `now` in milliseconds since the epoch.
function ago(seconds, now) {
    if (!(Number(seconds) > 0)) {
        return "NEVER";
    }
    const minutes = Math.max(0, Math.floor((now / 1000 - Number(seconds)) / 60));
    if (minutes < 1) {
        return "JUST NOW";
    }
    if (minutes < 60) {
        return minutes + " MIN AGO";
    }
    const hours = Math.floor(minutes / 60);
    return hours < 48 ? hours + " H AGO" : Math.floor(hours / 24) + " D AGO";
}

// The card's lines, each with a `key` that stays from one answer to the next: the security fixes
// { update } under a heading { heading: "security", count }, then the others under one of their
// own, { heading: "other", count }, which is left out when no security fix waits. At most `limit`
// updates in all, and then { more: N } for the rest.
function cardLines(told, limit) {
    const all = told !== null && typeof told === "object" && Array.isArray(told.updates) ? told.updates : [];
    const updates = all.filter(u => u !== null && typeof u === "object" && String(u.name ?? "") !== "");
    const groups = [
        ["security", updates.filter(u => String(u.severity ?? "") !== "")],
        ["other", updates.filter(u => String(u.severity ?? "") === "")]
    ];
    const room = Math.max(1, Math.floor(Number(limit) || 1));
    const out = [];
    let shown = 0;
    for (const [name, members] of groups) {
        if (members.length === 0 || shown >= room) {
            continue;
        }
        if (name === "security" || groups[0][1].length > 0) {
            out.push({ "key": "heading:" + name, "heading": name, "count": members.length });
        }
        for (const update of members) {
            if (shown >= room) {
                break;
            }
            out.push({ "key": "update:" + (update.source ?? "") + ":" + update.name, "update": update });
            shown++;
        }
    }
    if (updates.length > shown) {
        out.push({ "key": "more", "more": updates.length - shown });
    }
    return out;
}

// The command that opens the terminal for an upgrade: the `terminal.float` token's command, as
// sway's $term-float runs it, with the helper's upgrade and `command` after its own words.
function terminal(token, helper, command) {
    const opener = String(token ?? "").trim() || "foot";
    return ["sh", "-c", "exec " + opener + " \"$@\"", "sh", helper, "upgrade", String(command)];
}
