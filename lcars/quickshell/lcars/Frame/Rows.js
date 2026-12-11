.pragma library

// The sidebar layout's notation, and how a column of rows fits. Plain JavaScript that touches no
// QML type, so tests/test_rows.py can run it with node.
//
// An item of a layout's list is one block, "name" with its marks: a leading "-" hides it but keeps
// its place, a trailing "?" lets the height fit drop it, and ":arg" passes an argument. Or it is a
// row of blocks side by side: a list of such names, or the same names joined by "+" in one string.
// Each member of a row keeps its own marks. A row of one block is that block.
// A trailing "~", before or after a "?", hides the block while it is quiet (Frame/SideStack.qml).
// An entry is an item parsed: { "members": [{ name, hidden, optional, hush, arg }] }, one member for a
// plain block; `hush` is the "~".

function parseMember(text) {
    let s = String(text).trim();
    const hidden = s.startsWith("-");
    if (hidden) {
        s = s.slice(1);
    }
    let optional = false;
    let hush = false;
    for (let i = 0; i < 2; i++) {        // "?" and "~", each at most once, in either order
        if (!optional && s.endsWith("?")) {
            optional = true;
            s = s.slice(0, -1);
        } else if (!hush && s.endsWith("~")) {
            hush = true;
            s = s.slice(0, -1);
        }
    }
    const colon = s.indexOf(":");
    return {
        "name": colon < 0 ? s : s.slice(0, colon),
        "hidden": hidden,
        "optional": optional,
        "hush": hush,
        "arg": colon < 0 ? "" : s.slice(colon + 1)
    };
}

// A member as text, its marks in one order: "-name:arg~?".
function formatMember(member) {
    return (member.hidden ? "-" : "") + member.name + (member.arg ? ":" + member.arg : "") + (member.hush ? "~" : "") + (member.optional ? "?" : "");
}

// An item of the list as an entry. Empty names are dropped, so "a++b" is the row a, b.
function parse(item) {
    const texts = Array.isArray(item) ? item : [item];
    const members = [];
    texts.forEach(text => String(text).split("+").forEach(part => {
        if (part.trim() !== "") {
            members.push(parseMember(part));
        }
    }));
    return { "members": members };
}

// An entry as one string, its members joined by "+": the form `slots get` prints.
function format(entry) {
    return entry.members.map(formatMember).join("+");
}

// An entry as modules.json holds it: a string for a block, a list for a row.
function item(entry) {
    return entry.members.length === 1 ? formatMember(entry.members[0]) : entry.members.map(formatMember);
}

// A layout's list as entries, without the items that name no block.
function entries(list) {
    return list.map(parse).filter(entry => entry.members.length > 0);
}

// Flips the hidden mark of one block in `list`, which may be a member of a row. `name` may carry
// its argument, as in "readout:load"; without one it names the first block of that name, in
// reading order. Returns { list, error }: the new list in modules.json's form and "", or the list
// unchanged and "missing" (no such block) or "row" (`name` is a row, not one block).
function toggle(list, name) {
    const wanted = parse(name).members;
    if (wanted.length !== 1) {
        return { "list": list, "error": wanted.length === 0 ? "missing" : "row" };
    }
    const parsed = entries(list);
    for (const entry of parsed) {
        const hit = entry.members.find(member => member.name === wanted[0].name && (wanted[0].arg === "" || member.arg === wanted[0].arg));
        if (hit) {
            hit.hidden = !hit.hidden;
            return { "list": parsed.map(item), "error": "" };
        }
    }
    return { "list": list, "error": "missing" };
}

// A list from comma-separated items, where a row is written a+b. Returns { list, error }: the list
// in modules.json's form and "", or [] and "empty list".
function order(text) {
    const parsed = entries(String(text).split(","));
    return parsed.length > 0 ? { "list": parsed.map(item), "error": "" } : { "list": [], "error": "empty list" };
}

// Where each member of a row goes across `total` pixels: [{ x, width }], one per entry of `shown`.
// The shown members share the width equally, `grout` apart, in whole pixels, the last taking what
// is left. A member not shown takes no share: it lies unseen across the whole width, as a block
// the fit drops keeps its width.
function split(total, grout, shown) {
    const count = shown.filter(on => on).length;
    const each = count > 0 ? Math.floor((total - (count - 1) * grout) / count) : 0;
    let x = 0;
    let placed = 0;
    return shown.map(on => {
        if (!on) {
            return { "x": 0, "width": total };
        }
        placed++;
        const span = { "x": x, "width": placed === count ? total - x : each };
        x += each + grout;
        return span;
    });
}

// Which rows of a column fit in `height`. Each row is { members: [{ need, hidden, optional,
// present, fills }] }; a row of one is a plain block. A row is one unit: it shows the members that
// are neither hidden nor absent, needs its tallest, may be dropped only when each member not hidden
// is optional, and fills when a shown member fills. Mandatory rows come first, then optional ones in
// order while they fit beside `reserve` for each mandatory filling row. An optional filling row
// reserves nothing, takes the height left, and goes when that is under `least`.
// Returns { shown, slotOf, needs, used, reserve }: per row whether it shows, per member its index
// among the shown members of the column (for the colour rotation, -1 when off), per row its need,
// and the height taken by the rows that do not fill, a grout each included.
function fit(rows, height, grout, reserve, least) {
    const units = rows.map(row => {
        const kept = row.members.filter(member => !member.hidden);
        const shown = kept.filter(member => member.present);
        return {
            "on": shown.length > 0,
            "fills": shown.some(member => member.fills),
            "optional": kept.every(member => member.optional),
            "reserves": kept.some(member => member.fills),
            "need": shown.reduce((most, member) => Math.max(most, member.need), 0)
        };
    });
    let reserved = 0;
    units.forEach(unit => {
        if (unit.reserves && !unit.optional) {
            reserved += reserve;
        }
    });
    let used = 0;
    const flags = units.map(unit => {
        if (!unit.on) {
            return false;
        }
        if (unit.fills) {
            return true;
        }
        if (!unit.optional) {
            used += unit.need + grout;
            return true;
        }
        return null;
    });
    units.forEach((unit, i) => {
        if (flags[i] === null) {
            flags[i] = used + unit.need + grout + reserved <= height;
            if (flags[i]) {
                used += unit.need + grout;
            }
        }
    });
    units.forEach((unit, i) => {
        if (flags[i] === true && unit.optional && unit.fills) {
            flags[i] = height - used - grout >= least;
        }
    });
    let index = 0;
    return {
        "shown": flags,
        "slotOf": rows.map((row, i) => row.members.map(member => flags[i] && !member.hidden && member.present ? index++ : -1)),
        "needs": units.map(unit => unit.need),
        "used": used,
        "reserve": reserved
    };
}

// How long a block marked "~" must have been quiet before it is hidden, in ms, from the
// `quiet.after` token in seconds: 5 s when the token is missing or not a number of 0 or more.
function quietAfter(seconds) {
    const value = typeof seconds === "number" ? seconds : typeof seconds === "string" && seconds.trim() !== "" ? Number(seconds) : NaN;
    return isFinite(value) && value >= 0 ? Math.round(value * 1000) : 5000;
}

// The item a card opened from `item` stands clear of: the sidebar row that holds it, which spans
// the sidebar's width, or `item` itself outside a sidebar.
function span(item) {
    for (let at = item; at; at = at.parent) {
        if (at.sidebarRow === true) {
            return at;
        }
    }
    return item;
}
