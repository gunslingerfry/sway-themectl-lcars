import QtQuick
import "../Frame"
import ".."
import "CalendarGrid.js" as CalendarGrid

// Month card under the header clock: a title pill, month navigation (pills or wheel), the weekday
// row and six weeks of day pills. Opens on the current month; no external data.
CardOverlay {
    id: root

    kind: "clock"
    readonly property int rows: 6
    readonly property int columns: 7
    readonly property int weekdayHeight: 18
    readonly property int gridY: pillHeight + grout + weekdayHeight + grout
    readonly property int wheelStep: 120
    readonly property bool onCurrentMonth: year === today.getFullYear() && month === today.getMonth()
    readonly property var cells: CalendarGrid.monthGrid(year, month, Qt.locale().firstDayOfWeek)

    property date today: new Date()
    property int year: today.getFullYear()
    property int month: today.getMonth()
    property real wheelDelta: 0

    function shift(delta) {
        const next = CalendarGrid.shiftMonth(year, month, delta);
        year = next.year;
        month = next.month;
        keepOpen();
    }

    function showToday() {
        today = new Date();
        year = today.getFullYear();
        month = today.getMonth();
    }

    // A pinned card can stay up past midnight: the day marked as today follows the clock, and
    // the month being looked at is left alone.
    Timer {
        interval: 60000
        repeat: true
        running: root.visible && root.pinned
        onTriggered: {
            const now = new Date();
            if (now.toDateString() !== root.today.toDateString()) {
                root.today = now;
            }
        }
    }

    // Column edges rounded together so cells are whole pixels and the row spans the content exactly.
    function columnX(column) {
        return Math.round(column * (contentWidth + grout) / columns);
    }

    function columnWidth(column) {
        return columnX(column + 1) - columnX(column) - grout;
    }

    anchorItem: PopupState.cardAnchor(kind, home)
    visible: PopupState.isOpen(kind) && anchorItem !== null
    placement: "above"
    hostDepth: anchorItem?.barH ? anchorItem.height - anchorItem.barH : 0     // an elbow's bar lies along its bottom edge; a bar's block is all bar
    cardWidth: 420
    cardHeight: 4 * grout + gridY + rows * pillHeight + (rows - 1) * grout
    onDismissed: PopupState.hide(kind)
    onVisibleChanged: {
        if (visible && spot === null) {     // a moved card coming onto this screen shows the month it shares
            showToday();
        }
    }

    Shared {
        kind: root.kind
        name: "month"
        value: [root.year, root.month]
        shown: root.visible
        window: root
        onTaken: v => {
            root.year = v[0];
            root.month = v[1];
        }
    }

    TitlePill {
        text: Qt.locale().monthName(root.month, Locale.LongFormat) + " " + root.year
    }

    Row {
        anchors.right: parent.right
        spacing: root.grout

        Pill {
            visible: !root.onCurrentMonth
            text: "TODAY"
            button: true
            fill: Theme.color("lilac")
            onClicked: {
                root.showToday();
                root.keepOpen();
            }
        }

        Pill {
            text: "<"
            button: true
            fill: Theme.color("violet")
            onClicked: root.shift(-1)
        }

        Pill {
            text: ">"
            button: true
            fill: Theme.color("violet")
            onClicked: root.shift(1)
        }
    }

    Repeater {
        model: root.columns

        PopupText {
            required property int index

            x: root.columnX(index)
            y: root.pillHeight + root.grout
            width: root.columnWidth(index)
            height: root.weekdayHeight
            horizontalAlignment: Text.AlignHCenter
            text: Qt.locale().dayName((Qt.locale().firstDayOfWeek + index) % 7, Locale.ShortFormat)
            color: Theme.role("text_dim")
            font.pixelSize: 14
        }
    }

    Repeater {
        model: root.cells

        Rectangle {
            id: day

            required property var modelData
            required property int index
            readonly property bool isToday: CalendarGrid.isToday(modelData, root.today)

            x: root.columnX(index % root.columns)
            y: root.gridY + Math.floor(index / root.columns) * (root.pillHeight + root.grout)
            width: root.columnWidth(index % root.columns)
            height: root.pillHeight
            // Themes with plates: square cells, today a lit plate.
            radius: Theme.plates ? 2 : height / 2
            color: !isToday ? (Theme.plates ? "transparent" : Theme.color("black"))
                 : Theme.plates ? Qt.rgba(Theme.role("focus").r * 0.3, Theme.role("focus").g * 0.3, Theme.role("focus").b * 0.3, 1) : Theme.role("focus")
            border.width: Theme.plates ? (modelData.inMonth ? 1 : 0) : modelData.inMonth && !isToday ? Theme.geometry("border") : 0
            border.color: Theme.plates && isToday ? Theme.role("focus") : Theme.role("inactive")

            PopupText {
                anchors.centerIn: parent
                text: day.modelData.day
                color: day.isToday ? (Theme.plates ? Qt.lighter(Theme.role("focus"), 1.2) : Theme.role("text_on_color")) : day.modelData.inMonth ? Theme.color("almond") : Theme.role("text_dim")
            }
        }
    }

    WheelHandler {
        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
        onWheel: event => {
            root.wheelDelta += event.angleDelta.y;
            while (Math.abs(root.wheelDelta) >= root.wheelStep) {
                root.shift(root.wheelDelta > 0 ? -1 : 1);
                root.wheelDelta -= Math.sign(root.wheelDelta) * root.wheelStep;
            }
        }
    }
}
