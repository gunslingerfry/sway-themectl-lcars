.pragma library

// The notation of the layouts, how a column of rows fits, and how a strip of blocks fits. Plain
// JavaScript that touches no QML type, so tests/test_rows.py can run it with node.
//
// An item of a layout's list is one block, "name" with its marks: a leading "-" hides it but keeps
// its place, a trailing "?" lets the height fit drop it, and ":arg" passes an argument. Or it is a
// row of blocks side by side: a list of such names, or the same names joined by "+" in one string.
// Each member of a row keeps its own marks. A row of one block is that block.
// A trailing "~", before or after a "?", hides the block while it is quiet (Frame/BlockLoader.qml).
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
        const hit = entry.members.find(member => matches(member, wanted[0]));
        if (hit) {
            hit.hidden = !hit.hidden;
            return { "list": parsed.map(item), "error": "" };
        }
    }
    return { "list": list, "error": "missing" };
}

// Whether `member` is the block `wanted` names: the same name, and the same argument unless
// `wanted` has none.
function matches(member, wanted) {
    return member.name === wanted.name && (wanted.arg === "" || member.arg === wanted.arg);
}

// Where the block `name` stands in `list`, as toggle() finds it: { entry, member }, the index of
// its entry among entries(list) and its index in that entry. Null when there is none, or when
// `name` is not one block.
function locate(list, name) {
    const wanted = parse(name).members;
    if (wanted.length !== 1) {
        return null;
    }
    const parsed = entries(list);
    for (let e = 0; e < parsed.length; e++) {
        const m = parsed[e].members.findIndex(member => matches(member, wanted[0]));
        if (m >= 0) {
            return { "entry": e, "member": m };
        }
    }
    return null;
}

// Takes the block at `at` ({ entry, member }, as locate() gives it) out of `lists[from]` and puts
// it, with its marks and its argument, as an entry of its own before entry `place` of
// `lists[to]`, counted as that list stands before the move. A `place` that is not a number of 0 or
// more, or lies past the end, is the end. The others of a row it leaves stay a row. `from` and
// `to` may be the same list. `lists` holds every list the move may change, by name; one it lacks
// is taken as empty.
// A block stands once on a screen: the move takes every other entry of the same block (same()) off
// the strips of the screen it goes to, and, when it leaves a sidebar, off that screen's strips,
// where the sidebar had left them out (strip()). A strip whose screen's sidebar would still list
// the block takes it from no other list.
// Returns { lists, error }: the lists changed, by name, in modules.json's form, `from` and `to`
// always among them, and "", or {} and "missing" when `at` names no block, or "sidebar" when the
// strip `to` refuses it.
function move(lists, from, at, to, place) {
    const source = entries(lists[from] ?? []);
    const entry = at ? source[at.entry] : undefined;
    const member = entry ? entry.members[at.member] : undefined;
    if (!member) {
        return { "lists": {}, "error": "missing" };
    }
    entry.members.splice(at.member, 1);
    const target = from === to ? source : entries(lists[to] ?? []);
    let before = typeof place === "number" && place >= 0 ? Math.min(Math.floor(place), target.length) : target.length;
    if (entry.members.length === 0) {
        source.splice(at.entry, 1);
        if (from === to && at.entry < before) {
            before--;
        }
    }
    const side = stripSide(to);
    if (from !== to && isStrip(to) && side !== "") {
        const kept = side === from ? source : entries(lists[side] ?? []);
        if (kept.some(entry => entry.members.some(other => same(other, member)))) {
            return { "lists": {}, "error": "sidebar" };
        }
    }
    target.splice(before, 0, { "members": [member] });
    const changed = {};
    changed[from] = source;
    changed[to] = target;
    screenStrips(to).concat(isStrip(from) ? [] : screenStrips(from)).forEach(layout => {
        const list = changed[layout] ?? entries(lists[layout] ?? []);
        let dropped = false;
        list.forEach(entry => {
            const members = entry.members.filter(other => other === member || !same(other, member));
            dropped = dropped || members.length < entry.members.length;
            entry.members = members;
        });
        if (dropped || changed[layout]) {
            changed[layout] = list.filter(entry => entry.members.length > 0);
        }
    });
    const out = {};
    Object.keys(changed).forEach(layout => out[layout] = changed[layout].map(item));
    return { "lists": out, "error": "" };
}

// The layouts a modules.json holds after `changes` ({ layout: list }) are written over `lists`,
// what it held: every other key kept, and each strip's list (isStrip()) left out while empty.
function merge(lists, changes) {
    const next = Object.assign({}, lists, changes);
    Object.keys(next).forEach(layout => {
        if (isStrip(layout) && Array.isArray(next[layout]) && next[layout].length === 0) {
            delete next[layout];
        }
    });
    return next;
}

