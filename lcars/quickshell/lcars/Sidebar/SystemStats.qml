pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import ".."
import "CoreUsage.js" as CoreUsage
import "Sensors.js" as Sensors
import "GpuLoad.js" as GpuLoad

// Polled host readings, shared by every consumer. cpu, mem and disk are percentages; temp is degrees C;
// cores is the busy percentage of each CPU thread, empty until the second sample; temps and fans are
// every hwmon sensor as { label, value } (degrees C) and { label, value, max } (rpm), named by the
// `sensors` token (see Sensors.js). load is the one-minute load average and threads the CPU thread
// count, for anything that should follow effort without flicker; load5 and load15 are the five and
// fifteen minute averages. threads is 1 until the first sample, which sets threadsKnown.
// temp comes from k10temp (AMD) or coretemp (Intel); tempMissing turns true when neither is there.
// Everything is read on a 2 s tick except the disk, which changes slowly (30 s).
Singleton {
    id: root

    property real cpu: 0
    property real load: 0
    property real load5: 0
    property real load15: 0
    property int threads: 1
    readonly property bool threadsKnown: (lastCpu?.length ?? 0) > 1
    property real mem: 0
    property real temp: 0
    property real disk: 0
    property string tempPath
    property bool tempResolved: false
    readonly property bool tempMissing: tempResolved && tempPath === ""
    property var cores: []
    property var temps: []
    property var fans: []
    property var lastCpu: null

    function parseCpu(text) {
        const sample = CoreUsage.parse(text);
        if (lastCpu && lastCpu.length === sample.length) {
            const busy = CoreUsage.busy(lastCpu, sample);
            cpu = busy[0];
            cores = busy.slice(1);
        }
        threads = Math.max(1, sample.length - 1);
        lastCpu = sample;
    }

    function parseMem(text) {
        const kb = key => Number(text.match(new RegExp(key + ":\\s+(\\d+)"))[1]);
        mem = 100 * (1 - kb("MemAvailable") / kb("MemTotal"));
    }

    function parseDisk(text) {
        const row = text.trim().split("\n")[1];
        disk = row ? parseFloat(row.trim().split(/\s+/)[4]) : 0;
    }

    Timer {
        interval: 2000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: {
            stat.reload();
            meminfo.reload();
            if (root.tempPath !== "") {
                tempFile.reload();
            }
            loadavg.reload();
            hwmon.running = true;
        }
    }

    Timer {
        interval: 30000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: df.running = true
    }

    FileView {
        id: stat

        path: "/proc/stat"
        onLoaded: root.parseCpu(text())
    }

    FileView {
        id: meminfo

        path: "/proc/meminfo"
        onLoaded: root.parseMem(text())
    }

    FileView {
        id: loadavg

        path: "/proc/loadavg"
        onLoaded: {
            const loads = GpuLoad.loads(text());
            root.load = loads[0] || 0;
            root.load5 = loads[1] || 0;
            root.load15 = loads[2] || 0;
        }
    }

    FileView {
        id: tempFile

        path: root.tempPath
        onLoaded: root.temp = Number(text()) / 1000
    }

    // Finds the CPU temperature input: k10temp's Tccd1, else coretemp's package sensor, else the
    // chip's first input. Prints nothing when the machine has neither chip.
    Process {
        running: true
        command: ["sh", "-c", `
            for dir in /sys/class/hwmon/hwmon*; do
                case "$(cat "$dir/name" 2>/dev/null)" in
                    k10temp) want=Tccd1 ;;
                    coretemp) want="Package id 0" ;;
                    *) continue ;;
                esac
                for label in "$dir"/temp*_label; do
                    [ "$(cat "$label" 2>/dev/null)" = "$want" ] && { echo "\${label%_label}_input"; exit; }
                done
                [ -r "$dir/temp1_input" ] && { echo "$dir/temp1_input"; exit; }
            done`]
        stdout: StdioCollector {
            onStreamFinished: {
                root.tempPath = text.trim();
                root.tempResolved = true;
            }
        }
    }

    // One line per temperature or fan input: chip, key, label, value, max, pwm (fans only, 0-255).
    // The files are read with the shell's own `read`, so a poll is one process however many
    // sensors there are. An input the driver cannot read just now is left out.
    Process {
        id: hwmon

        command: ["sh", "-c", `
            for dir in /sys/class/hwmon/hwmon*; do
                chip=
                { read -r chip < "$dir/name"; } 2>/dev/null
                [ -n "$chip" ] || continue
                for input in "$dir"/temp*_input "$dir"/fan*_input; do
                    [ -r "$input" ] || continue
                    value=
                    { read -r value < "$input"; } 2>/dev/null
                    [ -n "$value" ] || continue
                    key=\${input##*/}
                    key=\${key%_input}
                    label= max= pwm=
                    { read -r label < "$dir/\${key}_label"; } 2>/dev/null
                    { read -r max < "$dir/\${key}_max"; } 2>/dev/null
                    { read -r pwm < "$dir/pwm\${key#fan}"; } 2>/dev/null
                    printf '%s\t%s\t%s\t%s\t%s\t%s\n' "$chip" "$key" "$label" "$value" "$max" "$pwm"
                done
            done`]
        stdout: StdioCollector {
            onStreamFinished: {
                const parsed = Sensors.parse(text, Theme.tokens.sensors);
                root.temps = parsed.temps;
                root.fans = parsed.fans;
            }
        }
    }

    Process {
        id: df

        command: ["df", "-P", "/home"]
        stdout: StdioCollector {
            onStreamFinished: root.parseDisk(text)
        }
    }
}
