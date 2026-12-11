.pragma library

// The awake block's arithmetic: its time limits, the step from one to the next, and what it shows.
// Plain JavaScript that touches no QML type, so tests/test_awake.py can run it with node.
// A limit is in minutes, 0 for until turned off. Times are in milliseconds since the epoch.

// The `awake.limits` token as a list of limits: the numbers from 0 to a week (10080), in their
// order, without repeats; [0, 30, 60, 120] when it holds none.
function limits(value) {
    const out = [];
    (Array.isArray(value) ? value : []).forEach(item => {
        if (refusal(item) === "" && out.indexOf(item) < 0) {
            out.push(item);
        }
    });
    return out.length > 0 ? out : [0, 30, 60, 120];
}

// Why `minutes` cannot be a limit, or "" when it can.
function refusal(minutes) {
    if (typeof minutes !== "number" || !isFinite(minutes)) {
        return "not a number of minutes";
    }
    return minutes < 0 || minutes > 10080 ? "minutes run from 0 to 10080 (a week)" : "";
}

// The place in a list of `count` limits that a right click turns it on with: the first while off or
// while the limit in force is not in the list (`current` -1), else the one after, round to the first.
function nextIndex(count, current, on) {
    return !on || current < 0 ? 0 : (current + 1) % count;
}

// Seconds left at `now` of a limit that ends at `endsAt`, never below 0; -1 without a limit (0).
function left(endsAt, now) {
    return endsAt > 0 ? Math.max(0, (endsAt - now) / 1000) : -1;
}

// Milliseconds from `now` until the time left, shown in whole minutes, next changes, or until it ends.
function untilChange(endsAt, now) {
    const rest = endsAt - now;
    return rest <= 0 ? 0 : rest % 60000 || 60000;
}

// Seconds as hours and minutes, 1:05, rounded up to the minute: the last minute reads 0:01.
function clock(seconds) {
    const minutes = Math.ceil(seconds / 60);
    const m = minutes % 60;
    return Math.floor(minutes / 60) + ":" + (m < 10 ? "0" : "") + m;
}

// What the block reads: `offWord` while off, `onWord` while on without a limit, else the time left.
function reading(on, seconds, onWord, offWord) {
    return !on ? offWord : seconds < 0 ? onWord : clock(seconds);
}

// The meter, 0..100: the share of the limit left; full without a limit, empty while off.
function level(on, seconds, minutes) {
    if (!on) {
        return 0;
    }
    return seconds < 0 || minutes <= 0 ? 100 : Math.max(0, Math.min(100, 100 * seconds / (minutes * 60)));
}

// The state as the IPC target's get() prints it: { on, limit, left, limits }, `left` in whole
// seconds and null without a limit.
function snapshot(on, minutes, seconds, limits) {
    return JSON.stringify({
        "on": on,
        "limit": on ? minutes : 0,
        "left": on && seconds >= 0 ? Math.ceil(seconds) : null,
        "limits": limits
    });
}
