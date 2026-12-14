.pragma library

// The run page's rows (see Menus): one from the typed text, and one for each line of
// `bin/lcars-run list`. Plain JavaScript that touches no QML type, so tests/test_lcars_run.py can
// run it with node. `bin` is the theme's bin/ directory, and `say` turns a word of the page into
// the theme's own (Theme.relabel).

// How long a run has gone, from its seconds: "45 S", "3 MIN", "2 H 5 MIN".
function took(seconds) {
    const s = Math.max(0, Math.floor(Number(seconds) || 0));
    if (s < 60) {
        return s + " S";
    }
    if (s < 3600) {
        return Math.floor(s / 60) + " MIN";
    }
    const minutes = Math.floor(s / 60) % 60;
    return Math.floor(s / 3600) + " H" + (minutes > 0 ? " " + minutes + " MIN" : "");
}

// How an earlier run ended, in a word or two.
function ending(run, say) {
    if (run.stopped === true) {
        return say("STOPPED");
    }
    if (typeof run.signal === "number") {
        return say("SIGNAL") + " " + run.signal;
    }
    return run.exit === 0 ? say("DONE") : say("EXIT") + " " + run.exit;
}

// One line of `lcars-run list`: a run still going shows its output so far, an earlier one runs its
// command again. A line that is not a run makes an entry that is never shown.
function entry(line, bin, say) {
    let run = null;
    try {
        run = JSON.parse(line);
    } catch (e) {
    }
    const going = run !== null && typeof run === "object" && run.running === true && typeof run.id === "string";
    const earlier = run !== null && typeof run === "object" && run.running === false && typeof run.command === "string";
    const hidden = going && run.private === true;
    return {
        "id": going ? "running:" + run.id : earlier ? "earlier:" + run.command : line,
        "name": hidden ? say("PRIVATE") : going || earlier ? String(run.command ?? "") : "",
        "genericName": going ? say("RUNNING") + " " + took(run.took) : earlier ? ending(run, say) : "",
        "icon": "",
        "plain": going || earlier,          // as written, and with no icon
        "noDisplay": !going && !earlier,
        "command": going ? [bin + "lcars-run", "show", run.id] : earlier ? [bin + "lcars-run", "start", "--", run.command] : []
    };
}

// The row the typed text makes, which runs it as typed; null for text with nothing to run. Text
// with a space in front runs privately.
function typed(text, bin, say) {
    const value = String(text ?? "");
    if (value.trim() === "") {
        return null;
    }
    return {
        "id": "typed",
        "name": value,
        "genericName": /^\s/.test(value) ? say("PRIVATE") : say("RUN"),
        "icon": "",
        "plain": true,
        "command": [bin + "lcars-run", "start", "--", value]
    };
}
