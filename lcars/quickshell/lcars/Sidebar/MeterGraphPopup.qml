import Quickshell
import Quickshell.Wayland
import QtQuick
import "../Frame"
import "../Popups"
import ".."
import "History.js" as History
import "../Frame/Rows.js" as Rows

// Detail card of one metric beside the sidebar, or below a top strip's meters and above a bottom
// strip's: its history graph with summary readouts, then for a
// metric whose view is "cores" the per-thread load list fed by `cores` and `coreTotal`, and for one
// whose view is "sensors" every hwmon reading in `temps`, the speed graph of `fan` from `fanHistory`,
// and every fan in `fans` as a list.
// A full-screen transparent overlay hosts the card so that a click outside, or Escape, can close it;
// the `cutout` rect (the rows of meters, in this window's coordinates) stays clickable underneath.
// Wayland has no click pass-through: the overlay's input region is the whole screen minus the cutout,
// so the click that dismisses the card is consumed and never reaches the window below.
// The overlay takes keyboard focus on demand only: Escape closes once the card has been clicked, and
// typing into other windows is never blocked.
// While `pinned` (set by the owner, which reacts to pinToggled()) the card never closes by itself,
// by a click outside, or by Escape; the input region shrinks to the card (the whole screen again
// for the length of a drag); the window moves from the Overlay layer to the one popups.pinned_layer
// names; and the card can be dragged, after which place() leaves it where it was put. Dragged, it
// is one card on the desktop, as a Popups/CardOverlay card is: PopupState keeps its place (`spot`),
// its block's own card draws it on that block's screen, and Frame/FrameSurfaces one on each other
// screen it lies on, fed from that block.
// The owner drives visible and reacts to dismissed(), and feeds the lists only while it is shown.
// metrics entries: { key, name, unit, min, max, warn, crit, view, history }; NaN warn/crit draw no rules.
// An entry may also hold `decimals`, the places its readings show (default 0); `plotMax`, the top of
// its graph where that is not `max`; and `tabs`, a list of entries of the same form whose `key`s
// name them: the card then shows a row of tabs and the graph and readings of the chosen one, which
// PopupState keeps for the frame's run, and Left and Right choose the tab beside it while the card
// has the keyboard. `facts`, [{ label, value }] from the owner, is listed under the graph.
PanelWindow {
    id: root

    readonly property string kind: "meters"
    property Item block                 // the meters block this card belongs to
    readonly property var spot: PopupState.spot(kind)     // where the card lies on the desktop once moved, or null
    readonly property Item cardBody: card                 // its Popups/PopupCard, for PopupState
    property var metric
    property Item anchorItem
    property bool mirrored: false       // the meter is on the right-hand sidebar; set by place()
    property string edge: ""            // "top" or "bottom" for a meter on that strip; set by place()
    property rect cutout: Qt.rect(0, 0, 0, 0)
    property bool pinned: false
    property int sampleSeconds: 2
    property var summary: ({})
    property var cores: []
    property real coreTotal: 0
    property var temps: []
    property var fan: null
    property var fans: []
    property var fanHistory
    property var facts: []
    readonly property var tabs: metric?.tabs ?? []
    readonly property int tabIndex: Math.max(0, tabs.findIndex(t => t.key === PopupState.tab(kind, metric?.key ?? "")))
    readonly property var series: tabs.length > 0 ? tabs[tabIndex] : metric     // what the graph and readings show
    readonly property bool withFacts: facts.length > 0 && !withCores && !withSensors
    readonly property int displaySeconds: 30
    readonly property int grout: Theme.geometry("g")
    readonly property int cardWidth: 420
    readonly property bool withCores: metric.view === "cores"
    readonly property bool withSensors: metric.view === "sensors"
    readonly property bool withFan: withSensors && fan !== null && fanHistory !== undefined
    readonly property int graphHeight: 160
    readonly property int fanGraphHeight: 100
    readonly property int bodyY: pillHeight + grout
    readonly property int sensorsY: bodyY + graphHeight + 2 * grout
    readonly property int fanTitleY: sensorsY + sensorList.implicitHeight + 2 * grout
    readonly property int fanGraphY: fanTitleY + pillHeight + grout
    readonly property int fanListY: fanGraphY + fanGraphHeight + 2 * grout
    readonly property int fanMax: fan ? Math.max(1000, Math.ceil((fan.max || 3000) / 500) * 500) : 1000
    readonly property int bodyHeight: withCores ? graphHeight + grout + coreList.implicitHeight
        : withFan ? fanListY + fanList.implicitHeight - bodyY
        : withSensors ? sensorsY + sensorList.implicitHeight - bodyY
        : withFacts ? graphHeight + 2 * grout + factList.implicitHeight
        : graphHeight
    readonly property int cardHeight: 4 * grout + bodyY + bodyHeight
    readonly property int bracketWidth: card.bracketWidth
    readonly property int reach: 18      // conduit themes: the length of the duct from the meter to the card's pipe
    readonly property int pillHeight: Theme.geometry("h") - grout
    readonly property int textSize: 16
    readonly property int readoutWidth: 96
    readonly property string coreLabel: cores.length > 0 ? cores.length + " CORES" : "LOAD"
    readonly property int minutes: Math.round(metric.history.capacity * sampleSeconds / 60)

    signal dismissed()
    signal pinToggled()

    // Chooses the tab `step` places from the chosen one, if there is one there.
    function stepTab(step) {
        const next = tabIndex + step;
        if (next >= 0 && next < tabs.length) {
            PopupState.chooseTab(kind, metric.key, tabs[next].key);
            keepOpen();
        }
    }

    function keepOpen() {
        if (!pinned) {
            closeTimer.restart();
        }
    }

    // Moves the pinned card so that its top left lies at (x, y) on the desktop, or as near as it may
    // lie (PopupState.place()). False when it is not pinned and shown here.
    function moveCard(x, y) {
        if (!pinned || !visible) {
            return false;
        }
        card.moved = true;
        card.reach = 0;
        PopupState.place(kind, card, spot?.block ?? block, screen?.name ?? "", x, y);
        return true;
    }

    // The card's box on the desktop, and the screen this overlay draws it on.
    function box() {
        return {
            "screen": screen?.name ?? "",
            "x": (screen?.x ?? 0) + card.x,
            "y": (screen?.y ?? 0) + card.y,
            "width": card.width,
            "height": card.height
        };
    }

    function refresh() {
        if (!visible) {
            return;
        }
        summary = History.summarize(series.history.values);
        graph.refresh();
        if (withFan) {
            fanGraph.refresh();
        }
    }

    // Puts the card beside anchorItem, level with its top, kept on screen: to the right of the
    // sidebar row that holds it, or to its left when the meter stands on the right-hand sidebar.
    // A meter on a strip has its card below its whole form on a top strip and above it on a
    // bottom one, left edges aligned (Frame/Rows.js stripPop()).
    // In a conduit theme it stands off by the length of the duct that joins it to the meter, and
    // is told where the meter is. A card that has been dragged is only kept on screen; one that
    // PopupState places lies at its spot.
    function place() {
        if (spot !== null) {
            if (!PopupState.present(screen)) {
                return;                         // this screen has gone
            }
            card.x = spot.x - (screen?.x ?? 0);
            card.y = spot.y - (screen?.y ?? 0);
            card.reach = 0;     // a moved card has no duct to its meter
            return;
        }
        if (card.moved) {
            card.keepOn();
            return;
        }
        if (!anchorItem) {
            return;
        }
        const near = anchorItem.mapToItem(null, 0, 0);
        const span = Rows.span(anchorItem);
        const side = span.mapToItem(null, 0, 0);
        const far = side.x + span.width;
        const gap = card.piped ? reach + card.standoff : grout;
        const all = card.bounds;        // the card with its pin's tab
        edge = Rows.stripPop(anchorItem)?.stripEdge ?? "";
        if (edge !== "") {
            const y = edge === "top" ? side.y + span.height + gap : side.y - gap - cardHeight;
            card.x = Math.max(-all.x, Math.min(near.x, (screen?.width ?? width) - all.x - all.width));
            card.y = Math.max(-all.y, Math.min(y, (screen?.height ?? height) - all.y - all.height));
            card.reach = Math.max(0, edge === "top" ? card.y - card.standoff - (side.y + span.height) : side.y - (card.y + cardHeight + card.standoff));
            card.joinAt = near.x + anchorItem.width / 2 - card.x;
            return;
        }
        mirrored = side.x + span.width / 2 > (screen?.width ?? width) / 2;
        card.x = mirrored ? side.x - gap - cardWidth : far + gap;
        card.y = Math.max(-all.y, Math.min(near.y, (screen?.height ?? height) - all.y - all.height));
        card.reach = gap - card.standoff;
        card.joinAt = near.y + anchorItem.height / 2 - card.y;
    }

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    // Open: the whole screen minus the cutout. Pinned: just the card, with its pipe and pin (the
    // whole screen during a drag, so a quick drag cannot outrun the region).
    mask: Region {
        readonly property bool narrow: root.pinned && !card.dragging

        x: narrow ? card.x + card.extent.x : 0
        y: narrow ? card.y + card.extent.y : 0
        width: narrow ? card.extent.width : root.width
        height: narrow ? card.extent.height : root.height

        Region {
            x: root.cutout.x
            y: root.cutout.y
            width: root.pinned ? 0 : root.cutout.width
            height: root.pinned ? 0 : root.cutout.height
            intersection: Intersection.Subtract
        }

        // The pin's tab, which stands outside the card.
        Region {
            x: card.x + card.tab.x
            y: card.y + card.tab.y
            width: card.tab.width
            height: card.tab.height
            intersection: Intersection.Combine
        }
    }
    // Whether the window has gone to its pinned layer. That follows a moment after the card is
    // both shown and pinned: a layer asked for in the same moment as the window appears is not
    // applied, and the card would stay above fullscreen windows.
    property bool lowered: false

    Timer {
        id: settle

        interval: 120
        onTriggered: {
            // A card pinned by a tug on its tab changes layer once that drag has ended:
            // the pointer is held on the window for as long as the drag runs.
            if (card.dragging && !root.lowered) {
                return;
            }
            root.lowered = root.pinned && root.visible;
        }
    }

    WlrLayershell.layer: lowered && !PopupState.pinnedOnOverlay ? WlrLayer.Top : WlrLayer.Overlay
    WlrLayershell.namespace: "lcars-card"
    WlrLayershell.keyboardFocus: visible ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None

    onVisibleChanged: {
        settle.restart();
        if (visible) {
            place();
            keepOpen();
            refresh();
        }
    }
    onPinnedChanged: {
        settle.restart();
        if (pinned) {
            closeTimer.stop();
        } else {
            card.moved = false;
            place();
            keepOpen();
        }
    }
    onAnchorItemChanged: place()
    onCardHeightChanged: {
        place();
        PopupState.keepSoon();
    }
    onSpotChanged: {
        card.moved = spot !== null;
        placing.restart();
    }

    // Places the card as soon as its spot has changed, through a timer: a declared function cannot
    // be called on an overlay whose context is gone, as when a sidebar is laid out again.
    Timer {
        id: placing

        interval: 0
        onTriggered: root.place()
    }
    Component.onCompleted: PopupState.enlist(root)

    // The meter can move under an open card with no signal to say so, as when a theme switch
    // lays the sidebar out again. So an open card is put back against it a few times a second.
    Timer {
        interval: 250
        repeat: true
        running: root.visible
        onTriggered: root.place()
    }
    onMetricChanged: {
        keepOpen();
        refresh();
    }
    onSeriesChanged: refresh()

    // Which metric a moved card shows, for a meters block that takes it over (Modules/Meters.qml).
    Shared {
        kind: root.kind
        name: "metric"
        value: root.metric?.key ?? ""
        shown: root.visible
        window: root
    }

    Connections {
        target: root.series.history
        function onRevisionChanged() {
            root.refresh();
        }
    }


    Timer {
        id: closeTimer

        interval: root.displaySeconds * 1000
        onTriggered: {
            if (!root.pinned) {
                root.dismissed();
            }
        }
    }

    Item {
        id: scrim

        anchors.fill: parent
        focus: true
        Keys.onEscapePressed: {
            if (!root.pinned) {
                root.dismissed();
            }
        }
        Keys.onLeftPressed: root.stepTab(-1)
        Keys.onRightPressed: root.stepTab(1)

        MouseArea {
            anchors.fill: parent
            onClicked: {
                if (!root.pinned) {
                    root.dismissed();
                }
            }
        }

        PopupCard {
            id: card

            width: root.cardWidth
            height: root.cardHeight
            pipeSide: root.edge === "top" ? "top" : root.edge === "bottom" ? "bottom" : root.mirrored ? "right" : "left"
            pinned: root.pinned
            roams: true
            onDraggingChanged: {
                if (!dragging) {
                    settle.restart();
                    PopupState.release(root.kind);
                }
            }
            onPinToggled: root.pinToggled()
            onRoamed: (nx, ny) => root.moveCard(nx + (root.screen?.x ?? 0), ny + (root.screen?.y ?? 0))

            Item {
                anchors.fill: parent

                Rectangle {
                    id: title

                    width: titleText.implicitWidth + root.pillHeight
                    height: root.pillHeight
                    radius: Theme.plates ? 2 : height / 2
                    color: Theme.plates ? Qt.rgba(Theme.role("focus").r * 0.14, Theme.role("focus").g * 0.14, Theme.role("focus").b * 0.14, 1) : Theme.role("focus")
                    border.width: Theme.plates ? 1 : 0
                    border.color: Theme.role("focus")

                    Text {
                        id: titleText

                        anchors.centerIn: parent
                        text: Theme.relabel(root.metric.name) + " · " + root.minutes + " MIN" + (root.withCores ? " · " + root.coreLabel : "")
                        color: Theme.plates ? Qt.lighter(Theme.role("focus"), 1.2) : Theme.role("text_on_color")
                        font.family: Theme.displayFamily
                        font.hintingPreference: Font.PreferFullHinting
                        font.pixelSize: root.textSize
                        font.capitalization: Font.AllUppercase
                    }
                }

                MetricTabs {
                    visible: root.tabs.length > 0
                    anchors.right: parent.right
                    tabs: root.tabs
                    current: root.tabIndex
                    tabHeight: root.pillHeight
                    textSize: root.textSize
                    onChosen: index => root.stepTab(index - root.tabIndex)
                }

                MeterGraph {
                    id: graph

                    y: root.bodyY
                    width: parent.width - root.readoutWidth - root.grout
                    height: root.graphHeight
                    values: root.series.history.values
                    capacity: root.series.history.capacity
                    sampleSeconds: root.sampleSeconds
                    lo: root.series.min
                    hi: root.series.plotMax ?? root.series.max
                    warn: root.series.warn
                    crit: root.series.crit
                    unit: root.series.unit
                }

                FactList {
                    id: factList

                    visible: root.withFacts
                    y: root.bodyY + root.graphHeight + 2 * root.grout
                    width: parent.width
                    facts: root.facts
                }

                CoreList {
                    id: coreList

                    visible: root.withCores
                    y: root.bodyY + root.graphHeight + root.grout
                    width: parent.width
                    cores: root.cores
                    total: root.coreTotal
                }

                MeterReadouts {
                    y: graph.y
                    anchors.right: parent.right
                    width: root.readoutWidth
                    summary: root.summary
                    unit: root.series.unit
                    decimals: root.series.decimals ?? 0
                }

                SensorList {
                    id: sensorList

                    visible: root.withSensors
                    y: root.sensorsY
                    width: parent.width
                    readings: root.temps
                    full: 100
                    warnAt: root.metric.warn
                    critAt: root.metric.crit
                }

                Rectangle {
                    visible: root.withFan
                    y: root.fanTitleY
                    width: fanTitle.implicitWidth + root.pillHeight
                    height: root.pillHeight
                    radius: Theme.plates ? 2 : height / 2
                    color: Theme.plates ? Qt.rgba(Theme.role("focus").r * 0.14, Theme.role("focus").g * 0.14, Theme.role("focus").b * 0.14, 1) : Theme.role("focus")
                    border.width: Theme.plates ? 1 : 0
                    border.color: Theme.role("focus")

                    Text {
                        id: fanTitle

                        anchors.centerIn: parent
                        text: root.fan ? root.fan.label + " · " + root.fan.value + " RPM" : ""
                        color: Theme.plates ? Qt.lighter(Theme.role("focus"), 1.2) : Theme.role("text_on_color")
                        font.family: Theme.displayFamily
                        font.hintingPreference: Font.PreferFullHinting
                        font.pixelSize: root.textSize
                        font.capitalization: Font.AllUppercase
                    }
                }

                MeterGraph {
                    id: fanGraph

                    visible: root.withFan
                    y: root.fanGraphY
                    width: parent.width
                    height: root.fanGraphHeight
                    values: root.fanHistory?.values ?? []
                    capacity: root.fanHistory?.capacity ?? 300
                    sampleSeconds: root.sampleSeconds
                    lo: 0
                    hi: root.fanMax
                    warn: NaN
                    crit: NaN
                    unit: " RPM"
                }

                SensorList {
                    id: fanList

                    visible: root.withFan
                    y: root.fanListY
                    width: parent.width
                    readings: root.fans
                    unit: " RPM"
                    across: 1               // "2090 RPM · ~83%" leaves no room for a meter in half the card
                    labelWidth: 76
                    valueWidth: 124
                    full: 2000
                    warnAt: NaN
                    critAt: NaN
                }
            }
        }
    }
}