// Each layout's list of `lists` as `slots get` prints it, a row written a+b, but for the strips'
// lists that are empty.
function printed(lists) {
    const out = {};
    Object.keys(lists).forEach(layout => {
        const items = entries(lists[layout]).map(format);
        if (items.length > 0 || !isStrip(layout)) {
            out[layout] = items;
        }
    });
    return out;
}

// The list of `layout` from comma-separated items, where a row is written a+b. Returns { list,
// error }: the list in modules.json's form and "", or [] and "empty list", which a strip's list
// may be, and is then no error.
function order(text, layout) {
    const parsed = entries(String(text).split(","));
    return { "list": parsed.map(item), "error": parsed.length > 0 || isStrip(layout) ? "" : "empty list" };
}

// A key for each row of a host, given as its list of members, that stays the same while the row
// holds the same blocks, whatever their marks: its blocks' names and arguments joined by "+", with
// "#2", "#3", ... for the second and later rows of the same blocks.
function rowKeys(rows) {
    const seen = {};
    return rows.map(members => {
        const key = members.map(member => member.name + (member.arg ? ":" + member.arg : "")).join("+");
        seen[key] = (seen[key] ?? 0) + 1;
        return seen[key] > 1 ? key + "#" + seen[key] : key;
    });
}

// A key for each block of a host's rows, given as their lists of members, per row: the block's
// name and argument, counted as rowKeys() counts, over the blocks in reading order. It stays the
// same while the block stays in the list, whatever row holds it and whatever its marks.
function blockKeys(rows) {
    const keys = rowKeys([].concat(...rows.map(members => members.map(member => [member]))));
    let next = 0;
    return rows.map(members => members.map(() => keys[next++]));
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
    return delayMs(seconds, 5);
}

// A token's delay in seconds as ms: `fallback` seconds when it is missing or not a number of 0 or
// more.
function delayMs(seconds, fallback) {
    const value = typeof seconds === "number" ? seconds : typeof seconds === "string" && seconds.trim() !== "" ? Number(seconds) : NaN;
    return Math.round((isFinite(value) && value >= 0 ? value : fallback) * 1000);
}

// The item a card opened from `item` stands clear of: the sidebar row that holds it, which spans
// the sidebar's width, or the whole form of a strip block that holds it (stripPop()), or `item`
// itself elsewhere.
function span(item) {
    for (let at = item; at; at = at.parent) {
        if (at.sidebarRow === true || stripEdge(at) !== "") {
            return at;
        }
    }
    return item;
}

// The stretch { y, height } of a column that `box` and the boxes of `others` ([{ y, height }])
// standing together with it take up: each no more than `gap` from the stretch so far.
function stretch(box, others, gap) {
    let top = box.y;
    let bottom = box.y + box.height;
    let left = others.slice();
    for (let grown = true; grown;) {
        const near = left.filter(b => b.y <= bottom + gap && b.y + b.height >= top - gap);
        left = left.filter(b => near.indexOf(b) < 0);
        near.forEach(b => {
            top = Math.min(top, b.y);
            bottom = Math.max(bottom, b.y + b.height);
        });
        grown = near.length > 0;
    }
    return { "y": top, "height": bottom - top };
}

// The whole form of a strip block that holds `item`, or `item` itself if it is one: an item whose
// `stripEdge` is "top" or "bottom", the strip it stands on (Frame/StripStack.qml). Null elsewhere.
function stripPop(item) {
    for (let at = item; at; at = at.parent) {
        if (stripEdge(at) !== "") {
            return at;
        }
    }
    return null;
}

function stripEdge(item) {
    return item.stripEdge === "top" || item.stripEdge === "bottom" ? item.stripEdge : "";
}

// Where a card opened from `item` goes: "below" a block on a top strip, "above" one on a bottom
// strip, and `placement` elsewhere.
function stripPlacement(item, placement) {
    const pop = item ? stripPop(item) : null;
    return pop === null ? placement : pop.stripEdge === "top" ? "below" : "above";
}

// The list of a strip, such as "left-top", is named for its screen and its edge. The sidebar layout
// of that screen: "left", "right", or "away", or "" for a middle screen, which has no sidebar.
function stripSide(layout) {
    const screen = String(layout).split("-")[0];
    return ["left", "right", "away"].indexOf(screen) >= 0 ? screen : "";
}

// Whether `layout` is a strip's list, such as "left-top", and not a sidebar's.
function isStrip(layout) {
    return /^(left|right|middle|away)-(top|bottom)$/.test(String(layout));
}

// The lists of both strips of the screen that `layout`, a sidebar's or a strip's list, belongs to.
function screenStrips(layout) {
    const screen = String(layout).split("-")[0];
    return [screen + "-top", screen + "-bottom"];
}

// Arguments by block name that the block with no argument does not show: `meters` shows CPU,
// MEM, and TEMP, and only `meters:gpu` and `meters:load` show those two.
const namedOnly = { "meters": ["gpu", "load"] };

