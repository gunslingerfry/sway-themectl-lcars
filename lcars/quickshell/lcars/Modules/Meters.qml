import Quickshell
import QtQuick
import QtQuick.Layouts
import "../Sidebar"
import "../Sidebar/Sensors.js" as Sensors
import "../Popups"
import ".."
import "../Frame/Rows.js" as Rows

// CPU, MEM and TEMP gauges stacked as three cells; clicking one opens its card: the 10-minute history
// graph, then for CPU the per-thread load list and for TEMP every sensor plus the fan speed graph.
// TEMP is left out on a machine without a CPU temperature sensor that SystemStats knows.
// The card can be pinned (PopupState kind "meters"): it then stays open, a click on another cell
// switches its metric, and a click on the cell of the metric it shows closes and unpins it.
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
    property string only    // "cpu", "mem", or "temp"; empty for all three
    property string shownKey
    readonly property var screen: QsWindow.window?.screen ?? null
    readonly property real tempMax: 100     // top of the TEMP gauge and graph
    readonly property int sampleMs: 2000
    readonly property var metrics: allMetrics.filter(m => (m.key !== "temp" || !SystemStats.tempMissing) && (only === "" || m.key === only))
    readonly property bool available: metrics.length > 0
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
            "warn": 85,
            "crit": 95,
            "view": "sensors",
            "history": tempHistory
        }
    ]
    readonly property var shownMetric: metrics.find(m => m.key === shownKey) ?? metrics[0]
    readonly property string line: metrics.map(m => Theme.relabel(m.name) + " " + Math.round(SystemStats[m.key]) + m.unit).join("  ")
    readonly property real level: metrics.length === 1 ? 100 * SystemStats[metrics[0].key] / metrics[0].max : NaN

    signal clicked()
    readonly property var graphCard: popup      // its card, which another screen's copy of a moved card reads

    function show(key) {
        const index = metrics.findIndex(m => m.key === key);
        if (index >= 0) {
            // The cells beside this block in its row stay clickable too.
            const origin = mapToItem(null, 0, 0);
            const span = Rows.span(root);
            const side = span.mapToItem(null, 0, 0);
            popup.cutout = Qt.rect(side.x, origin.y, span.width, height);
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
        }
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
                readonly property real value: SystemStats[modelData.key]

                function toLevel(reading) {
                    return 100 * reading / modelData.max;
                }

                name: modelData.name
                baseFill: index === 0 ? root.fill : Surge.sideColor(index)
                level: toLevel(value)
                warnAt: toLevel(modelData.warn)
                critAt: toLevel(modelData.crit)
                reading: Math.round(value) + modelData.unit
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
        sampleSeconds: root.sampleMs / 1000
        visible: isOpen && (PopupState.spot("meters") === null || PopupState.origin("meters") === root && PopupState.showsOn("meters", root.screen))
        pinned: PopupState.isPinned("meters")
        onDismissed: root.hide()
        onPinToggled: PopupState.setPinned("meters", !pinned)
    }

    // Known to the shell's `meters` IPC target, which opens a card on the newest meters block. A
    // moved card whose block this one replaces, as when the sidebar is laid out again, opens here.
    // So does a pinned card whose block has gone, as when that block is pulled to another list and
    // made anew there: the card of its screen when this block is on that screen, or, when no card
    // of the pin is left on any screen, the card of another.
    Component.onCompleted: {
        PopupState.register("meters", root);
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

    // Opens the moved card once the block this one replaces has gone and it has been handed here;
    // or a pinned card that no block shows any more, on the newest block that has its metric, on
    // the card's screen or, when no card of the pin shows on any screen, on any.
    Timer {
        id: takeOver

        interval: 600
        onTriggered: {
            if (root.shownKey !== "") {
                return;
            }
            if (PopupState.spot("meters") !== null) {
                if (PopupState.spot("meters").block === root) {
                    root.show(PopupState.view("meters", "metric") ?? root.metrics[0]?.key ?? "");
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
