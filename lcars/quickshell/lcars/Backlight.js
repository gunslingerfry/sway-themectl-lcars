.pragma library

// The backlight block's rules on the frame's side: its tokens, its level, and the changes waiting for
// bin/lcars-backlight, which does the arithmetic of a change. Plain JavaScript that touches no QML
// type, so tests/test_lcars_backlight.py can run it with node. A change is { "notches": n }, up for
// n above 0, or { "percent": p }.

// The `backlight.step` token: per cent above 0 and up to 100, else 5.
function step(value) {
    return typeof value === "number" && value > 0 && value <= 100 ? value : 5;
}

// The `backlight.floor` token: per cent from 0 to 100, else 1.
function floor(value) {
    return typeof value === "number" && value >= 0 && value <= 100 ? value : 1;
}

// raw as a per cent of maximum, rounded as the helper rounds it; NaN without a device.
function percent(raw, maximum) {
    return maximum > 0 ? Math.round(raw * 100 / maximum) : NaN;
}

// Why the level cannot be set to `value` per cent, or "" when it can.
function refusal(value) {
    if (typeof value !== "number" || !isFinite(value)) {
        return "not a number";
    }
    return value < 0 || value > 100 ? "a level runs from 0 to 100 per cent" : "";
}

// The waiting changes with `change` added last: notches that follow notches add up, and a level
// set replaces everything before it.
function queue(waiting, change) {
    const last = waiting.length > 0 ? waiting[waiting.length - 1] : null;
    if (change.percent !== undefined) {
        return [change];
    }
    if (last !== null && last.notches !== undefined) {
        const sum = last.notches + change.notches;
        return sum === 0 ? waiting.slice(0, -1) : waiting.slice(0, -1).concat([{ "notches": sum }]);
    }
    return change.notches === 0 ? waiting : waiting.concat([change]);
}

// The helper's arguments for `change`, with the tokens' step and floor.
function args(change, stepValue, floorValue) {
    const head = ["--step", String(stepValue), "--floor", String(floorValue)];
    if (change.percent !== undefined) {
        return head.concat(["set", String(change.percent)]);
    }
    const count = Math.min(100, Math.abs(change.notches));
    return head.concat([change.notches > 0 ? "up" : "down", String(count)]);
}
