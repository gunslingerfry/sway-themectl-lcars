import QtQuick
import QtQuick.Shapes
import ".."
import "History.js" as History

// Time-series plot of one metric: area-filled trace, warning and critical rules, y labels and a
// 2-minute time axis. `values` is a history that grows in place, which sends no signal: the owner
// calls refresh() after each new sample. The plot redraws by itself when it is handed a different
// history, or when its capacity, range, or size changes. Hovering the plot marks the nearest
// sample and reads out its value (with `unit`) and how long ago it was taken.
Item {
    id: root

    property var values: []
    property int capacity: 300
    property int sampleSeconds: 2
    property real lo: 0
    property real hi: 100
    property real warn: 70
    property real crit: 90
    property string unit
    property var linePoints: []
    property var areaPoints: []
    // Index into values of the sample under the pointer, -1 when none.
    readonly property int hoverIndex: {
        if (!hover.containsMouse || values.length === 0) {
            return -1;
        }
        const step = plotWidth / (capacity - 1);
        const i = values.length - 1 - Math.round((plotWidth - hover.mouseX) / step);
        return i >= 0 && i < values.length ? i : -1;
    }
    readonly property var hoverPoint: hoverIndex >= 0 && hoverIndex < linePoints.length ? linePoints[hoverIndex] : null
    readonly property int labelWidth: 30
    readonly property int axisHeight: 16
    readonly property int tickSeconds: 120
    readonly property int tickLength: 4
    readonly property int ruleWidth: 1
    readonly property int labelSize: 12
    readonly property real plotWidth: width - labelWidth
    readonly property real plotHeight: height - axisHeight
    readonly property real windowSeconds: (capacity - 1) * sampleSeconds
    readonly property color almond: Theme.color("almond")
    readonly property color slate: Theme.color("slate")

    function ageText(index) {
        const seconds = (values.length - 1 - index) * sampleSeconds;
        return seconds < 5 ? "now" : seconds < 90 ? seconds + " s ago" : Math.round(seconds / 60) + " min ago";
    }

    function refresh() {
        linePoints = History.trace(values, capacity, lo, hi, plotWidth, plotHeight);
        areaPoints = History.area(linePoints, plotHeight);
    }

    onValuesChanged: refresh()
    onCapacityChanged: refresh()
    onPlotWidthChanged: refresh()
    onPlotHeightChanged: refresh()
    onLoChanged: refresh()
    onHiChanged: refresh()

    component AxisLabel: Text {
        color: root.slate
        font.family: Theme.displayFamily
        font.hintingPreference: Font.PreferFullHinting
        font.pixelSize: root.labelSize
        font.capitalization: Font.AllUppercase
    }

    component Rule: Rectangle {
        required property real level
        required property color tint

        visible: level > root.lo && level < root.hi
        x: 0
        y: History.yOf(level, root.lo, root.hi, root.plotHeight) - height / 2
        width: root.plotWidth
        height: root.ruleWidth
        color: tint
    }

    Repeater {
        model: [root.hi, (root.lo + root.hi) / 2, root.lo]

        AxisLabel {
            required property real modelData
            required property int index

            x: root.labelWidth - 6 - implicitWidth
            y: index * root.plotHeight / 2 - (index === 0 ? 0 : index === 2 ? implicitHeight : implicitHeight / 2)
            text: Math.round(modelData)
        }
    }

    Item {
        id: plot

        x: root.labelWidth
        width: root.plotWidth
        height: root.plotHeight

        Rectangle {
            y: parent.height - height
            width: parent.width
            height: root.ruleWidth
            color: root.slate
        }

        Repeater {
            model: Math.floor(root.windowSeconds / root.tickSeconds)

            Rectangle {
                required property int index

                x: plot.width - (index + 1) * root.tickSeconds / root.windowSeconds * plot.width
                y: plot.height
                width: root.ruleWidth
                height: root.tickLength
                color: root.slate
            }
        }

        Rule {
            level: root.warn
            tint: Theme.role("warning")
        }

        Rule {
            level: root.crit
            tint: Theme.role("urgent")
        }

        Shape {
            anchors.fill: parent
            preferredRendererType: Shape.CurveRenderer

            ShapePath {
                fillColor: Qt.alpha(root.almond, 0.15)
                strokeColor: "transparent"

                PathPolyline {
                    path: root.areaPoints
                }
            }

            ShapePath {
                fillColor: "transparent"
                strokeColor: root.almond
                strokeWidth: Theme.geometry("border")
                joinStyle: ShapePath.RoundJoin

                PathPolyline {
                    path: root.linePoints
                }
            }
        }

        MouseArea {
            id: hover

            anchors.fill: parent
            hoverEnabled: true
            acceptedButtons: Qt.NoButton
        }

        Rectangle {
            visible: root.hoverPoint !== null
            x: (root.hoverPoint?.x ?? 0) - width / 2
            width: root.ruleWidth
            height: parent.height
            color: Qt.alpha(root.almond, 0.5)
        }

        Rectangle {
            visible: root.hoverPoint !== null
            x: (root.hoverPoint?.x ?? 0) - width / 2
            y: (root.hoverPoint?.y ?? 0) - height / 2
            width: 8
            height: 8
            radius: 4
            color: root.almond
        }

        Rectangle {
            id: readout

            readonly property bool onLeft: (root.hoverPoint?.x ?? 0) > parent.width / 2

            visible: root.hoverPoint !== null
            x: onLeft ? (root.hoverPoint?.x ?? 0) - width - 6 : (root.hoverPoint?.x ?? 0) + 6
            y: 2
            width: readoutText.implicitWidth + 10
            height: readoutText.implicitHeight + 4
            radius: height / 2
            color: Theme.color("black")
            border.width: 1
            border.color: root.slate

            Text {
                id: readoutText

                anchors.centerIn: parent
                text: root.hoverIndex >= 0 ? Math.round(root.values[root.hoverIndex] * 10) / 10 + root.unit + " · " + root.ageText(root.hoverIndex) : ""
                color: root.almond
                font.family: Theme.font("mono")
                font.hintingPreference: Font.PreferFullHinting
                font.pixelSize: root.labelSize
            }
        }

        AxisLabel {
            y: parent.height + root.tickLength
            text: Math.round(root.windowSeconds / 60) + "m"
        }

        AxisLabel {
            x: parent.width - implicitWidth
            y: parent.height + root.tickLength
            text: "now"
        }
    }
}
