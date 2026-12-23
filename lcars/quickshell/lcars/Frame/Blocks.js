.pragma library

// The blocks a layout can name: the set's own, in the catalog below, and any other name as a
// block of the user's own, a file in Modules/ that an overlay lays over the theme. Plain
// JavaScript that touches no QML type, so tests/test_rows.py can run it with node.

// By name: `source`, the block's file as seen from Frame/; `color`, the property its colour goes
// to, else `fill`; `argProperty`, the property that what follows the colon goes to; `fills`, a
// block that takes the height a sidebar has left; `strip: false`, one not made for a strip.
const catalog = {
    "battery": { "source": "../Modules/Battery.qml", "color": "calm" },
    "notify": { "source": "../Modules/Notify.qml" },
    "privacy": { "source": "../Modules/Privacy.qml", "color": "slotFill" },
    "audio": { "source": "../Modules/Audio.qml" },
    "bluetooth": { "source": "../Modules/Bluetooth.qml" },
    "spectrum": { "source": "../Modules/Spectrum.qml", "strip": false },
    "meters": { "source": "../Modules/Meters.qml", "argProperty": "only" },
    "net": { "source": "../Modules/Net.qml" },
    "tray": { "source": "../Modules/Tray.qml" },
    "actions": { "source": "../Modules/Actions.qml" },
    "weather": { "source": "../Modules/Weather.qml" },
    "disks": { "source": "../Modules/Disks.qml" },
    "todo": { "source": "../Modules/Todo.qml" },
    "agents": { "source": "../Modules/Agents.qml" },
    "awake": { "source": "../Modules/Awake.qml", "color": "calm" },
    "units": { "source": "../Modules/Units.qml", "color": "calm" },
    "timer": { "source": "../Modules/Countdown.qml", "color": "calm", "argProperty": "which" },
    "stopwatch": { "source": "../Modules/Stopwatch.qml", "color": "calm" },
    "backlight": { "source": "../Modules/Backlight.qml", "color": "calm" },
    "windows": { "source": "../Modules/Windows.qml", "argProperty": "mode" },
    "updates": { "source": "../Modules/Updates.qml", "color": "calm" },
    "phone": { "source": "../Modules/Phone.qml", "color": "calm" },
    "pipelines": { "source": "../Modules/Pipelines.qml", "color": "calm" },
    "readout": { "source": "../Modules/Readout.qml", "argProperty": "key" },
    "cascade": { "source": "../Modules/Cascade.qml", "fills": true, "argProperty": "mode", "strip": false }
};

// What a host needs to know of the block called `name`: the catalog's entry, or for any other
// name the user's own block of that name, marked `own`. Its file is Modules/<Name>.qml, the name
// with each dash-separated word capitalised and the dashes dropped: "disk-io" is Modules/DiskIo.qml.
// Null for a name that could not be a file's: anything but lower-case letters, digits, and single
// dashes, starting with a letter.
function describe(name) {
    if (Object.prototype.hasOwnProperty.call(catalog, name)) {
        return catalog[name];
    }
    if (!/^[a-z][a-z0-9]*(-[a-z0-9]+)*$/.test(name)) {
        return null;
    }
    return {
        "source": "../Modules/" + name.split("-").map(word => word[0].toUpperCase() + word.slice(1)).join("") + ".qml",
        "own": true
    };
}

// The names of the set's blocks that are not made for a strip.
function stripless() {
    return Object.keys(catalog).filter(name => catalog[name].strip === false);
}
