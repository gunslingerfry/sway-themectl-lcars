.pragma library

// The rules of the phone block, on what bin/lcars-phone printed. Plain JavaScript that touches no
// QML type, so tests/test_lcars_phone.py can run it with node.

// The devices of the helper's answer, each with a string id; empty for anything else.
function devices(told) {
    const all = told !== null && typeof told === "object" && Array.isArray(told.devices) ? told.devices : [];
    return all.filter(d => d !== null && typeof d === "object" && typeof d.id === "string" && d.id !== "");
}

// What the block keeps of a new `answer` (the helper's parsed output, or null), given what it held
// and how many answers in a row it has passed over: { told, misses }. An answer that is not an
// object, or that carries an error without saying the daemon is not running (a look that failed),
// is passed over twice before it is taken, so that one slow or failed look does not empty the block.
function settle(previous, answer, misses) {
    const object = answer !== null && typeof answer === "object" && !Array.isArray(answer);
    if (object && !(answer.error && answer.running !== false)) {
        return { "told": answer, "misses": 0 };
    }
    const count = Math.max(0, Math.floor(Number(misses) || 0)) + 1;
    return { "told": previous !== null && count < 3 ? previous : object ? answer : null, "misses": count };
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

// Whether the device offers `action`: "ring", "ping", or "clip".
function can(device, action) {
    return device !== null && typeof device === "object" && Array.isArray(device.can) && device.can.indexOf(action) >= 0;
}
