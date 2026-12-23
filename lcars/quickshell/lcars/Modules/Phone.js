.pragma library

// The rules of the phone block, on what bin/lcars-phone printed. Plain JavaScript that touches no
// QML type, so tests/test_lcars_phone.py can run it with node.

// The devices of the helper's answer, each with a string id; empty for anything else.
function devices(told) {
    const all = told !== null && typeof told === "object" && Array.isArray(told.devices) ? told.devices : [];
    return all.filter(d => d !== null && typeof d === "object" && typeof d.id === "string" && d.id !== "");
}

// What the block keeps of a new `answer` (the helper's parsed output, or null), given what it held
// and how many answers in a row it has passed over or mended: { told, misses }. An answer that is not
// an object, or that carries an error, no phone, and no word that the daemon is not running (a look
// that failed whole), is passed over twice before it is taken, so that one slow or failed look does
// not empty the block. An answer that failed in part is taken at once, with what it could not read
// filled in from the look before, twice at most.
function settle(previous, answer, misses) {
    const object = answer !== null && typeof answer === "object" && !Array.isArray(answer);
    const failed = object && answer.error && answer.running !== false;
    if (object && !failed) {
        return { "told": answer, "misses": 0 };
    }
    const count = Math.max(0, Math.floor(Number(misses) || 0)) + 1;
    if (failed && devices(answer).length > 0) {
        return { "told": previous !== null && count < 3 ? mend(previous, answer) : answer, "misses": count };
    }
    return { "told": previous !== null && count < 3 ? previous : object ? answer : null, "misses": count };
}

// `answer` with what each of its phones lacks (a reading that is null, or no controls at all) taken
// from the same phone in `previous`.
function mend(previous, answer) {
    const before = devices(previous);
    return Object.assign({}, answer, { "devices": devices(answer).map(device => {
        const was = before.find(other => other.id === device.id);
        const out = Object.assign({}, device);
        Object.keys(was || {}).forEach(key => {
            const lacks = out[key] === null || out[key] === undefined || (key === "can" && Array.isArray(out[key]) && out[key].length === 0);
            if (lacks) {
                out[key] = was[key];
            }
        });
        return out;
    }) });
}

// The device that `who` names: by id, else by name, else by name in any case; null and why not.
function find(list, who) {
    const wanted = String(who ?? "").trim();
    if (wanted === "") {
        return { "device": null, "reason": "no phone named" };
    }
    const lower = wanted.toLowerCase();
    const device = list.find(d => d.id === wanted) ?? list.find(d => d.name === wanted)
        ?? list.find(d => String(d.name ?? "").toLowerCase() === lower) ?? null;
    return { "device": device, "reason": device ? "" : "no reachable phone is called " + wanted };
}

// The phone a block shows: the one `wanted` (the phone.device token) names, else the first; null
// while none is reachable.
function pick(list, wanted) {
    return find(list, wanted).device ?? list[0] ?? null;
}

// The name each phone of `list` is shown by, in the list's order: its own, or `fallback` for a
// phone without one, and from the second phone of one name on, that name with its count after
// it, as in "Pixel" and "Pixel 2".
function names(list, fallback) {
    const seen = {};
    return list.map(device => {
        const name = String(device?.name ?? "").trim() || fallback;
        const key = name.toLowerCase();
        seen[key] = (seen[key] ?? 0) + 1;
        return seen[key] > 1 ? name + " " + seen[key] : name;
    });
}

// The charge in per cent, or NaN where the phone reports none.
function level(device) {
    const charge = device ? device.charge : null;
    return typeof charge === "number" && isFinite(charge) ? Math.max(0, Math.min(100, charge)) : NaN;
}

// The charge as the block reads it, "87%", with `mark` after it while it charges; "--" without one.
function reading(device, mark) {
    const charge = level(device);
    return isFinite(charge) ? Math.round(charge) + "%" + (device.charging === true ? mark : "") : "--";
}

