import QtQuick
import Quickshell
import Quickshell.Io
import "../Frame"
import "../Popups"
import ".."
import "WeatherData.js" as WeatherData

// Current conditions and a three-day outlook from Open-Meteo for the location in the weather
// token ({lat, lon, label, unit}), for example in the overlay's tokens.json:
//   "weather": { "lat": 51.4779, "lon": -0.0015, "label": "GREENWICH", "unit": "celsius" }
// label defaults to WEATHER and unit to fahrenheit. Without a location it asks for one and polls nothing.
// It fetches with curl, and is hidden where curl is missing. It polls only while it is on screen.
// A failed poll keeps the last good reading; STALE appears once it is older than staleAfter.
// Click opens the 24-hour card (Popups/WeatherPopup), which also carries wind and rain; hourly keeps
// the last good series when a poll fails.
// Its height is the text column plus the label line and the paddings, so no state spills.
Block {
    id: root

    property var location: Theme.tokens.weather
    property int tempSize: 44
    property int conditionSize: 26
    property int detailSize: 19

    readonly property bool configured: WeatherData.isLocation(location)
    readonly property string unit: location && location.unit === "celsius" ? "celsius" : "fahrenheit"
    readonly property string windUnit: unit === "celsius" ? "KM/H" : "MPH"
    readonly property string rainUnit: unit === "celsius" ? "MM" : "IN"

    // " · 0.1 IN" for a positive precipitation amount, else "".
    function rainAmount(sum) {
        return isNaN(sum) || sum <= 0 ? "" : " · " + (sum < 10 ? sum.toFixed(1) : Math.round(sum)) + " " + rainUnit;
    }

    readonly property string url: configured ? WeatherData.forecastUrl(location, unit) : ""
    readonly property int pollInterval: 10 * 60 * 1000
    readonly property int staleAfter: 30 * 60 * 1000

    readonly property var screen: QsWindow.window?.screen ?? null

    property var data: null
    property var hourly: []
    property double lastSuccess: 0
    property bool failed: false
    property bool stale: false
    property bool refetch: false
    // Its one line on a strip: the label, then the temperature and the condition, or the status.
    readonly property string line: Theme.relabel(label) + " " + (data ? degrees(data.temp) + " " + data.condition : statusText())

    function refresh() {
        if (!configured || !finder.has("curl")) {
            return;
        }
        if (fetch.running) {
            refetch = true;
            return;
        }
        fetch.command = ["curl", "-sS", "--max-time", "10", url];
        fetch.running = true;
    }

    function accept(text) {
        const parsed = WeatherData.parse(text);
        if (parsed === null) {
            failed = true;
            stale = data !== null && Date.now() - lastSuccess > staleAfter;
            return;
        }
        data = parsed;
        hourly = parsed.hourly.length > 0 ? parsed.hourly : hourly;
        lastSuccess = Date.now();
        failed = false;
        stale = false;
    }

    function degrees(value) {
        return value + "°";
    }

    function dayText(day) {
        return day.day.slice(0, 1) + " " + day.high + "/" + day.low;
    }

    // Font size for the outlook cells: detailSize unless the widest cell would overflow its third
    // of the row (three-digit highs with a wide day letter), then scaled down to fit.
    readonly property int outlookSize: {
        if (!data) {
            return detailSize;
        }
        const cell = (width - 2 * padding) / 3 - 2;
        let widest = 0;
        for (const day of data.days) {
            widest = Math.max(widest, outlookMetrics.advanceWidth(dayText(day)));
        }
        return widest > cell ? Math.max(12, Math.floor(detailSize * cell / widest)) : detailSize;
    }

    function statusText() {
        if (!configured) {
            return "SET LOCATION";
        }
        return failed ? "NO DATA" : "LOADING";
    }

    available: finder.has("curl")
    quiet: data === null            // no reading yet, or none since the location changed
    hoverable: true
    tilt: Theme.conduit ? -1.0 : 0      // conduit themes: this screen has been knocked askew
    onClicked: PopupState.toggle("weather")
    label: configured && location.label ? location.label : "WEATHER"
    implicitHeight: padding + body.implicitHeight + padding + labelHeight

    onUrlChanged: {
        data = null;
        hourly = [];
        failed = false;
        stale = false;
        refresh();
    }
    Component.onCompleted: PopupState.register("weather", root)

    ProgramCheck {
        id: finder

        programs: ["curl"]
        Component.onCompleted: check()
    }

    component Line: Text {
        width: parent.width
        horizontalAlignment: root.mirrored ? Text.AlignLeft : Text.AlignRight
        color: Theme.blockInk
        elide: Text.ElideRight
        font.family: Theme.displayFamily
        font.hintingPreference: Font.PreferFullHinting
        font.capitalization: Font.AllUppercase
    }

    FontMetrics {
        id: outlookMetrics

        font.family: Theme.displayFamily
        font.hintingPreference: Font.PreferFullHinting
        font.pixelSize: root.detailSize
    }

    FontMetrics {
        id: tempMetrics

        font.family: Theme.displayFamily
        font.hintingPreference: Font.PreferFullHinting
        font.pixelSize: root.tempSize
    }

    Column {
        id: body

        x: root.padding
        y: root.padding
        width: parent.width - 2 * root.padding

        Line {
            visible: root.data === null
            text: root.statusText()
            font.pixelSize: root.conditionSize + 4
        }

        // Condition beside the temperature, both on the block's text edge, bottoms aligned.
        Row {
            id: headline

            visible: root.data !== null
            width: parent.width
            height: Math.max(tempText.implicitHeight, conditionText.implicitHeight)   // explicit: anchors inside a positioner would be circular
            spacing: Theme.geometry("g") * 2
            layoutDirection: root.mirrored ? Qt.LeftToRight : Qt.RightToLeft

            Text {
                id: tempText

                text: root.data ? root.degrees(root.data.temp) : ""
                color: Theme.blockInk
                font.family: Theme.displayFamily
                font.hintingPreference: Font.PreferFullHinting
                font.pixelSize: root.tempSize
            }

            Text {
                id: conditionText

                y: headline.height - height - 6
                wrapMode: Text.WordWrap
                maximumLineCount: 2
                lineHeight: 0.9
                width: Math.max(0, parent.width - parent.spacing - (root.data ? tempMetrics.advanceWidth(root.degrees(root.data.temp)) : 0))
                horizontalAlignment: root.mirrored ? Text.AlignLeft : Text.AlignRight
                elide: Text.ElideRight
                text: root.data ? root.data.condition : ""
                color: Theme.blockInk
                font.family: Theme.displayFamily
                font.hintingPreference: Font.PreferFullHinting
                font.pixelSize: root.conditionSize
                font.capitalization: Font.AllUppercase
            }
        }

        Line {
            visible: root.data !== null
            text: root.data ? "H " + root.data.today.high + " · L " + root.data.today.low + " · RH " + root.data.humidity + "%" : ""
            font.pixelSize: root.detailSize
        }

        Row {
            id: outlook

            visible: root.data !== null
            width: parent.width

            Repeater {
                model: root.data ? root.data.days : []

                Line {
                    required property var modelData

                    width: outlook.width / 3
                    horizontalAlignment: Text.AlignHCenter
                    text: root.dayText(modelData)
                    font.pixelSize: root.outlookSize
                }
            }
        }
    }

    Rectangle {
        visible: root.stale
        anchors {
            left: root.mirrored ? undefined : parent.left
            right: root.mirrored ? parent.right : undefined
            bottom: parent.bottom
            margins: root.padding
        }
        width: staleText.implicitWidth + 2 * root.padding
        height: staleText.implicitHeight
        color: Theme.color("black")

        Text {
            id: staleText

            anchors.centerIn: parent
            text: "STALE"
            color: Theme.role("warning")
            font.family: Theme.displayFamily
            font.hintingPreference: Font.PreferFullHinting
            font.pixelSize: root.labelSize
        }
    }

    // Also fetches as the block comes on screen, unless a reading is still fresh. Runs too while the
    // sidebar leaves the block out for being quiet, so that a reading can bring it back.
    Timer {
        interval: root.pollInterval
        running: root.configured && (root.visible || root.parent?.hushed === true)
        repeat: true
        triggeredOnStart: true
        onTriggered: {
            if (!fetch.running && Date.now() - root.lastSuccess >= root.pollInterval / 2) {
                root.refresh();
            }
        }
    }

    Process {
        id: fetch

        stdout: StdioCollector {
            onStreamFinished: root.accept(text)
        }
        onRunningChanged: {
            if (!running && root.refetch) {
                root.refetch = false;
                root.refresh();
            }
        }
    }
}
