import Quickshell
import Quickshell.Wayland
import QtQuick

// The mark on one screen: the outline round the part of the recorded area that lies on it, and
// the clock pill if the area's left edge is here. Both sit just outside the area, so the
// recording, which takes only what is inside, never shows them. Where the area runs to the
// screen's edge that side of the outline has nowhere to go, and a recording of the whole screen
// gets no clock. Click-through, and no surface on a screen the area does not touch.
// The look comes from the active theme: the urgent colour, the display face, the border width,
// the bar height, and the pill's word, `labels.recording` in tokens.json (default REC).
PanelWindow {
    id: root

    required property var monitor       // the screen this mark is for
    required property rect desk         // the recorded area, in desk coordinates
    required property real since        // when the recording began, in epoch seconds

    readonly property color tone: Theme.role("urgent")
    readonly property color ink: Theme.role("text_on_color")
    readonly property string label: Theme.label("recording", "REC")
    readonly property int line: Math.max(1, Theme.geometry("border"))     // the outline's thickness
    readonly property int gap: Theme.geometry("g")                         // between the outline and the clock

    // The recorded area in this screen's own coordinates.
    readonly property rect area: Qt.rect(desk.x - monitor.x, desk.y - monitor.y, desk.width, desk.height)
    readonly property bool touched: area.x < monitor.width && area.x + area.width > 0
                                    && area.y < monitor.height && area.y + area.height > 0
    property real now: Date.now() / 1000
    readonly property int elapsed: Math.max(0, Math.floor(now - since))

    // 83 -> "01:23", 3723 -> "1:02:03"
    function clockText(seconds) {
        const two = n => String(n).padStart(2, "0");
        const hours = Math.floor(seconds / 3600);
        const minutes = Math.floor(seconds % 3600 / 60);
        return (hours > 0 ? hours + ":" + two(minutes) : two(minutes)) + ":" + two(seconds % 60);
    }

    // `monitor`, not the window's own `screen`, is read above: `screen` changes as the window is
    // shown, and showing depends on where the area lies.
    screen: monitor
    visible: touched
    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    mask: Region {}
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "lcars-mark"

    Timer {
        interval: 1000
        running: root.visible
        repeat: true
        triggeredOnStart: true
        onTriggered: root.now = Date.now() / 1000
    }

    Rectangle {     // the outline: its border is the `line` pixels outside the area
        x: root.area.x - root.line
        y: root.area.y - root.line
        width: root.area.width + 2 * root.line
        height: root.area.height + 2 * root.line
        color: "transparent"
        border.width: root.line
        border.color: root.tone
    }

    Rectangle {     // the clock pill
        id: clock

        readonly property int pad: Math.round(height / 2)
        // The first of these spots that is on the screen: under the area's left end, over it,
        // beside it on the left, beside it on the right. None when the area leaves no room.
        readonly property point spot: {
            const area = root.area, reach = root.line + root.gap;
            const left = Math.max(0, Math.min(root.width - width, area.x - root.line));
            const top = Math.max(0, Math.min(root.height - height, area.y - root.line));
            if (area.y + area.height + reach + height <= root.height) {
                return Qt.point(left, area.y + area.height + reach);
            }
            if (area.y - reach - height >= 0) {
                return Qt.point(left, area.y - reach - height);
            }
            if (area.x - reach - width >= 0) {
                return Qt.point(area.x - reach - width, top);
            }
            if (area.x + area.width + reach + width <= root.width) {
                return Qt.point(area.x + area.width + reach, top);
            }
            return Qt.point(-1, -1);
        }

        visible: spot.x >= 0 && root.area.x >= 0 && root.area.x < root.monitor.width
        x: spot.x
        y: spot.y
        width: content.implicitWidth + 2 * pad
        height: Math.max(20, Theme.geometry("h"))
        radius: height / 2
        color: root.tone

        Row {
            id: content

            anchors.centerIn: parent
            spacing: Math.round(clock.height / 4)

            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                width: Math.round(clock.height / 3)
                height: width
                radius: width / 2
                color: root.ink
            }

            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: root.label
                color: root.ink
                font.family: Theme.displayFamily
                font.pixelSize: Math.round(clock.height * 0.68)
            }

            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: root.clockText(root.elapsed)
                color: root.ink
                font.family: Theme.displayFamily
                font.pixelSize: Math.round(clock.height * 0.68)
                font.features: {
                    "tnum": 1
                }
            }
        }
    }
}
