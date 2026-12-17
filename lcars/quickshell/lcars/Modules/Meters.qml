import Quickshell
import QtQuick
import QtQuick.Layouts
import Quickshell.Io
import "../Sidebar"
import "../Sidebar/Sensors.js" as Sensors
import "../Sidebar/GpuLoad.js" as GpuLoad
import "Format.js" as Format
import "../Popups"
import ".."
import "../Frame/Rows.js" as Rows

// CPU, MEM and TEMP gauges stacked as three cells; clicking one opens its card: the 10-minute history
// graph, then for CPU the per-thread load list and for TEMP every sensor plus the fan speed graph.
// TEMP is left out on a machine without a CPU temperature sensor that SystemStats knows.
// Two more are shown only when named: GPU, the busy percentage of the card GpuStats reads, whose
// card has a tab each for usage, temperature, and memory, and which is not `available` without
// such a card; and LOAD, the one-minute load average with the uptime in short, on a scale up to the
// `load.critical` token times the CPU threads, coloured by the five-minute average past `load.warn`
// and `load.critical` times the threads, whose card lists the averages, the threads, and the uptime.
// Every history of a block's metrics fills from its start, the GPU's while GpuStats is read, which
// is while the GPU cell or its card shows.
// The card can be pinned (PopupState kind "meters"): it then stays open, a click on another cell
// switches its metric, and a click on the cell of the metric it shows, or on its pin, closes and
// unpins it.
// fill colours the first cell; the rest continue down the sidebar rotation.
// `only` ("meters:cpu" in modules.json) shows that one metric's cell. A block is not `available`
// with no cell to show, such as "temp" without the sensor. Meters blocks on one screen open one
// card at a time between them. A moved card (PopupState.spot("meters")) is the card of the block it
// was moved from, wherever it lies; the other blocks' cards stay hidden until it is unpinned.
// On a strip it shows each metric's name and reading, and the level of a lone one. A click on the
// block as a whole, as on a strip, opens or closes the card of its first metric.
Item {
    id: root

    property color fill
    property string only    // "cpu", "mem", "temp", "gpu", or "load"; empty for the first three
    property string shownKey
    readonly property var screen: QsWindow.window?.screen ?? null
    readonly property real tempMax: 100     // top of the TEMP gauge and graph
    readonly property real tempWarn: 85
    readonly property real tempCrit: 95
    readonly property int sampleMs: 2000
    readonly property var metrics: allMetrics.filter(m => (m.key !== "temp" || !SystemStats.tempMissing) && (m.key !== "gpu" || GpuStats.dir !== "")
        && (only === "" || m.key === only))
    readonly property bool available: metrics.length > 0
    readonly property bool withGpu: only === "gpu"
    readonly property bool withLoad: only === "load"
    // Whether the GPU is read for this block: while its cell or its card shows.
    readonly property bool wantsGpu: withGpu && metrics.length > 0 && (visible || popup.isOpen)
    // Whether the uptime is read for this block: while its cell or its card shows.
    readonly property bool showsLoad: withLoad && (visible || popup.isOpen)
    readonly property var gpuTemp: withGpu ? GpuLoad.tempRules(GpuStats.tempLimit, tempWarn, tempCrit, tempMax) : null
    readonly property var loadScale: withLoad ? GpuLoad.loadScale(SystemStats.threadsKnown ? SystemStats.threads : 0, Theme.lookup("load", "warn", null), Theme.lookup("load", "critical", null)) : null
    property real uptime: NaN
    readonly property var allMetrics: [
        {
            "key": "cpu",
            "name": "CPU",
            "unit": "%",
            "min": 0,
            "max": 100,
            "warn": NaN,                        // full load is normal; no rules, no colour change
            "crit": NaN,
            "view": "cores",
            "history": cpuHistory
        },
        {
            "key": "mem",
            "name": "MEM",
            "unit": "%",
            "min": 0,
            "max": 100,
            "warn": 70,
            "crit": 90,
            "view": "graph",
            "history": memHistory
        },
        {
            "key": "temp",
            "name": "TEMP",
            "unit": "°C",
            "min": 20,
            "max": root.tempMax,
            "warn": root.tempWarn,
            "crit": root.tempCrit,
            "view": "sensors",
            "history": tempHistory
        }
    ].concat(withGpu ? [gpuMetric] : [], withLoad ? [loadMetric] : [])
    readonly property var gpuMetric: !withGpu ? null : {
        "key": "gpu",
        "name": "GPU",
        "unit": "%",
        "min": 0,
        "max": 100,
        "warn": NaN,                        // as for the CPU
        "crit": NaN,
        "view": "graph",
        "history": gpuHistory,
        "tabs": [
            {
                "key": "usage",
                "name": "USAGE",
                "unit": "%",
                "min": 0,
                "max": 100,
                "warn": NaN,
                "crit": NaN,
                "history": gpuHistory
            },
            {
                "key": "temp",
                "name": "TEMP",
                "unit": "°C",
                "min": 20,
                "max": root.gpuTemp.max,
                "warn": root.gpuTemp.warn,
                "crit": root.gpuTemp.crit,
                "history": gpuTempHistory
            },
            {
                "key": "memory",
                "name": "MEMORY",
                "unit": " GiB",
                "decimals": 1,
                "min": 0,
                "max": isFinite(GpuStats.memTotal) ? GpuLoad.gib(GpuStats.memTotal) : 1,
                "warn": NaN,
                "crit": NaN,
                "history": gpuMemHistory
            }
        ]
    }
    readonly property var loadMetric: !withLoad ? null : {
        "key": "load",
        "name": "LOAD",
        "unit": "",
        "decimals": 1,
        "min": 0,
        "max": root.loadScale.max,
        "plotMax": 1.25 * root.loadScale.max,     // above the critical rule, so that it shows
        "warn": root.loadScale.warn,
        "crit": root.loadScale.crit,
        "alarm": "load5",
        "view": "graph",
        "history": loadHistory
    }
    // A block with no metric to show, such as "gpu" before its card is found, still hands its card one,
    // which it never opens.
    readonly property var shownMetric: metrics.find(m => m.key === shownKey) ?? metrics[0] ?? allMetrics.find(m => m.key === only) ?? allMetrics[0]
    readonly property string line: metrics.map(m => Theme.relabel(m.name) + " " + GpuLoad.reading(valueOf(m.key), m.decimals ?? 0, m.unit)).join("  ")
    readonly property real level: metrics.length === 1 ? GpuLoad.level(valueOf(metrics[0].key), metrics[0].max) : NaN
    // What the card lists under its graph, for the metric it shows.
    readonly property var facts: {
        if (shownKey === "load") {
            return [
                { "label": "1 MIN", "value": SystemStats.load.toFixed(2) },
                { "label": "THREADS", "value": SystemStats.threadsKnown ? String(SystemStats.threads) : "--" },
                { "label": "5 MIN", "value": SystemStats.load5.toFixed(2) },
                { "label": "UP", "value": Format.formatUptime(uptime) },
                { "label": "15 MIN", "value": SystemStats.load15.toFixed(2) },
                { "label": "SINCE", "value": isFinite(uptime) ? Qt.formatDateTime(new Date(Date.now() - 1000 * uptime), "yyyy-MM-dd HH:mm") : "--" }
            ];
        }
        if (shownKey === "gpu") {
            return [
                { "label": "MEMORY", "value": GpuLoad.reading(GpuLoad.gib(GpuStats.memUsed), 1, "") + " / " + GpuLoad.reading(GpuLoad.gib(GpuStats.memTotal), 1, " GiB") },
                { "label": "TEMP RULES", "value": Math.round(gpuTemp.warn) + " / " + Math.round(gpuTemp.crit) + "°C" }
            ];
        }
        return [];
    }

    signal clicked()

    // The reading of the metric or average named `key`.
    function valueOf(key) {
        return key === "gpu" ? GpuStats.busy : SystemStats[key];
    }
    readonly property var graphCard: popup      // its card, which another screen's copy of a moved card reads

    function show(key) {
        const index = metrics.findIndex(m => m.key === key);
        if (index >= 0) {
            // The cells beside this block in its row stay clickable too, and in a sidebar the rows
            // of meters that stand together with it.
            const origin = mapToItem(null, 0, 0);
            const span = Rows.span(root);
            const side = span.mapToItem(null, 0, 0);
            const listed = block => block !== root && block.visible && block.screen === root.screen && Rows.stripPop(block) === null;
            const near = Rows.stripPop(root) !== null ? [] : PopupState.blocks("meters").filter(listed)
                .filter(block => Rows.span(block).mapToItem(null, 0, 0).x === side.x)
                .map(block => ({ "y": block.mapToItem(null, 0, 0).y, "height": block.height }));
            const open = Rows.stretch({ "y": origin.y, "height": height }, near, 2 * Theme.geometry("g"));
            popup.cutout = Qt.rect(side.x, open.y, span.width, open.height);
            popup.anchorItem = cells.itemAt(index);
            shownKey = key;
            PopupState.blocks("meters").filter(block => block !== root && block.screen === root.screen).forEach(block => block.hide());
        }
    }

    function hide() {
        shownKey = "";
    }

    // Pins the card, opening it on the first metric if none is shown. The pin is set first, so
    // that a card opened here appears on its pinned layer: a layer asked for in the same moment as
    // the window appears is not applied.
    function pin() {
        PopupState.setPinned("meters", true);
        if (shownKey === "" && metrics.length > 0) {
            show(metrics[0].key);
        }
    }

    function toggle(key) {
        if (shownKey === key) {
            hide();
        } else {
            show(key);
        }
    }

    implicitHeight: column.implicitHeight
    onClicked: toggle(metrics[0]?.key ?? "")

    // A closed card is never pinned. The pin is one for every meters block, so it goes only
    // when the last of their cards has closed. The screen's open metric is noted for a block that
    // takes this one's place.
    onShownKeyChanged: {
        if (shownKey !== "" || !PopupState.blocks("meters").some(block => block !== root && block.screen === root.screen && block.shownKey !== "")) {
            PopupState.remember("meters", root.screen?.name ?? "", shownKey);
        }
        if (shownKey === "" && PopupState.spot("meters")?.block === root) {
            PopupState.drop("meters");
        }
        if (shownKey === "" && !PopupState.blocks("meters").some(block => block !== root && block.shownKey !== "")) {
            PopupState.setPinned("meters", false);
        }
    }

    HistoryBuffer {
        id: cpuHistory
    }

    HistoryBuffer {
        id: memHistory
    }

    HistoryBuffer {
        id: tempHistory
    }

    HistoryBuffer {
        id: fanHistory
    }

    HistoryBuffer {
        id: gpuHistory
    }

    HistoryBuffer {
        id: gpuTempHistory
    }

    HistoryBuffer {
        id: gpuMemHistory
    }

    HistoryBuffer {
        id: loadHistory
    }

    onWantsGpuChanged: GpuStats.hold(root, wantsGpu)
    onShowsLoadChanged: {
        if (showsLoad) {
            uptimeFile.reload();
        }
    }

    // A reading not yet taken is not added, so a history holds numbers only.
    Timer {
        interval: root.sampleMs
        running: true
        repeat: true
        onTriggered: {
            cpuHistory.push(SystemStats.cpu);
            memHistory.push(SystemStats.mem);
            tempHistory.push(SystemStats.temp);
            const graphed = Sensors.graphed(SystemStats.fans);
            if (graphed) {
                fanHistory.push(graphed.value);
            }
            if (root.wantsGpu) {
                if (isFinite(GpuStats.busy)) {
                    gpuHistory.push(GpuStats.busy);
                }
                if (isFinite(GpuStats.temp)) {
                    gpuTempHistory.push(GpuStats.temp);
                }
                if (isFinite(GpuStats.memUsed)) {
                    gpuMemHistory.push(GpuLoad.gib(GpuStats.memUsed));
                }
            }
            if (root.withLoad) {
                loadHistory.push(SystemStats.load);
                if (root.showsLoad) {
                    uptimeFile.reload();
                }
            }
        }
    }

    FileView {
        id: uptimeFile

        path: root.withLoad ? "/proc/uptime" : ""
        onLoaded: root.uptime = GpuLoad.uptime(text())
    }

    ColumnLayout {
        id: column

        width: parent.width
        height: parent.height       // as tall as a row may make the block, its cells sharing the extra
        spacing: Theme.geometry("g")

        Repeater {
            id: cells

            model: root.metrics

            MeterCell {
                required property var modelData
                required property int index
                readonly property real value: root.valueOf(modelData.key)

                function toLevel(reading) {
                    return 100 * reading / modelData.max;
                }

                name: modelData.name
                baseFill: index === 0 ? root.fill : Surge.sideColor(index)
                level: GpuLoad.level(value, modelData.max)
                alarmLevel: modelData.alarm ? toLevel(root.valueOf(modelData.alarm)) : level
                warnAt: toLevel(modelData.warn)
                critAt: toLevel(modelData.crit)
                reading: GpuLoad.reading(value, modelData.decimals ?? 0, modelData.unit)
                note: modelData.key === "load" ? GpuLoad.upShort(root.uptime) : ""
                hoverable: true
                cracked: index === 0          // conduit themes: the first gauge's screen is always broken
                Layout.fillWidth: true
                Layout.fillHeight: true
                onClicked: root.toggle(modelData.key)
            }
        }
    }

    // Fed only while open, so its lists change nothing while it is hidden.
    MeterGraphPopup {
        id: popup

        readonly property bool isOpen: root.shownKey !== ""

        screen: root.QsWindow.window?.screen ?? null
        block: root
        metric: root.shownMetric
        cores: isOpen ? SystemStats.cores : []
        coreTotal: SystemStats.cpu
        temps: isOpen ? SystemStats.temps : []
        fans: isOpen ? SystemStats.fans : []
        fan: Sensors.graphed(SystemStats.fans)
        fanHistory: fanHistory
        facts: isOpen ? root.facts : []
        sampleSeconds: root.sampleMs / 1000
        visible: isOpen && (PopupState.spot("meters") === null || PopupState.origin("meters") === root && PopupState.showsOn("meters", root.screen))
        pinned: PopupState.isPinned("meters")
        onDismissed: root.hide()
        onPinToggled: {
            if (pinned) {
                root.hide();
            } else {
                PopupState.setPinned("meters", true);
            }
        }
    }

    // Known to the shell's `meters` IPC target, which opens a card on the newest meters block. A
    // moved card whose block this one replaces, as when the sidebar is laid out again, opens here.
    // So does a pinned card whose block has gone, as when that block is pulled to another list and
    // made anew there: the card of its screen when this block is on that screen, or, when no card
    // of the pin is left on any screen, the card of another.
    Component.onCompleted: {
        PopupState.register("meters", root);
        if (showsLoad) {
            uptimeFile.reload();
        }
        if (wantsGpu) {
            GpuStats.hold(root, true);
        }
        if (PopupState.spot("meters") !== null || PopupState.isPinned("meters")) {
            takeOver.start();
        }
    }

    // A change of the lists may take away the block of a pinned card and leave this one to hold it.
    readonly property var lists: Slots.lists()
    onListsChanged: {
        if (PopupState.isPinned("meters")) {
            takeOver.restart();
        }
    }

    // Opens the moved card once the block this one replaces has gone and it has been handed here, or
    // once its block has gone with none made to replace it and this is the newest block that has its
    // metric (else the newest), which then takes it over; or a pinned card that no block shows any
    // more, on the newest block that has its metric, on the card's screen or, when no card of the pin
    // shows on any screen, on any.
    Timer {
        id: takeOver

        interval: 600
        onTriggered: {
            if (root.shownKey !== "") {
                return;
            }
            const spot = PopupState.spot("meters");
            if (spot !== null) {
                const shared = PopupState.view("meters", "metric");
                const all = PopupState.blocks("meters");
                const orphan = !PopupState.alive(spot.block) && (all.find(block => block.metrics.some(m => m.key === shared)) ?? all[0]) === root;
                if (spot.block === root || orphan) {
                    if (orphan) {
                        PopupState.register("meters", root);     // hands the card here
                    }
                    // The metric the card showed, or this block's first when it has not that one.
                    root.show(root.metrics.some(m => m.key === shared) ? shared : root.metrics[0]?.key ?? "");
                }
                return;
            }
            if (!PopupState.isPinned("meters")) {
                return;
            }
            const all = PopupState.blocks("meters");
            const noted = PopupState.remembered("meters");
            const lost = Object.keys(noted).filter(name => noted[name] !== "" && !all.some(block => block.screen?.name === name && block.shownKey !== ""));
            const here = root.screen?.name ?? "";
            const from = lost.indexOf(here) >= 0 ? here : all.some(block => block.shownKey !== "") ? "" : lost[0] ?? "";
            if (from === "") {
                return;
            }
            const key = noted[from];
            const heirs = from === here ? all.filter(block => block.screen === root.screen) : all;
            if (heirs.find(block => block.metrics.some(m => m.key === key)) === root) {
                if (from !== here) {
                    PopupState.remember("meters", from, "");
                }
                root.show(key);
            }
        }
    }
}
