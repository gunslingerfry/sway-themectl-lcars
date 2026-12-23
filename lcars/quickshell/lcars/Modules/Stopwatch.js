.pragma library

// The stopwatch's state and what each control does to it. Plain JavaScript that touches no QML
// type, so tests/test_stopwatch.py can run it with node. StopwatchState.qml keeps the one state
// of the frame.
//
// A state is { "phase", "since", "kept" }, times in milliseconds:
// - "idle": nothing is counted.
// - "running": it counts from `since`, milliseconds since the epoch, on top of `kept`.
// - "paused": `kept` is what it has counted.
// Every function returns a new state and leaves the one given as it was.

const second = 1000;
const minute = 60000;
const longest = 100 * 60 * minute - second;     // it counts no further than 99:59:59

function idle() {
    return { "phase": "idle", "since": 0, "kept": 0 };
}

// Milliseconds counted so far. A clock set back while it runs counts nothing for that stretch.
function elapsed(state, now) {
    const run = state.phase === "running" ? Math.max(0, now - state.since) : 0;
    return Math.max(0, Math.min(longest, state.kept + run));
}

// The share of the minute it is in, 0..100: a meter of it fills once a minute. 0 while idle.
function share(state, now) {
    return state.phase === "idle" ? 0 : 100 * (elapsed(state, now) % minute) / minute;
}

// A span as m:ss, or h:mm:ss from an hour, in the whole seconds counted: 0:00 until the first is over.
function clock(ms) {
    const all = Math.max(0, Math.floor(ms / second));
    const h = Math.floor(all / 3600);
    const m = Math.floor(all % 3600 / 60);
    const s = all % 60;
    const two = n => (n < 10 ? "0" : "") + n;
    return h > 0 ? h + ":" + two(m) + ":" + two(s) : m + ":" + two(s);
}

// A count from zero, from `now`, whatever it was doing.
function start(now) {
    return { "phase": "running", "since": now, "kept": 0 };
}

// Null unless it runs.
function pause(state, now) {
    if (state.phase !== "running") {
        return null;
    }
    return { "phase": "paused", "since": 0, "kept": elapsed(state, now) };
}

// Null unless it is paused.
function resume(state, now) {
    if (state.phase !== "paused") {
        return null;
    }
    return { "phase": "running", "since": now, "kept": state.kept };
}

function stop() {
    return idle();
}

// A click: starts an idle stopwatch, pauses a running one, and resumes a paused one.
function press(state, now) {
    switch (state.phase) {
    case "running":
        return pause(state, now);
    case "paused":
        return resume(state, now);
    default:
        return start(now);
    }
}

// Milliseconds until the shown second changes, a few past it so the clock never shows the same
// second twice. 0 when nothing counts, and once it has counted as far as it goes.
function nextTick(state, now) {
    if (state.phase !== "running") {
        return 0;
    }
    const counted = elapsed(state, now);
    return counted >= longest ? 0 : second - counted % second + 5;
}

// The state saved as text, or an idle stopwatch when the text is not one.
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
    const number = key => typeof read[key] === "number" && isFinite(read[key]) && read[key] > 0 ? read[key] : 0;
    const kept = Math.min(longest, Math.round(number("kept")));
    if (read.phase === "running" && number("since") > 0) {
        return { "phase": "running", "since": number("since"), "kept": kept };
    }
    if (read.phase === "paused") {
        return { "phase": "paused", "since": 0, "kept": kept };
    }
    return idle();
}

function serialise(state) {
    return JSON.stringify({ "phase": state.phase, "since": state.since, "kept": state.kept }) + "\n";
}

// What `qs ipc -c lcars call stopwatch get` prints: the phase, the whole seconds counted, and the clock.
function describe(state, now) {
    const counted = elapsed(state, now);
    return JSON.stringify({ "phase": state.phase, "elapsed": Math.floor(counted / second), "clock": clock(counted) });
}
