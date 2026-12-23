.pragma library

// The timer's state and what each control does to it. Plain JavaScript that touches no QML type,
// so tests/test_countdown.py can run it with node. A TimerUnit.qml keeps one state; the frame has two.
//
// A state is { "phase", "length", "total", "ends", "left" }, times in milliseconds:
// - "idle": nothing runs; `length` is what a press starts, 0 for the default length.
// - "running": it ends at `ends`, milliseconds since the epoch; `total` is the length of the run.
// - "paused": `left` is what remains of `total`.
// - "done": it reached zero and waits to be cleared.
// While it is not idle, `length` is the length it was started with, which it goes back to.
// Every function returns a new state and leaves the one given as it was.

const minute = 60000;
const longest = 24 * 60 * minute;     // no span is longer than a day
const shortest = 10000;               // no length a control sets is shorter than ten seconds

function span(ms) {
    return Math.max(0, Math.min(longest, Math.round(ms)));
}

// Idle, with `length` as what a press starts, at ten seconds or more, or the default length
// without one.
function idle(length) {
    return { "phase": "idle", "length": length > 0 ? Math.max(shortest, span(length)) : 0, "total": 0, "ends": 0, "left": 0 };
}

// What a press would start: the length chosen with the wheel, else `fallback`.
function lengthOf(state, fallback) {
    return state.length > 0 ? state.length : span(fallback);
}

// Milliseconds left: of the run, or for an idle timer the length a press would start.
function remaining(state, now, fallback) {
    switch (state.phase) {
    case "running":
        return Math.max(0, state.ends - now);
    case "paused":
        return state.left;
    case "idle":
        return lengthOf(state, fallback);
    default:
        return 0;
    }
}

// The share of the run that is left, 0..100, and 0 while nothing runs.
function share(state, now, fallback) {
    return state.phase !== "done" && state.total > 0 ? Math.min(100, 100 * remaining(state, now, fallback) / state.total) : 0;
}

// A span as m:ss, or h:mm:ss from an hour, counting a part of a second as a whole one, so that a
// run shows its full length at the start and 0:00 only at the end.
function clock(ms) {
    const all = Math.max(0, Math.ceil(ms / 1000));
    const h = Math.floor(all / 3600);
    const m = Math.floor(all % 3600 / 60);
    const s = all % 60;
    const two = n => (n < 10 ? "0" : "") + n;
    return h > 0 ? h + ":" + two(m) + ":" + two(s) : m + ":" + two(s);
}

// A run of `minutes`, or of the idle length when `minutes` is not above 0, from `now`.
function start(state, minutes, now, fallback) {
    const total = minutes > 0 ? span(minutes * minute) : lengthOf(state, fallback);
    if (total <= 0) {
        return idle();
    }
    return { "phase": "running", "length": total, "total": total, "ends": now + total, "left": 0 };
}

// Null unless it runs.
function pause(state, now) {
    if (state.phase !== "running") {
        return null;
    }
    return Object.assign({}, state, { "phase": "paused", "ends": 0, "left": remaining(state, now, 0) });
}

// Null unless it is paused.
function resume(state, now) {
    if (state.phase !== "paused") {
        return null;
    }
    return Object.assign({}, state, { "phase": "running", "ends": now + state.left, "left": 0 });
}

// Idle again, with the length it was started with.
function stop(state) {
    return idle(state ? state.length : 0);
}

// A click: starts an idle timer, pauses a running one, resumes a paused one, and clears one that is done.
function press(state, now, fallback) {
    switch (state.phase) {
    case "idle":
        return start(state, 0, now, fallback);
    case "running":
        return pause(state, now);
    case "paused":
        return resume(state, now);
    default:
        return stop(state);
    }
}

// Adds `minutes`, which may be negative. An idle timer's length changes, to no less than ten
// seconds; a run's time left and its total change together. A run that loses all its time left
// ends as a stop does. Null once done.
function add(state, minutes, now, fallback) {
    if (typeof minutes !== "number" || !isFinite(minutes)) {
        return null;
    }
    const delta = Math.round(minutes * minute);
    if (state.phase === "idle") {
        return Object.assign({}, state, { "length": Math.max(shortest, span(lengthOf(state, fallback) + delta)) });
    }
    if (state.phase !== "running" && state.phase !== "paused") {
        return null;
    }
    const left = span(remaining(state, now, fallback) + delta);
    if (left <= 0) {
        return stop(state);
    }
    const total = Math.max(left, span(state.total + delta));
    if (state.phase === "running") {
        return Object.assign({}, state, { "total": total, "ends": now + left });
    }
    return Object.assign({}, state, { "total": total, "left": left });
}

