.pragma library

// The windows block's rules: which windows it shows, in what order, how they group, which window a
// click on a group goes to, and the words it shows. Plain JavaScript that touches no QML type, so
// tests/test_windows.py can run it with node.
// A window is { appId, screens }, its application's id and the names of the screens it is on, in
// the order the compositor announced the windows; a position is an index into that list.

// The `windows.scope` token: "screen" for only the windows on the block's own screen, else "all".
function scope(value) {
    return value === "screen" ? "screen" : "all";
}

// The icons the block shows, in order: [{ appId, members }], `members` the positions of the
// windows behind each icon. Windows keep the compositor's order. Grouped, the windows of one
// application share the icon of the first of them; a window without an app id stays on its own.
// With scope "screen", only windows on the screen called `screenName`.
function arrange(windows, scopeName, screenName, group) {
    const icons = [];
    const byApp = {};
    (Array.isArray(windows) ? windows : []).forEach((win, position) => {
        const appId = win && typeof win.appId === "string" ? win.appId : "";
        const screens = win && Array.isArray(win.screens) ? win.screens : [];
        if (scopeName === "screen" && screens.indexOf(screenName) < 0) {
            return;
        }
        if (group && appId !== "" && byApp[appId]) {
            byApp[appId].members.push(position);
            return;
        }
        const icon = { "appId": appId, "members": [position] };
        icons.push(icon);
        if (appId !== "") {
            byApp[appId] = icon;
        }
    });
    return icons;
}

// The member a click on an icon goes to, as an index into `active`, which says of each member
// whether it is the active window: the one after the active member, round to the first, or the
// first while none is active. -1 for an icon with no members.
function pick(active) {
    const count = Array.isArray(active) ? active.length : 0;
    if (count === 0) {
        return -1;
    }
    const current = active.indexOf(true);
    return current < 0 ? 0 : (current + 1) % count;
}

// An application's name: its desktop entry's, else the last part of a reverse-DNS app id
// ("org.example.Editor" is "Editor"), else the app id itself.
function appName(appId, entryName) {
    const named = typeof entryName === "string" ? entryName.trim() : "";
    if (named !== "") {
        return named;
    }
    const id = typeof appId === "string" ? appId.trim() : "";
    return /^[A-Za-z][\w-]*(\.[A-Za-z][\w-]*){2,}$/.test(id) ? id.slice(id.lastIndexOf(".") + 1) : id;
}

// The letter on the mark of an application without an icon: the first letter (one with capitals)
// or digit of its name, in capitals, else its first character, else "?".
function initial(name) {
    const text = typeof name === "string" ? name.trim() : "";
    const found = text.split("").find(c => /[0-9]/.test(c) || c.toLowerCase() !== c.toUpperCase());
    return (found || text.charAt(0) || "?").toUpperCase();
}

// What the block's label says: the title of the window under the pointer (its application's name
// when it has no title), else the active window's application, else `fallback`.
// `hovered` is { title, name } or null; `active` is a name, "" for none.
function caption(hovered, active, fallback) {
    if (hovered) {
        return String(hovered.title || "").trim() || String(hovered.name || "") || fallback;
    }
    return active || fallback;
}

// Every window as the IPC target's list() prints it: JSON [{ position, appId, title, active }],
// numbered from 1 in the compositor's order. `windows` is [{ appId, title, active }].
function listing(windows) {
    return JSON.stringify((Array.isArray(windows) ? windows : []).map((win, index) => ({
        "position": index + 1,
        "appId": String(win.appId || ""),
        "title": String(win.title || ""),
        "active": win.active === true
    })));
}

// Why `position` names none of `count` windows, or "" when it names one; positions count from 1.
function refusal(position, count) {
    if (typeof position !== "number" || !isFinite(position) || Math.floor(position) !== position) {
        return "not a position";
    }
    if (count === 0) {
        return "no windows";
    }
    return position < 1 || position > count ? "positions run from 1 to " + count : "";
}