// Whether the members `a` and `b` are the same block on one screen: the same name, and the same
// argument or none on one of them, as `meters` holds `meters:cpu`, unless the argument names
// what the block shows only when named (namedOnly).
function same(a, b) {
    if (a.name !== b.name) {
        return false;
    }
    const apart = Object.prototype.hasOwnProperty.call(namedOnly, a.name) ? namedOnly[a.name] : [];
    return a.arg === b.arg || (a.arg === "" && apart.indexOf(b.arg) < 0) || (b.arg === "" && apart.indexOf(a.arg) < 0);
}

// A strip's list as entries of one block each: a row is taken as its blocks one after the other.
// A block that `side`, the list of the screen's sidebar, also names (same()) stays in the sidebar,
// and a block whose name is in `refused` is not made for a strip: both are left out. Returns { entries, at, out }: the entries kept, where each stands in the list as
// { entry, member } (locate()), and per block left out { name, why }, with the name as "name:arg"
// and `why` "sidebar" or "refused".
function strip(list, side, refused) {
    const key = member => member.name + (member.arg ? ":" + member.arg : "");
    const sided = [];
    entries(side).forEach(entry => entry.members.forEach(member => sided.push(member)));
    const kept = [];
    const at = [];
    const out = [];
    entries(list).forEach((entry, e) => entry.members.forEach((member, m) => {
        if (sided.some(other => same(other, member))) {
            out.push({ "name": key(member), "why": "sidebar" });
        } else if (refused.indexOf(member.name) >= 0) {
            out.push({ "name": key(member), "why": "refused" });
        } else {
            kept.push({ "members": [member] });
            at.push({ "entry": e, "member": m });
        }
    }));
    return { "entries": kept, "at": at, "out": out };
}

// The room for a strip's blocks along a row `width` long whose other pieces take `taken`: what they
// leave, less the 320 px that the piece that fills the row, the title or the registry, keeps.
function stripRoom(width, taken) {
    return Math.max(0, width - taken - 320);
}

// Which blocks of a strip fit in `room` pixels, each taking `each`: a block's width and its grout.
// Each block is { hidden, optional, present }; one hidden or absent takes no room. When they do not
// all fit, optional blocks go first, the last of them first, then the last of the others.
// Returns { shown, slotOf, used }: per block whether it shows, and its index among those shown (for
// the colour rotation, -1 when off), and the room the shown blocks take.
function stripFit(blocks, room, each) {
    const fits = each > 0 ? Math.max(0, Math.floor(room / each)) : blocks.length;
    const shown = blocks.map(block => !block.hidden && block.present);
    let count = shown.filter(on => on).length;
    [true, false].forEach(optional => {
        for (let i = blocks.length - 1; i >= 0 && count > fits; i--) {
            if (shown[i] && (blocks[i].optional === true) === optional) {
                shown[i] = false;
                count--;
            }
        }
    });
    let index = 0;
    return {
        "shown": shown,
        "slotOf": shown.map(on => on ? index++ : -1),
        "used": count * each
    };
}

// Whether a strip that shows `count` blocks, each taking `each`, has no room in `room` for one more.
function stripFull(count, room, each) {
    return each > 0 && count + 1 > Math.floor(room / each);
}

// The place a block pulled over a host would be put, as move() takes it: the entry of the first
// shown block whose middle lies past `at`, else `count`, the number of entries of the host's list.
// `shown` holds the shown blocks in the order of the list, each { entry, from, to }: the index of
// its entry and its extent along the host from the edge the list starts at. Blocks of one entry, a
// row, are taken as one, so that nothing is put into a row.
function placeAt(shown, at, count) {
    for (let i = 0; i < shown.length; i++) {
        const first = shown[i];
        while (i + 1 < shown.length && shown[i + 1].entry === first.entry) {
            i++;
        }
        if ((first.from + shown[i].to) / 2 > at) {
            return first.entry;
        }
    }
    return count;
}

// Before which of the shown blocks, given by their entries in order, the gap for `place` opens:
// the first whose entry is `place` or later, else after them all. -1 when `place` is not a number.
function gapAt(entries, place) {
    if (typeof place !== "number" || place < 0) {
        return -1;
    }
    const i = entries.findIndex(entry => entry >= place);
    return i < 0 ? entries.length : i;
}

// How much of a level bar a `level` of 0 to 100 fills, from 0 to 1: 0 for a level that is not a
// number.
function stripLevel(level) {
    return typeof level === "number" && isFinite(level) ? Math.max(0, Math.min(1, level / 100)) : 0;
}

// The one line a block shows on a strip, from what its full form says: its `line` when it has one,
// else its label and its value, else its label, else `name`, the block as its list names it.
function stripLine(block) {
    const text = value => value === undefined || value === null ? "" : String(value).trim();
    if (text(block.line) !== "") {
        return text(block.line);
    }
    const said = [text(block.label), text(block.value)].filter(part => part !== "").join(" ");
    return said !== "" ? said : text(block.name);
}
