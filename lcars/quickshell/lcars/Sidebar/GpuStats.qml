pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import "GpuLoad.js" as GpuLoad

// Readings of one GPU, shared by every GPU meter: of the amdgpu cards, the one with the most memory
// of its own (GpuLoad.pickCard()); other drivers are not read. `dir` stays "" until a card is found.
// It reads only while something holds it (hold()). busy is the mean of the card's busy percentage,
// sampled every 200 ms, over each 2 s tick, NaN for a tick without a sample; temp (degrees C) and
// memUsed (bytes) are read on that tick. A card that its driver has put to sleep is not read, so
// that reading never wakes it: it counts as idle, and temp and memUsed keep their last values. NaN
// stands for no reading yet; busy, temp, and memUsed go back to NaN when the last holder lets go.
// memTotal (bytes) and tempLimit (degrees C, the card's own critical limit, NaN without one) are
// read once.
Singleton {
    id: root

    property string dir                 // the card's device directory, "" for none
    property string hwmon               // its hwmon directory, "" for none
    property real memTotal: NaN
    property real tempLimit: NaN
    property bool limitRead: false
    property real busy: NaN
    property real temp: NaN
    property real memUsed: NaN
    property bool asleep: false
    property var holders: []
    property var samples: []            // busy percentages since the last tick
    readonly property bool sampling: holders.length > 0 && dir !== ""

    // Holds the readings for `owner` while `on`, or lets them go. An owner that has been destroyed
    // lets go by itself within a tick.
    function hold(owner, on) {
        const others = holders.filter(h => h !== owner && alive(h));
        holders = on ? others.concat([owner]) : others;
        if (holders.length === 0) {
            samples = [];
            busy = NaN;
            temp = NaN;
            memUsed = NaN;
        }
    }

    function alive(owner) {
        try {
            return owner !== null && owner !== undefined && owner.visible !== undefined;
        } catch (e) {
            return false;
        }
    }

    function sample(value) {
        if (isFinite(value)) {
            samples.push(value);
        }
    }

    function tick() {
        if (holders.some(h => !alive(h))) {
            hold(null, false);      // lets the holders that have gone go
            if (holders.length === 0) {
                return;
            }
        }
        const mean = GpuLoad.mean(samples);
        samples = [];
        busy = mean;
        if (asleep) {
            return;
        }
        if (hwmon !== "") {
            tempFile.reload();
            if (!limitRead) {
                limitFile.reload();
            }
        }
        usedFile.reload();
    }

    Timer {
        interval: 200
        running: root.sampling
        repeat: true
        triggeredOnStart: true
        onTriggered: statusFile.reload()
    }

    Timer {
        interval: 2000
        running: root.sampling
        repeat: true
        onTriggered: root.tick()
    }

    // The card is read only after its power state says it is awake. A card without runtime power
    // management has no such file, and is always awake.
    FileView {
        id: statusFile

        path: root.dir !== "" ? root.dir + "/power/runtime_status" : ""
        printErrors: false
        onLoaded: {
            root.asleep = !GpuLoad.awake(text());
            if (root.asleep) {
                root.sample(0);
            } else {
                busyFile.reload();
            }
        }
        onLoadFailed: {
            root.asleep = false;
            busyFile.reload();
        }
    }

    FileView {
        id: busyFile

        path: root.dir !== "" ? root.dir + "/gpu_busy_percent" : ""
        printErrors: false
        onLoaded: root.sample(GpuLoad.number(text()))
    }

    FileView {
        id: tempFile

        path: root.hwmon !== "" ? root.hwmon + "/temp1_input" : ""
        printErrors: false
        onLoaded: {
            const value = GpuLoad.celsius(text());
            if (isFinite(value)) {
                root.temp = value;
            }
        }
    }

    FileView {
        id: limitFile

        path: root.hwmon !== "" ? root.hwmon + "/temp1_crit" : ""
        printErrors: false
        onLoaded: {
            root.tempLimit = GpuLoad.celsius(text());
            root.limitRead = true;
        }
        onLoadFailed: root.limitRead = true
    }

    FileView {
        id: usedFile

        path: root.dir !== "" ? root.dir + "/mem_info_vram_used" : ""
        printErrors: false
        onLoaded: {
            const value = GpuLoad.number(text());
            if (isFinite(value)) {
                root.memUsed = value;
            }
        }
    }

    // One line per DRM card: its device directory, its driver, and for an amdgpu card its memory
    // and hwmon directory. Only files that hold no state of the card's are read here.
    Process {
        running: true
        command: ["sh", "-c", `
            for card in /sys/class/drm/card[0-9]*; do
                case "\${card##*/}" in *-*) continue ;; esac
                dir=$card/device
                driver=$(readlink "$dir/driver" 2>/dev/null)
                driver=\${driver##*/}
                total= hwmon=
                if [ "$driver" = amdgpu ]; then
                    { read -r total < "$dir/mem_info_vram_total"; } 2>/dev/null
                    for one in "$dir"/hwmon/hwmon*; do
                        [ -d "$one" ] && { hwmon=$one; break; }
                    done
                fi
                printf '%s\t%s\t%s\t%s\n' "$dir" "$driver" "$total" "$hwmon"
            done`]
        stdout: StdioCollector {
            onStreamFinished: {
                const card = GpuLoad.pickCard(text);
                if (card !== null) {
                    root.hwmon = card.hwmon;
                    root.memTotal = card.memTotal;
                    root.dir = card.dir;
                }
            }
        }
    }
}
