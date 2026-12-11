.pragma library

// The lines of the units block, from what bin/lcars-units printed. Plain JavaScript that touches
// no QML type, so tests/test_lcars_units.py can run it with node.

// A unit's name as the block shows it: a service without its ".service", any other unit whole.
function shortName(name) {
    const text = String(name);
    return text.endsWith(".service") && text.length > 8 ? text.slice(0, -8) : text;
}

// The failed units of `told`, system ones first, each a short name; a user unit's starts with
// `userMark`. With more than `rows` of them, the first rows - 1 and then "+N" for the rest.
// Empty for anything that is not the helper's object.
function lines(told, rows, userMark) {
    const all = [];
    if (told !== null && typeof told === "object") {
        for (const scope of ["system", "user"]) {
            const units = told[scope] && Array.isArray(told[scope].units) ? told[scope].units : [];
            for (const unit of units) {
                all.push((scope === "user" ? userMark : "") + shortName(unit && unit.name !== undefined ? unit.name : ""));
            }
        }
    }
    const room = Math.max(1, Math.floor(rows));
    if (all.length <= room) {
        return all;
    }
    return all.slice(0, room - 1).concat(["+" + (all.length - room + 1)]);
}
