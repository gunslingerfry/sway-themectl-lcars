import QtQuick
import Quickshell.Io
import ".."
import "../Modules/Format.js" as Format

// Host counters, refreshed every 2 s: load, amdgpu busy / temperature / VRAM, and uptime.
// Missing sources read "--"; the GPU rows are left out on a machine without an amdgpu card.
// (Network throughput lives in the NET block on the other sidebar.)
ReadoutList {
    id: root

    property string gpuDir
    property string gpuTempPath
    property int cores: 1
    property bool resolved: false
    property var load: []
    property var gpu: []
    property real uptime: NaN

    readonly property int pollMs: 2000
    readonly property real tempWarnAt: 80
    readonly property real tempCritAt: 90
    readonly property color normal: Theme.role("text_label")
    readonly property real gpuTemp: Number(gpu[1]) / 1000
    readonly property bool gpuMissing: resolved && gpuDir === ""

    function number(value) {
        return value === undefined || value === "-" ? NaN : Number(value);
    }

    function percent(value) {
        return isNaN(value) ? "--" : Math.round(value) + "%";
    }

    function entry(label, value, color) {
        return {
            "label": label,
            "values": [value],
            "labelColor": Theme.color("lilac"),
            "valueColor": color || normal
        };
    }

    function tempTone(celsius) {
        return celsius >= tempCritAt ? Theme.role("urgent") : celsius >= tempWarnAt ? Theme.role("warning") : normal;
    }


    function parseResolved(text) {
        for (const line of text.split("\n")) {
            const [key, value] = line.split("=");
            if (key === "dev") {
                gpuDir = value;
            } else if (key === "temp") {
                gpuTempPath = value;
            } else if (key === "cores") {
                cores = Number(value) || 1;
            }
        }
        resolved = true;
    }


    function parsePoll(text) {
        for (const line of text.split("\n")) {
            const [tag, ...rest] = line.trim().split(/\s+/);
            if (tag === "@load") {
                load = rest.slice(0, 3);
            } else if (tag === "@up") {
                uptime = number(rest[0]);
            } else if (tag === "@gpu") {
                gpu = rest;
            }
        }
    }

    figureChars: 0
    entries: [
        entry("LOAD", load.length === 3 ? load.join(" ") : "--", Number(load[0]) >= cores ? Theme.role("warning") : normal)
    ].concat(gpuMissing ? [] : [
        entry("GPU", percent(number(gpu[0]))),
        entry("GPU TEMP", isNaN(gpuTemp) ? "--" : Math.round(gpuTemp) + "°C", tempTone(gpuTemp)),
        entry("VRAM", isNaN(number(gpu[2])) || isNaN(number(gpu[3])) ? "--" : Format.formatGiB(number(gpu[2])) + "/" + Format.formatGiB(number(gpu[3])) + " GB")
    ], [
        entry("UPTIME", Format.formatUptime(uptime))
    ])

    Timer {
        interval: root.pollMs
        running: root.visible && root.resolved && root.rows > 0
        repeat: true
        triggeredOnStart: true
        onTriggered: poll.running = true
    }



    // Finds the amdgpu card (one with gpu_busy_percent and an amdgpu hwmon) and the core count, once.
    Process {
        running: true
        command: ["sh", "-c", `
            for dir in /sys/class/drm/card?/device; do
                [ -r "$dir/gpu_busy_percent" ] || continue
                for hwmon in "$dir"/hwmon/hwmon*; do
                    read -r name 2>/dev/null < "$hwmon/name"
                    [ "$name" = amdgpu ] || continue
                    echo "dev=$dir"
                    echo "temp=$hwmon/temp1_input"
                    break 2
                done
            done
            echo "cores=$(nproc)"`]
        stdout: StdioCollector {
            onStreamFinished: root.parseResolved(text)
        }
    }

    // One tagged block of all counters per poll; missing GPU files read "-".
    Process {
        id: poll

        command: ["sh", "-c", `
            read -r line < /proc/loadavg; echo "@load $line"
            read -r line < /proc/uptime; echo "@up $line"
            gpu=@gpu
            for file in "$1/gpu_busy_percent" "$2" "$1/mem_info_vram_used" "$1/mem_info_vram_total"; do
                value=
                read -r value 2>/dev/null < "$file"
                gpu="$gpu \${value:--}"
            done
            echo "$gpu"`, "sh", root.gpuDir, root.gpuTempPath]
        stdout: StdioCollector {
            onStreamFinished: root.parsePoll(text)
        }
    }
}
