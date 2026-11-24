pragma Singleton

import Quickshell
import Quickshell.Io
import Quickshell.Services.UPower
import QtQuick

// Effective effects settings: the theme's `effects` tokens overlaid by the runtime overrides in
// ~/.local/state/lcars/fx.json. A missing or unreadable override file changes nothing.
//
// Two halves, keep both when editing this file:
//   READ  (wallpaper builder): preset, wallpaper, fps, warp, sweep, drift, driftDepth, driftPeriod,
//                              grain, redalert, lockfx, batteryLow.
//   READ  (Surge):             shift, shiftPeriod, shiftFade. No preset touches these: only a
//                              theme's tokens or `fx set` turn the sidebar's colour walk on.
//   WRITE (frame-fx builder):  setPreset(), toggle(), setValue(), snapshot(); persists overrides to
//                              fx.json atomically and switches compositor blur on preset change.
Singleton {
    id: root

    readonly property string overridesPath: Quickshell.env("HOME") + "/.local/state/lcars/fx.json"
    readonly property var wallpaperModes: ["animated", "static", "off"]
    readonly property string stateDir: Quickshell.env("HOME") + "/.local/state/lcars"
    readonly property var presets: ({
        "full": {
            "wallpaper": "animated",
            "warp": true,
            "sweep": true,
            "drift": true,
            "redalert": true,
            "lockfx": true
        },
        "low": {
            "wallpaper": "static",
            "warp": false,
            "sweep": false,
            "drift": false,
            "redalert": true,
            "lockfx": false,
            "grain": false
        }
    })
    readonly property var flagKeys: ["warp", "sweep", "drift", "grain", "redalert", "lockfx", "battery_low", "strain", "shift"]
    readonly property var numberKeys: ["fps", "drift_depth", "drift_period", "strain_gain", "shift_period", "shift_fade"]
    property var overrides: ({})
    property bool pending: false
    property bool stateDirReady: false
    property string lastWritten: ""

    readonly property string preset: String(value("preset", "full"))
    readonly property string wallpaper: wallpaperMode(value("wallpaper", "animated"))
    readonly property int fps: Math.max(1, Math.min(60, Math.round(Number(value("fps", 30)) || 30)))
    readonly property bool warp: flag("warp", true)
    readonly property bool sweep: flag("sweep", true)
    readonly property bool drift: flag("drift", true)
    readonly property real driftDepth: number("drift_depth", 0.2, 0, 0.5)
    readonly property real driftPeriod: number("drift_period", 4, 1, 120)
    readonly property bool strain: flag("strain", true)                    // drift deepens with sustained CPU load
    readonly property real strainGain: number("strain_gain", 1, 0, 3)     // depth multiplier reached at full load
    readonly property bool grain: flag("grain", false)
    readonly property bool redalert: flag("redalert", true)
    readonly property bool lockfx: flag("lockfx", true)
    readonly property bool batteryLow: flag("battery_low", true)   // low preset while on battery
    readonly property bool shift: flag("shift", false)                       // the sidebars' colour order walks down the column
    readonly property real shiftPeriod: number("shift_period", 300, 5, 86400)   // seconds between steps
    readonly property real shiftFade: number("shift_fade", 30, 0, 600)        // seconds one step takes to fade

    function value(key, fallback) {
        const override = overrides[key];
        if (override !== undefined) {
            return override;
        }
        const token = Theme.tokens.effects ? Theme.tokens.effects[key] : undefined;
        return token !== undefined ? token : fallback;
    }

    function flag(key, fallback) {
        const v = value(key, fallback);
        return v === true || v === "true";
    }

    // Numeric setting clamped to [lo, hi]; anything non-numeric yields the fallback.
    function number(key, fallback, lo, hi) {
        const v = Number(value(key, fallback));
        return Math.min(hi, Math.max(lo, isFinite(v) ? v : fallback));
    }

    function wallpaperMode(v) {
        if (v === true) {
            return "animated";
        }
        if (v === false) {
            return "off";
        }
        return wallpaperModes.includes(v) ? v : "animated";
    }

    // JSON text of every effective setting.
    function snapshot() {
        return JSON.stringify({
            "preset": preset,
            "wallpaper": wallpaper,
            "fps": fps,
            "warp": warp,
            "sweep": sweep,
            "drift": drift,
            "drift_depth": driftDepth,
            "drift_period": driftPeriod,
            "strain": strain,
            "strain_gain": strainGain,
            "grain": grain,
            "redalert": redalert,
            "lockfx": lockfx,
            "battery_low": batteryLow,
            "shift": shift,
            "shift_period": shiftPeriod,
            "shift_fade": shiftFade
        });
    }

    // Applies a named preset and flips compositor blur with it. Returns false for an unknown name.
    function setPreset(name) {
        if (!presets[name]) {
            return false;
        }
        const changed = preset !== name;
        commit(Object.assign({}, overrides, presets[name], {
            "preset": name
        }));
        if (changed) {
            Quickshell.execDetached(["swaymsg", "blur", name === "full" ? "enable" : "disable"]);
        }
        return true;
    }

    function toggle() {
        setPreset(preset === "low" ? "full" : "low");
    }

    // Sets one setting from its textual form ("true", "false", "animated", "static", "off" or a number).
    // Returns an empty string on success, else the reason it was refused.
    function setValue(key, text) {
        const parsed = parse(key, text);
        if (parsed === undefined) {
            return "invalid setting '" + key + "' = '" + text + "'";
        }
        commit(Object.assign({}, overrides, {
            [key]: parsed
        }));
        return "";
    }

    function parse(key, text) {
        if (key === "wallpaper") {
            return wallpaperModes.includes(text) ? text : undefined;
        }
        if (flagKeys.includes(key)) {
            return text === "true" ? true : text === "false" ? false : undefined;
        }
        const number = Number(text);
        return numberKeys.includes(key) && text.trim() !== "" && isFinite(number) && number >= 0 ? number : undefined;
    }

    function commit(next) {
        overrides = next;
        pending = true;
        flush();
    }

    function flush() {
        if (!stateDirReady || !pending) {
            return;
        }
        pending = false;
        lastWritten = JSON.stringify(overrides, null, 2) + "\n";
        file.setText(lastWritten);
    }

    Process {
        command: ["mkdir", "-p", root.stateDir]
        running: true
        onExited: {
            root.stateDirReady = true;
            root.flush();
        }
    }

    FileView {
        id: file

        path: root.overridesPath
        atomicWrites: true
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoadFailed: root.overrides = ({})
        onLoaded: {
            if (text() === root.lastWritten) {
                return;
            }
            try {
                root.overrides = JSON.parse(text());
            } catch (e) {
                console.warn("Fx: invalid " + root.overridesPath + ": " + e);
                root.overrides = {};
            }
        }
    }

    // On battery the GPU effects go, back on mains they return. Acts on the transition only, so a
    // preset picked by hand holds until the power source changes.
    Connections {
        target: UPower

        function onOnBatteryChanged() {
            if (root.batteryLow) {
                root.setPreset(UPower.onBattery ? "low" : "full");
            }
        }
    }

    // Re-apply the compositor blur state for the effective preset at startup: sway's reload sets
    // 'blur enable' from theme.conf, which would silently undo a saved 'low' preset.
    Component.onCompleted: {
        if (batteryLow && UPower.onBattery && preset !== "low") {
            setPreset("low");
        }
        Quickshell.execDetached(["swaymsg", "blur", preset === "full" ? "enable" : "disable"]);
    }
}
