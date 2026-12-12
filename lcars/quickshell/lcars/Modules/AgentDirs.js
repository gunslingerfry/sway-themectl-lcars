.pragma library

// What the agents block and its card call a Claude Code configuration directory. Plain
// JavaScript that touches no QML type, so tests/test_agent_dirs.py can run it with node. A
// directory is written as bin/lcars-agents writes an item's `dir`: a full path, or one from ~.

// The directory as bin/lcars-agents writes it: the home directory as ~, no doubled or trailing
// slash, no "." part. "" for anything that is not a path.
function tidy(dir, home) {
    let out = typeof dir === "string" ? dir.trim() : "";
    if (!out.startsWith("/") && !out.startsWith("~")) {
        return "";
    }
    out = out.replace(/\/+/g, "/").replace(/(\/\.)+(?=\/|$)/g, "");
    out = out.length > 1 ? out.replace(/\/$/, "") : out;
    const own = typeof home === "string" ? home.replace(/\/+$/, "") : "";
    if (own !== "" && (out === own || out.startsWith(own + "/"))) {
        out = "~" + out.slice(own.length);
    }
    return out;
}

// The rule's name for a directory: its last part, less a leading dot, and less a leading
// "claude-" when something remains after it. The home directory itself, the root, and a path
// that leaves no name keep the path.
function ruleName(dir) {
    const path = String(dir ?? "");
    const parts = path.replace(/\/+$/, "").split("/");
    let name = parts.length > 1 ? parts[parts.length - 1] : "";
    name = name.replace(/^\./, "");
    if (name.startsWith("claude-") && name.length > "claude-".length) {
        name = name.slice("claude-".length);
    }
    return name === "" || name === "." ? path : name;
}

// The directories whose names are weighed against each other: those bin/lcars-agents says it
// asked (`dirs_asked` on every session), so a name does not change as sessions come and go;
// else the directories of the sessions.
function asked(sessions) {
    const list = Array.isArray(sessions) ? sessions : [];
    if (list.length > 0 && Array.isArray(list[0].dirs_asked)) {
        return list[0].dirs_asked;
    }
    return list.map(session => session.dir);
}

// What each directory is called, by its tidy() form: the name `chosen` gives it (a map from
// directory to name, its keys written either way), else ruleName(). Two or more directories
// that would get the same name all keep their paths.
function names(dirs, chosen, home) {
    const given = {};
    if (chosen !== null && typeof chosen === "object" && !Array.isArray(chosen)) {
        for (const key of Object.keys(chosen)) {
            const dir = tidy(key, home);
            const name = typeof chosen[key] === "string" ? chosen[key].trim() : "";
            if (dir !== "" && name !== "") {
                given[dir] = name;
            }
        }
    }
    const named = {};
    for (const each of Array.isArray(dirs) ? dirs : []) {
        const dir = tidy(each, home);
        if (dir !== "") {
            named[dir] = given[dir] ?? ruleName(dir);
        }
    }
    const count = {};
    for (const dir of Object.keys(named)) {
        count[named[dir]] = (count[named[dir]] ?? 0) + 1;
    }
    for (const dir of Object.keys(named)) {
        if (count[named[dir]] > 1) {
            named[dir] = dir;
        }
    }
    return named;
}
