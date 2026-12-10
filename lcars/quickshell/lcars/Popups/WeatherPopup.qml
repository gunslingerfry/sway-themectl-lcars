import QtQuick
import "../Frame"
import ".."
import "Hourly.js" as Hourly

// 24-hour card beside the weather block: now/min/max readouts, the hourly chart, a wind and rain
// line and the outlook strip. Hovering the chart reads out that hour in the title, the readouts and
// the wind/rain line. Everything comes from the anchored Weather block (data, hourly, units, stale);
// an unfetched block shows its own status text.
CardOverlay {
    id: root

    kind: "weather"
    readonly property var weather: anchorItem
    readonly property var hourly: weather?.hourly ?? []
    readonly property var days: weather?.data?.days ?? []
    readonly property bool hasChart: hourly.length > 0
    readonly property int titleWidth: 150
    readonly property int lineHeight: pillHeight
    readonly property int stripHeight: pillHeight
    readonly property int chartHeight: 180
    readonly property int chartY: pillHeight + grout
    readonly property int lineY: chartY + chartHeight + grout
    readonly property int stripY: lineY + lineHeight + grout
    readonly property var temps: hourly.map(p => p.temp)
    readonly property var hovered: hasChart && chart.hoverIndex >= 0 ? hourly[chart.hoverIndex] : null
    // Wind and rain of the hovered hour, otherwise now and today.
    readonly property var conditions: hovered ? {
        "wind": hovered.wind,
        "rain": hovered.pop,
        "rainSum": hovered.rain
    } : {
        "wind": weather?.data?.wind ?? NaN,
        "rain": weather?.data?.today?.rain ?? NaN,
        "rainSum": weather?.data?.today?.rainSum ?? NaN
    }
    readonly property string windText: isNaN(conditions.wind) ? "—" : conditions.wind + " " + (weather?.windUnit ?? "")
    readonly property string rainText: isNaN(conditions.rain) ? "—" : conditions.rain + "%" + (weather?.rainAmount(conditions.rainSum) ?? "")

    function degrees(value) {
        return Math.round(value) + "°";
    }

    anchorItem: PopupState.anchorOn(kind, screen)
    visible: PopupState.isOpen(kind) && anchorItem !== null
    placement: anchorItem?.mirrored ? "left" : "beside"
    cardWidth: 460
    cardHeight: 4 * grout + stripY + stripHeight
    onDismissed: PopupState.hide(kind)

    TitlePill {
        width: root.titleWidth
        text: root.hovered ? root.hovered.condition : root.weather?.stale ? "24 H · STALE" : "NEXT 24 H"
        fill: root.weather?.stale && !root.hovered ? Theme.role("warning") : Theme.role("focus")
    }

    Readouts {
        visible: root.hasChart
        anchors.right: parent.right
        model: [{
                "name": root.hovered ? Hourly.hourLabel(root.hovered.hour) : "NOW",
                "value": root.degrees(root.hovered ? root.hovered.temp : root.temps[0])
            }, {
                "name": "MIN",
                "value": root.degrees(Math.min(...root.temps))
            }, {
                "name": "MAX",
                "value": root.degrees(Math.max(...root.temps))
            }]
    }

    HourlyChart {
        id: chart

        y: root.chartY
        width: parent.width
        height: root.chartHeight
        points: root.hourly
        visible: root.hasChart
    }

    PopupText {
        visible: !root.hasChart
        y: root.chartY
        width: parent.width
        height: root.chartHeight
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
        text: root.weather?.statusText() ?? ""
        color: Theme.role("text_dim")
    }

    Readouts {
        visible: root.hasChart
        y: root.lineY
        model: [{
                "name": "WIND",
                "value": root.windText
            }, {
                "name": "RAIN",
                "value": root.rainText
            }]
    }

    Row {
        y: root.stripY
        spacing: root.grout

        Repeater {
            model: root.days

            Pill {
                required property var modelData

                width: Math.floor((root.contentWidth - 2 * root.grout) / 3)
                text: modelData.day + " " + modelData.high + "° / " + modelData.low + "°"
                fill: Theme.color("violet")
            }
        }
    }
}
