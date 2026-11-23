import Quickshell
import Quickshell.Wayland
import QtQuick
import "../Frame"
import ".."
import "History.js" as History

// Detail card of one metric beside the sidebar: its history graph with summary readouts, then for a
// metric whose view is "cores" the per-thread load list fed by `cores` and `coreTotal`, and for one
// whose view is "sensors" every hwmon reading in `temps`, the speed graph of `fan` from `fanHistory`,
// and every fan in `fans` as a list.
// A full-screen transparent overlay hosts the card so that a click outside, or Escape, can close it;
// the `cutout` rect (the gauge column, in this window's coordinates) stays clickable underneath.
// Wayland has no click pass-through: the overlay's input region is the whole screen minus the cutout,
// so the click that dismisses the card is consumed and never reaches the window below.
// The overlay takes keyboard focus on demand only: Escape closes once the card has been clicked, and
// typing into other windows is never blocked.
// The owner drives visible and reacts to dismissed(), and feeds the lists only while it is shown.
// metrics entries: { key, name, unit, min, max, warn, crit, view, history }; NaN warn/crit draw no rules.
PanelWindow {
    id: root

    property var metric
    property Item anchorItem
    property rect cutout: Qt.rect(0, 0, 0, 0)
    property int sampleSeconds: 2
    property var summary: ({})
    property var cores: []
    property real coreTotal: 0
    property var temps: []
    property var fan: null
    property var fans: []
    property var fanHistory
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
        : graphHeight
    readonly property int cardHeight: 4 * grout + bodyY + bodyHeight
    readonly property int bracketWidth: 20
    readonly property int pillHeight: Theme.geometry("h") - grout
    readonly property int textSize: 16
    readonly property int readoutWidth: 96
    readonly property string coreLabel: cores.length > 0 ? cores.length + " CORES" : "LOAD"
    readonly property int minutes: Math.round(metric.history.capacity * sampleSeconds / 60)

    signal dismissed()

    function refresh() {
        if (!visible) {
            return;
        }
        summary = History.summarize(metric.history.values);
        graph.refresh();
        if (withFan) {
            fanGraph.refresh();
        }
    }

    // Puts the card just right of anchorItem, level with its top, kept on screen.
    function place() {
        if (!anchorItem) {
            return;
        }
        const origin = anchorItem.mapToItem(null, anchorItem.width + grout, 0);
        card.x = origin.x;
        card.y = Math.max(0, Math.min(origin.y, (screen?.height ?? height) - cardHeight));
    }

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    mask: Region {
        item: scrim

        Region {
            x: root.cutout.x
            y: root.cutout.y
            width: root.cutout.width
            height: root.cutout.height
            intersection: Intersection.Subtract
        }
    }
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "lcars-popup"
    WlrLayershell.keyboardFocus: visible ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None

    onVisibleChanged: {
        if (visible) {
            place();
            closeTimer.restart();
            refresh();
        }
    }
    onAnchorItemChanged: place()
    onCardHeightChanged: place()
    onMetricChanged: {
        closeTimer.restart();
        refresh();
    }

    Connections {
        target: root.metric.history
        function onRevisionChanged() {
            root.refresh();
        }
    }


    Timer {
        id: closeTimer

        interval: root.displaySeconds * 1000
        onTriggered: root.dismissed()
    }

    Item {
        id: scrim

        anchors.fill: parent
        focus: true
        Keys.onEscapePressed: root.dismissed()

        MouseArea {
            anchors.fill: parent
            onClicked: root.dismissed()
        }

        Rectangle {
            id: card

            width: root.cardWidth
            height: root.cardHeight
            // Conduit themes: a large bare screen, dark and outlined, hung on a length of duct.
            color: Theme.conduit ? Qt.rgba(Theme.role("frame_primary").r * 0.08, Theme.role("frame_primary").g * 0.08, Theme.role("frame_primary").b * 0.08, 1) : Theme.color("black")
            border.width: Theme.conduit ? Theme.geometry("border") : 0
            border.color: Theme.role("frame_primary")

            MouseArea {
                anchors.fill: parent
            }

            Rectangle {
                visible: !Theme.conduit
                width: root.bracketWidth
                height: parent.height
                color: Theme.color("orange")
                topLeftRadius: width / 2
                bottomLeftRadius: width / 2
            }

            Conduit {
                visible: Theme.conduit
                x: 2
                y: 2
                width: root.bracketWidth
                height: parent.height - 4
                vertical: true
            }

            Item {
                anchors {
                    fill: parent
                    leftMargin: root.bracketWidth + 2 * root.grout
                    margins: 2 * root.grout
                }

                Rectangle {
                    id: title

                    width: titleText.implicitWidth + root.pillHeight
                    height: root.pillHeight
                    radius: Theme.conduit ? 2 : height / 2
                    color: Theme.conduit ? Qt.rgba(Theme.role("focus").r * 0.14, Theme.role("focus").g * 0.14, Theme.role("focus").b * 0.14, 1) : Theme.role("focus")
                    border.width: Theme.conduit ? 1 : 0
                    border.color: Theme.role("focus")

                    Text {
                        id: titleText

                        anchors.centerIn: parent
                        text: Theme.relabel(root.metric.name) + " · " + root.minutes + " MIN" + (root.withCores ? " · " + root.coreLabel : "")
                        color: Theme.conduit ? Qt.lighter(Theme.role("focus"), 1.2) : Theme.role("text_on_color")
                        font.family: Theme.displayFamily
                        font.hintingPreference: Font.PreferFullHinting
                        font.pixelSize: root.textSize
                        font.capitalization: Font.AllUppercase
                    }
                }

                MeterGraph {
                    id: graph

                    y: root.bodyY
                    width: parent.width - root.readoutWidth - root.grout
                    height: root.graphHeight
                    values: root.metric.history.values
                    capacity: root.metric.history.capacity
                    sampleSeconds: root.sampleSeconds
                    lo: root.metric.min
                    hi: root.metric.max
                    warn: root.metric.warn
                    crit: root.metric.crit
                    unit: root.metric.unit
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
                    unit: root.metric.unit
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
                    radius: Theme.conduit ? 2 : height / 2
                    color: Theme.conduit ? Qt.rgba(Theme.role("focus").r * 0.14, Theme.role("focus").g * 0.14, Theme.role("focus").b * 0.14, 1) : Theme.role("focus")
                    border.width: Theme.conduit ? 1 : 0
                    border.color: Theme.role("focus")

                    Text {
                        id: fanTitle

                        anchors.centerIn: parent
                        text: root.fan ? root.fan.label + " · " + root.fan.value + " RPM" : ""
                        color: Theme.conduit ? Qt.lighter(Theme.role("focus"), 1.2) : Theme.role("text_on_color")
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