// Whether a low charge is trouble: the phone reports one and is not charging.
function alarmed(device) {
    return isFinite(level(device)) && device.charging !== true;
}

// The mobile network's strength from 0 to 4, or -1 where the phone reports none.
function strength(device) {
    const value = device ? device.strength : null;
    return typeof value === "number" && value >= 0 && value <= 4 ? Math.round(value) : -1;
}

// Whether the device offers `action`, one of its "can": "ring", "ping", "clip", "lock", "files", or "media".
function can(device, action) {
    return device !== null && typeof device === "object" && Array.isArray(device.can) && device.can.indexOf(action) >= 0;
}

// The phone.notifications token as the block takes it: "list" (the default), "count", or "none" for
// false.
function noteMode(token) {
    return token === false || token === "false" || token === "none" ? "none" : token === "count" ? "count" : "list";
}

// The phone.rows token: a whole number from 1 to 20, else 5.
function rows(token) {
    const value = Number(token);
    return Number.isInteger(value) && value >= 1 && value <= 20 ? value : 5;
}

// What the helper is asked to read of the notifications (its --notifications): "none", "count", or
// the number of texts, which it reads only in "list" mode while the card is open.
function noteArgument(mode, open, rowsToken) {
    return mode === "none" ? "none" : mode === "list" && open === true ? String(rows(rowsToken)) : "count";
}

// The device's notifications, { count, list }, with list null where only the count was read and
// each of its entries an object with a string id; null where none were read.
function notes(device) {
    const told = device ? device.notifications : null;
    if (told === null || typeof told !== "object" || typeof told.count !== "number" || !(told.count >= 0)) {
        return null;
    }
    const list = Array.isArray(told.list) ? told.list.filter(n => n !== null && typeof n === "object" && typeof n.id === "string") : null;
    return { "count": Math.floor(told.count), "list": list };
}

// How many notifications wait on the device, or -1 where none were read.
function waiting(device) {
    const told = notes(device);
    return told ? told.count : -1;
}

// What the block adds to its reading for the waiting notifications: `mark` and the count, or ""
// while none wait or none were read.
function tally(device, mark) {
    const count = waiting(device);
    return count > 0 ? mark + count : "";
}

// How many waiting notifications the card's list leaves out.
function rest(device) {
    const told = notes(device);
    return told && told.list ? Math.max(0, told.count - told.list.length) : 0;
}

// A notification's words: its title and its text, "Title: text", or either alone.
function noteText(note) {
    const title = note ? String(note.title || "") : "";
    const text = note ? String(note.text || "") : "";
    return title && text ? title + ": " + text : title || text;
}

// What the device plays, { player, title, artist, playing }, or null while it reports no player.
function playing(device) {
    const media = device ? device.media : null;
    return media !== null && typeof media === "object" && typeof media.player === "string" && media.player !== "" ? media : null;
}

// Whether the block may ask for `action` on the device: ring, ping, clip, and lock where it offers
// them, mount where it offers its files, play, previous, and next while it reports a player, and
// dismiss for its notification `note` where the list shows it dismissable, or holds only the count.
function allows(device, action, note) {
    if (action === "mount") {
        return can(device, "files");
    }
    if (action === "play" || action === "previous" || action === "next") {
        return can(device, "media") && playing(device) !== null;
    }
    if (action === "dismiss") {
        const told = notes(device);
        return told !== null && (told.list === null || told.list.some(n => n.id === String(note) && n.dismissable === true));
    }
    return ["ring", "ping", "clip", "lock"].indexOf(action) >= 0 && can(device, action);
}

// The address that opens a mount point: a file URL with each part of the path escaped; "" for a
// path that is not absolute.
function fileUrl(path) {
    const text = String(path ?? "");
    return text.startsWith("/") ? "file://" + text.split("/").map(encodeURIComponent).join("/") : "";
}
