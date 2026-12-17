.pragma library

// The rules of the GPU and load meters (Modules/Meters.qml, Sidebar/GpuStats.qml). Plain
// JavaScript that touches no QML type, so tests/test_gpu_load.py can run it with node.

const gibibyte = 1073741824;

// The card the GPU meter reads, from the lines of GpuStats' search: one per DRM card as
// "dir<TAB>driver<TAB>vram total in bytes<TAB>hwmon dir". Only amdgpu cards count, and of several
// the one with the most memory of its own. Returns { dir, hwmon, memTotal } (bytes), or null.
function pickCard(text) {
    let best = null;
    String(text).split("\n").forEach(line => {
        const [dir, driver, total, hwmon] = line.split("\t");
        const bytes = Number(total);
        if (!dir || driver !== "amdgpu" || !(bytes > 0)) {
            return;
        }
        if (best === null || bytes > best.memTotal) {
            best = { "dir": dir, "hwmon": hwmon || "", "memTotal": bytes };
        }
    });
    return best;
}

// Whether a card whose power/runtime_status reads `status` may be read without waking it: any
// state but asleep or falling asleep, including a card without runtime power management.
function awake(status) {
    const state = String(status).trim();
    return state !== "suspended" && state !== "suspending";
}

// A whole number from a sysfs file, or NaN for anything else.
function number(text) {
    const trimmed = String(text).trim();
    return /^-?\d+$/.test(trimmed) ? Number(trimmed) : NaN;
}

// The mean of `samples`, or NaN for none.
function mean(samples) {
    if (samples.length === 0) {
        return NaN;
    }
    return samples.reduce((sum, value) => sum + value, 0) / samples.length;
}

// Degrees C from a hwmon reading in millidegrees, or NaN.
function celsius(text) {
    return number(text) / 1000;
}

// Bytes as GiB.
function gib(bytes) {
    return bytes / gibibyte;
}

// The warning and critical rules and the top of the scale of a GPU temperature, in degrees C. A
// card's own critical limit (`limit`, NaN for none, and one outside 40 to 150 is taken as none)
// sets the critical rule, with the warning rule as far below it as the CPU's (`warn`, `crit`) are
// apart; else those of the CPU. The top is `top`, or the next ten above a higher critical rule.
function tempRules(limit, warn, crit, top) {
    const own = isFinite(limit) && limit >= 40 && limit <= 150;
    const critical = own ? limit : crit;
    return {
        "warn": own ? limit - (crit - warn) : warn,
        "crit": critical,
        "max": Math.max(top, Math.ceil((critical + 1) / 10) * 10)
    };
}

// The one, five, and fifteen minute load averages from /proc/loadavg, NaN where unreadable.
function loads(text) {
    const words = String(text).trim().split(/\s+/);
    return [0, 1, 2].map(i => {
        const value = parseFloat(words[i]);
        return isFinite(value) ? value : NaN;
    });
}

// The seconds since boot from /proc/uptime, or NaN.
function uptime(text) {
    const value = parseFloat(String(text).trim().split(/\s+/)[0]);
    return isFinite(value) ? value : NaN;
}

// Uptime in short, its largest whole unit: "UP 6 D", "UP 5 H", "UP 12 MIN"; "" when unknown.
function upShort(seconds) {
    if (!isFinite(seconds) || seconds < 0) {
        return "";
    }
    const minutes = Math.floor(seconds / 60);
    if (minutes >= 1440) {
        return "UP " + Math.floor(minutes / 1440) + " D";
    }
    if (minutes >= 60) {
        return "UP " + Math.floor(minutes / 60) + " H";
    }
    return "UP " + minutes + " MIN";
}

// A multiple of the threads from a token: `value` when it is a number above 0, else `fallback`.
function multiple(value, fallback) {
    return typeof value === "number" && isFinite(value) && value > 0 ? value : fallback;
}

// The load meter's scale for `threads` CPU threads and the `load.warn` and `load.critical` tokens
// (multiples of the threads, defaults 1 and 2): { warn, crit, max } as loads, where `max`, the top
// of the bar, is the critical load. A warning above the critical is taken as the critical. With no
// thread count yet (`threads` not 1 or more) all three are NaN: no level and no alarm.
function loadScale(threads, warnToken, critToken) {
    const count = Math.round(threads);
    if (!(count >= 1)) {
        return { "warn": NaN, "crit": NaN, "max": NaN };
    }
    const crit = multiple(critToken, 2) * count;
    const warn = Math.min(multiple(warnToken, 1) * count, crit);
    return { "warn": warn, "crit": crit, "max": crit };
}

// `value` as a share of `max`, in per cent, held between 0 and 100; 0 for no reading.
function level(value, max) {
    if (!isFinite(value) || !(max > 0)) {
        return 0;
    }
    return Math.max(0, Math.min(100, 100 * value / max));
}

// `value` with `decimals` places and `unit`, or "--" for no reading.
function reading(value, decimals, unit) {
    return isFinite(value) ? value.toFixed(decimals) + unit : "--";
}
