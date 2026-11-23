import QtQuick
import QtQuick.Shapes
import ".."
import "../Sidebar/History.js" as History
import "Hourly.js" as Hourly

// Temperature curve over rain-probability bars for hourly points {hour, temp, pop, ...}: almond
// line with a 15 % area, periwinkle bars at 30 % alpha spanning 0-100 %, slate rule and hour ticks
// every tickHours with dim-text labels. Hovering a slot sets hoverIndex (-1 otherwise) and marks it.
Item {
    id: root

    property var points: []
    property int minSpan: 4
    property int tickHours: 3
    property int hoverIndex: -1
    readonly property int labelWidth: 30
    readonly property int axisHeight: 22
    readonly property int tickLength: 4
    readonly property int ruleWidth: 1
    readonly property int labelSize: 14
    readonly property int dotSize: 8
    readonly property real plotWidth: width - labelWidth
    readonly property real plotHeight: height - axisHeight
    readonly property var range: Hourly.bounds(points, minSpan)
    readonly property var linePoints: points.map((p, i) => Qt.point(Hourly.slotX(i, points.length, plotWidth), History.yOf(p.temp, range.lo, range.hi, plotHeight)))
    readonly property var areaPoints: History.area(linePoints, plotHeight)
    readonly property real slotWidth: points.length > 0 ? plotWidth / points.length : 0
    readonly property color almond: Theme.color("almond")
    readonly property color slate: Theme.color("slate")

    component AxisLabel: PopupText {
        color: Theme.role("text_dim")
        font.pixelSize: root.labelSize
    }

    Repeater {
        model: [root.range.hi, root.range.lo]

        AxisLabel {
            required property real modelData
            required property int index

            x: root.labelWidth - 6 - implicitWidth
            y: index === 0 ? 0 : root.plotHeight - implicitHeight
            text: modelData
        }
    }

    Item {
        id: plot

        x: root.labelWidth
        width: root.plotWidth
        height: root.plotHeight

        Repeater {
            model: root.points

            Rectangle {
                required property var modelData
                required property int index

                x: index * root.slotWidth + root.ruleWidth
                width: root.slotWidth - 2 * root.ruleWidth
                height: modelData.pop / 100 * plot.height
                y: plot.height - height
                color: Qt.alpha(Theme.color("periwinkle"), 0.3)
            }
        }

        Rectangle {
            y: parent.height - height
            width: parent.width
            height: root.ruleWidth
            color: root.slate
        }

        Repeater {
            model: Hourly.tickIndices(root.points, root.tickHours)

            Item {
                required property int modelData

                x: Hourly.slotX(modelData, root.points.length, plot.width)
                y: plot.height

                Rectangle {
                    width: root.ruleWidth
                    height: root.tickLength
                    color: root.slate
                }

                AxisLabel {
                    x: -implicitWidth / 2
                    y: root.tickLength
                    text: Hourly.hourLabel(root.points[parent.modelData].hour)
                }
            }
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

        Rectangle {
            visible: root.linePoints.length > 0
            x: (root.linePoints[0]?.x ?? 0) - width / 2
            y: (root.linePoints[0]?.y ?? 0) - height / 2
            width: root.dotSize
            height: width
            radius: width / 2
            color: root.almond
        }

        Rectangle {
            visible: root.hoverIndex >= 0
            x: (root.linePoints[root.hoverIndex]?.x ?? 0) - width / 2
            width: root.ruleWidth
            height: parent.height
            color: root.almond
        }

        MouseArea {
            anchors.fill: parent
            hoverEnabled: true
            onPositionChanged: mouse => root.hoverIndex = Hourly.slotAt(mouse.x, root.points.length, plot.width)
            onExited: root.hoverIndex = -1
        }
    }
}
