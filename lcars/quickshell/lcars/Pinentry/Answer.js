.pragma library

// The rules of the pinentry card, apart from its drawing: what a request asks, which buttons it
// has, where the keys start, and the lines the card sends back to bin/lcars-pinentry.

// A request from its JSON line, with every field present and of its type; null for a line that is
// not one. `kind` is "pin", "confirm", or "message".
function parse(line) {
    let raw;
    try {
        raw = JSON.parse(line);
    } catch (e) {
        return null;
    }
    if (!raw || typeof raw !== "object" || ["pin", "confirm", "message"].indexOf(raw.kind) < 0) {
        return null;
    }
    const text = name => typeof raw[name] === "string" ? raw[name] : "";
    return {
        kind: raw.kind,
        title: text("title"),
        description: text("description"),
        prompt: text("prompt"),
        error: text("error"),
        ok: text("ok"),
        cancel: text("cancel"),
        notok: text("notok"),
        repeat: raw.kind === "pin" ? text("repeat") : "",
        repeatError: text("repeatError"),
        focus: text("focus"),
        owner: text("owner")
    };
}

// The buttons of a request, left to right, each {role, text}: role is "ok", "notok", or "cancel".
// `words` gives the theme's word for a role the request left without a text.
function buttons(request, words) {
    const list = [];
    if (request.kind !== "message") {
        list.push({ role: "cancel", text: request.cancel || words("cancel") });
    }
    if (request.kind === "confirm" && request.notok) {
        list.push({ role: "notok", text: request.notok });
    }
    list.push({ role: "ok", text: request.ok || words("ok") });
    return list;
}

// What has the keys first: "field" for a passphrase, else the role of a button. A confirmation
// starts on Cancel unless it asks for OK (--focus=ok), as the stock pinentry programs do.
function firstFocus(request) {
    if (request.kind === "pin") {
        return "field";
    }
    if (request.kind === "message") {
        return "ok";
    }
    return request.focus === "ok" ? "ok" : "cancel";
}

// What Enter does in a passphrase field: "next" to move to the repeat field, else "accept".
function enter(inRepeat, hasRepeat, repeatEmpty) {
    return !inRepeat && hasRepeat && repeatEmpty ? "next" : "accept";
}

// The line that accepts a passphrase request with `first` and, where it asks for a repeat,
// `second`: "" while the two differ, which the card shows as a mismatch, else pinLine(first).
function accept(request, first, second) {
    if (request.repeat !== "" && first !== second) {
        return "";
    }
    return pinLine(first) || roleLine("cancel");
}

// The line that answers a passphrase request, or "" when the passphrase cannot be encoded (a lone
// surrogate), which the card treats as a cancel.
function pinLine(pin) {
    try {
        return "PIN " + encodeURIComponent(pin);
    } catch (e) {
        return "";
    }
}

// The line that answers with a button's role.
function roleLine(role) {
    return ({ "ok": "OK", "notok": "NOTOK", "cancel": "CANCEL" })[role] || "CANCEL";
}

// How many dots a field of `room` dots shows for `length` characters: all of them while they fit,
// else a full row.
function dots(length, room) {
    return Math.max(0, Math.min(length, room));
}
