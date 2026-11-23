.pragma library

// Turns the hwmon dump printed by SystemStats (one "chip\tkey\tlabel\tvalue\tmax\tpwm" line per
// temp*_input or fan*_input) into { temps: [{label, value}], fans: [{label, value, max, duty, level,
// detail}] }. Temperatures arrive in millidegrees, fans in rpm with their pwm register.
//
// `config` is the `sensors` token, which names what this machine has:
//   labels  { "<chip>": { "<kernel label or key>": "<shown label>" } }, laid over the built-in
//           names below. A chip matches by the start of its hwmon name; the longest match wins.
//   fans    { "<shown label>": { "min_duty": <percent>, "max_rpm": <rpm> } }. min_duty is the lowest
//           duty the fan's curve runs it at; its bar measures from there. max_rpm is its full
//           speed; with it, the duty is the rpm over that speed and is marked "~", for chips whose
//           pwm registers do not hold the real duty.
// duty is in percent, level the duty above min_duty in percent of the room left, and detail the
// duty for display. A sensor no table names is labelled with the kernel's label for it, else its
// chip and key, so a newly bound driver shows up without a change here. Of an NVMe drive only the
// Composite temperature is kept; its other sensors are left out.

const CHIP_LABELS = {
    "k10temp": { "Tctl": "CPU TCTL", "Tccd1": "CPU DIE", "Tccd2": "CPU DIE 2", "Tdie": "CPU DIE" },
    "coretemp": coretempLabels(),
    "amdgpu": { "edge": "GPU", "junction": "GPU HOT", "mem": "GPU MEM", "temp1": "GPU", "fan1": "GPU FAN" },
    "nvme": { "Composite": "NVME", "temp1": "NVME" },
    "spd5118": { "temp1": "RAM" },
    "jc42": { "temp1": "RAM" },
    "r8169": { "temp1": "LAN" },
    "iwlwifi": { "temp1": "WIFI" }
};

// Temperatures sort by the first of these prefixes they start with; the rest follow in hwmon order.
const ORDER = ["CPU TCTL", "CPU DIE", "CPU PKG", "CPU", "GPU", "NVME", "RAM"];

// coretemp labels the package "Package id 0" and each core "Core <n>".
function coretempLabels() {
    const table = { "Package id 0": "CPU PKG" };
    for (let n = 0; n < 256; n++) {
        table["Core " + n] = "CPU CORE " + n;
    }
    return table;
}

// The built-in names with the token's laid over them, chip by chip.
function chipLabels(extra) {
    const merged = Object.assign({}, CHIP_LABELS);
    for (const chip of Object.keys(extra ?? {})) {
        merged[chip] = Object.assign({}, merged[chip], extra[chip]);
    }
    return merged;
}

// The fan worth graphing: a labelled CPU fan, else the first one found.
function graphed(fans) {
    return fans.find(f => f.label === "CPU FAN") ?? fans.find(f => f.label.startsWith("CPU")) ?? fans[0] ?? null;
}

// A sensor no table names shows the label the kernel gives it, else its chip and key.
function labelFor(tables, chip, key, label) {
    const family = Object.keys(tables).filter(name => chip.startsWith(name)).sort((a, b) => b.length - a.length)[0];
    const table = family ? tables[family] : {};
    return table[label] ?? table[key] ?? (label || chip.replace(/[_:].*/, "") + " " + key).toUpperCase();
}

function parse(text, config) {
    const tables = chipLabels(config?.labels);
    const fanTable = config?.fans ?? {};
    const temps = [], fans = [];
    for (const line of text.split("\n")) {
        const [chip, key, label, raw, max, pwm] = line.split("\t");
        const value = Number(raw);
        if (!chip || !raw || !isFinite(value)) {      // Number("") is 0, not a reading
            continue;
        }
        if (key.startsWith("fan")) {
            const name = labelFor(tables, chip, key, label);
            const fan = { "label": name, "value": value, "max": Number(max) || 0 };
            const known = fanTable[name] ?? {};
            const fullSpeed = Number(known.max_rpm) || 0;
            const duty = fullSpeed > 0 ? Math.min(100, 100 * value / fullSpeed)
                : pwm !== undefined && pwm !== "" ? 100 * Number(pwm) / 255 : undefined;
            if (duty !== undefined) {
                const floor = Math.min(99, Number(known.min_duty) || 0);
                fan.duty = duty;
                fan.level = 100 * Math.max(0, duty - floor) / (100 - floor);
                fan.detail = (fullSpeed > 0 ? "~" : "") + Math.round(duty) + "%";
            }
            fans.push(fan);
        } else if (chip.startsWith("nvme") ? label === "Composite" || !label : true) {
            temps.push({ "label": labelFor(tables, chip, key, label), "value": value / 1000 });
        }
    }
    const rank = label => ORDER.findIndex(prefix => label.startsWith(prefix));
    temps.sort((a, b) => (rank(a.label) + 1 || 99) - (rank(b.label) + 1 || 99));
    return { "temps": temps, "fans": fans };
}