// The step a control moves a span of `ms` by: ten seconds under a minute, half a minute under
// five, a minute under half an hour, and five minutes from there. `down` asks for the step that
// leads down from `ms`, so that a boundary is left by the finer step.
function stepFrom(ms, down) {
    const at = down ? ms - 1 : ms;
    return at < minute ? 10000 : at < 5 * minute ? 30000 : at < 30 * minute ? minute : 5 * minute;
}

// Moves it by `notches` steps of stepFrom(), down for a negative number: an idle timer's length,
// which lands on whole steps and stays at ten seconds or more, or a run's time left with its
// total, as add() does. Null once done, and for what is no number.
function nudge(state, notches, now, fallback) {
    if (typeof notches !== "number" || !isFinite(notches) || state.phase === "done") {
        return null;
    }
    const down = notches < 0;
    let next = state;
    for (let i = Math.min(240, Math.abs(Math.trunc(notches))); i > 0 && next.phase !== "done"; i--) {
        const from = remaining(next, now, fallback);
        const step = stepFrom(from, down);
        if (next.phase === "idle") {
            const to = down ? Math.ceil(from / step) * step - step : Math.floor(from / step) * step + step;
            next = Object.assign({}, next, { "length": Math.max(shortest, span(to)) });
        } else {
            next = add(next, (down ? -step : step) / minute, now, fallback);
            if (next.phase === "idle") {
                break;
            }
        }
    }
    return next;
}

// Whether a run has reached zero.
function due(state, now) {
    return state.phase === "running" && now >= state.ends;
}

function finish(state) {
    return Object.assign({}, state, { "phase": "done", "left": 0 });
}

// Milliseconds until the shown second changes, a few past it so the clock never shows the same
// second twice. 0 when nothing counts down.
function nextTick(state, now) {
    if (state.phase !== "running") {
        return 0;
    }
    const left = state.ends - now;
    return left <= 0 ? 5 : (left % 1000 || 1000) + 5;
}

// Whole wheel steps in `carried` plus `delta` (120 to a notch), and what is carried to the next
// event, so a touchpad's small deltas add up to steps of their own.
function wheel(carried, delta) {
    const sum = carried + delta;
    const steps = sum < 0 ? Math.ceil(sum / 120) : Math.floor(sum / 120);
    return { "steps": steps, "rest": sum - steps * 120 };
}

// The state saved as text, or an idle timer when the text is not one. A file from before the
// length was kept has none: an idle timer then starts the default length, and a run goes back
// to its total.
function parse(text) {
    let read;
    try {
        read = JSON.parse(text);
    } catch (e) {
        return idle();
    }
    if (read === null || typeof read !== "object") {
        return idle();
    }
    const number = key => typeof read[key] === "number" && isFinite(read[key]) ? read[key] : 0;
    const total = span(number("total"));
    const length = span(number("length")) || total;
    if (read.phase === "running" && total > 0 && number("ends") > 0) {
        return { "phase": "running", "length": length, "total": total, "ends": number("ends"), "left": 0 };
    }
    if (read.phase === "paused" && total > 0) {
        return { "phase": "paused", "length": length, "total": total, "ends": 0, "left": Math.min(total, span(number("left"))) };
    }
    if (read.phase === "done" && total > 0) {
        return { "phase": "done", "length": length, "total": total, "ends": number("ends"), "left": 0 };
    }
    return idle(read.phase === "idle" ? number("length") : 0);
}

function serialise(state) {
    return JSON.stringify({ "phase": state.phase, "length": state.length, "total": state.total, "ends": state.ends,
        "left": state.left }) + "\n";
}

// What `qs ipc -c lcars call timer get` prints: the phase, the seconds left and in the run, and the clock.
function describe(state, now, fallback) {
    const left = remaining(state, now, fallback);
    return JSON.stringify({
        "phase": state.phase,
        "left": Math.ceil(left / 1000),
        "total": Math.round((state.phase === "idle" ? left : state.total) / 1000),
        "clock": clock(left)
    });
}
