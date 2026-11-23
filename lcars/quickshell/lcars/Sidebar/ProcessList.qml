import QtQuick
import Quickshell.Io
import ".."

// Busiest processes by current CPU: a header row, then NAME CPU% MEM% per process.
// CPU is top's own figure over a one-second sample; polls never overlap.
// Rows turn warning at warnAt percent CPU and urgent at critAt.
ReadoutList {
    id: root

    property var processes: []
    readonly property real warnAt: 50
    readonly property real critAt: 90
    readonly property int pollMs: 10000      // slow refresh; each reading is already a sampleSeconds average
    readonly property int sampleSeconds: 5
    readonly property real smoothing: 0.5    // weight of the new sample in the per-PID moving average
    property var smoothed: ({})              // pid -> averaged cpu
    property var sampled: []                 // every process of the last sample: { pid, name, cpu, mem }
    property string sortBy: "cpu"        // "cpu" | "mem"; a click on the list toggles it
    property bool showKernel: false      // kernel threads are listed only while set; a right click toggles it
    readonly property var header: ({
        "label": showKernel ? "PROCESS +K" : "PROCESS",
        "values": ["CPU", "MEM"],
        "labelColor": Theme.color("lilac"),
        "valueColor": Theme.color("lilac"),
        "valueColors": [sortBy === "cpu" ? Theme.role("text_label") : Theme.color("lilac"),
                        sortBy === "mem" ? Theme.role("text_label") : Theme.color("lilac")]
    })

    // Severity 0..2 for a CPU percent or a memory fraction of RAM; tones map severity to colour.
    readonly property real memWarnAt: 0.08
    readonly property real memCritAt: 0.20
    readonly property real memTotalGb: {
        const match = /MemTotal:\s+(\d+)/.exec(meminfo.text());
        return match ? Number(match[1]) / 1048576 : 0;
    }

    function cpuSeverity(cpu) {
        return cpu >= critAt ? 2 : cpu >= warnAt ? 1 : 0;
    }

    function memSeverity(fraction) {
        return fraction >= memCritAt ? 2 : fraction >= memWarnAt ? 1 : 0;
    }

    function tone(severity) {
        return severity >= 2 ? Theme.role("urgent") : severity >= 1 ? Theme.role("warning") : Theme.role("text_label");
    }

    // Rows of the last iteration in `top -b` output, located by the PID header's column names.
    // The sampling top itself is left out, and so are kernel threads unless showKernel is set.
    function parse(text, selfPid) {
        const start = text.lastIndexOf("\ntop - ");
        const lines = text.slice(start + 1).split("\n");
        const headerAt = lines.findIndex(line => /^\s*PID\s/.test(line));
        if (headerAt < 0) {
            return;
        }
        const columns = lines[headerAt].trim().split(/\s+/);
        const cpuAt = columns.indexOf("%CPU");
        const memAt = columns.indexOf("%MEM");
        const nameAt = columns.indexOf("COMMAND");
        const virtAt = columns.indexOf("VIRT");
        if (cpuAt < 0 || memAt < 0 || nameAt < 0) {
            return;
        }
        const parsed = [];
        for (const line of lines.slice(headerAt + 1)) {
            const fields = line.trim().split(/\s+/);
            const cpu = Number(fields[cpuAt]);
            if (fields.length <= nameAt || isNaN(cpu) || Number(fields[0]) === selfPid) {
                continue;
            }
            // Only a kernel thread (or a zombie) has no address space.
            if (!showKernel && virtAt >= 0 && fields[virtAt] === "0") {
                continue;
            }
            parsed.push({
                "pid": Number(fields[0]),
                "name": fields.slice(nameAt).join(" "),
                "cpu": cpu,
                "mem": Number(fields[memAt])
            });
        }
        const next = {};
        for (const proc of parsed) {
            const prev = smoothed[proc.pid];
            proc.cpu = prev === undefined ? proc.cpu : prev + smoothing * (proc.cpu - prev);
            next[proc.pid] = proc.cpu;
        }
        smoothed = next;
        sampled = parsed;
        list();
    }

    // Fills the rows from the last sample, busiest first by sortBy. The list stops where that
    // column would read 0.0.
    function list() {
        const shown = sampled.filter(proc => (sortBy === "cpu" ? proc.cpu : proc.mem / 100 * memTotalGb) >= 0.05);
        shown.sort((a, b) => b[sortBy] - a[sortBy]);
        processes = shown.slice(0, rows - 1).map(proc => {
            const cpuSev = cpuSeverity(proc.cpu);
            const memSev = memSeverity(proc.mem / 100);
            const memGb = proc.mem / 100 * memTotalGb;
            return {
                "label": proc.name,      // the row shows as much of it as its width holds
                "values": [Math.min(proc.cpu, 999.9).toFixed(1), (memGb >= 10 ? memGb.toFixed(0) : memGb.toFixed(1)) + "G"],
                "labelColor": tone(Math.max(cpuSev, memSev)),
                "valueColor": tone(0),
                "valueColors": [tone(cpuSev), tone(memSev)]
            };
        });
    }

    figureChars: 5
    entries: [header].concat(processes)

    // Each row carries its colours, so the rows are refilled when the theme changes. Without this
    // they keep the last theme's colours until the next sample, up to fifteen seconds later.
    Connections {
        target: Theme

        function onRevisionChanged() {
            root.list();
        }
    }

    FileView {
        id: meminfo

        path: "/proc/meminfo"
        blockLoading: true
    }

    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        onClicked: mouse => {
            if (mouse.button === Qt.RightButton) {
                root.showKernel = !root.showKernel;
                if (!sample.running) {
                    sample.running = true;
                }
                return;
            }
            root.sortBy = root.sortBy === "cpu" ? "mem" : "cpu";
            root.list();
        }
    }

    Timer {
        interval: root.pollMs
        running: root.visible && root.rows > 1
        repeat: true
        triggeredOnStart: true
        onTriggered: {
            if (!sample.running) {
                sample.running = true;
            }
        }
    }

    // The first iteration is a since-boot average; only the second one is read.
    Process {
        id: sample

        property int pid: 0

        command: ["top", "-b", "-n", "2", "-d", String(sampleSeconds), "-w", "512"]
        environment: ({
            "LC_ALL": "C"
        })
        onStarted: pid = processId
        stdout: StdioCollector {
            onStreamFinished: root.parse(text, sample.pid)
        }
    }
}
