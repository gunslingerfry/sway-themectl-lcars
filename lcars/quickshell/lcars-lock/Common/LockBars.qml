import QtQuick
import QtQuick.Layouts

// Top and bottom LCARS bars with elbows at the four outer corners. The geometry tokens (bar height
// h, side width W, outer radius R, inner radius r, grout g, and chamfer for straight-cut corners)
// arrive as properties, so the component needs no theme. The top-left elbow carries the registry text, which opens with
// `registryName`, the theme's `registry` label; the top bar ends in a slate pill.
// With sweepOn, a soft band of light crosses the top bar every 10 to 12 seconds, as on the frame's header.
Item {
    id: root

    property int barH: 28
    property int sideW: 192
    property int outerR: 128
    property int innerR: 64
    property bool chamfer: false
    property int grout: 6
    property string fontFamily: "Antonio"
    property int labelSize: 26
    property string registryName: "LCARS 47"
    property string host
    property string output
    property string statusText: "SESSION LOCKED"
    property color primary: "#eb943a"
    property color secondary: "#ea9c72"
    property color tertiary: "#baa4e5"
    property color quaternary: "#8a72a7"
    property color slate: "#52526a"
    property color onColor: "#000000"
    property color statusColor: "#f5f6fa"
    property bool sweepOn: false        // the header sweep runs only while this is true and the item is visible
    property color sweepColor: "#ffd9a8"
    // Text on a bar is never taller than the bar allows, as on the frame's bars.
    readonly property int barLabelSize: Math.min(labelSize, Math.round(barH * 0.72))
    readonly property string registry: registryName + " · " + host.toUpperCase() + " · " + output.toUpperCase()

    component Elbow: BarElbow {
        barH: root.barH
        sideW: root.sideW
        outerR: root.outerR
        innerR: root.innerR
        chamfer: root.chamfer
        fontFamily: root.fontFamily
        labelSize: root.barLabelSize
        labelColor: root.onColor
    }

    component Segment: Rectangle {
        Layout.preferredHeight: root.barH
        Layout.alignment: Qt.AlignTop
    }

    RowLayout {
        anchors {
            top: parent.top
            left: parent.left
            right: parent.right
        }
        spacing: root.grout

        Elbow {
            corner: "topLeft"
            fill: root.primary
            label: root.registry
            Layout.alignment: Qt.AlignTop
        }
        Segment {
            Layout.preferredWidth: 160
            color: root.secondary
        }
        Segment {
            Layout.fillWidth: true
            color: root.tertiary
        }
        Rectangle {
            Layout.preferredHeight: root.barH - root.grout
            Layout.preferredWidth: statusLabel.implicitWidth + root.barH
            Layout.alignment: Qt.AlignTop
            Layout.topMargin: root.grout / 2
            radius: height / 2
            color: root.slate

            Text {
                id: statusLabel

                anchors.centerIn: parent
                text: root.statusText
                color: root.statusColor
                font.family: root.fontFamily
                font.hintingPreference: Font.PreferFullHinting
                font.pixelSize: root.barLabelSize
                font.capitalization: Font.AllUppercase
            }
        }
        Elbow {
            corner: "topRight"
            fill: root.primary
            Layout.alignment: Qt.AlignTop
        }
    }

    RowLayout {
        anchors {
            bottom: parent.bottom
            left: parent.left
            right: parent.right
        }
        spacing: root.grout

        Elbow {
            corner: "bottomLeft"
            fill: root.primary
            Layout.alignment: Qt.AlignBottom
        }
        Segment {
            Layout.preferredWidth: 96
            Layout.alignment: Qt.AlignBottom
            color: root.quaternary
        }
        Segment {
            Layout.fillWidth: true
            Layout.alignment: Qt.AlignBottom
            color: root.secondary
        }
        Segment {
            Layout.preferredWidth: 240
            Layout.alignment: Qt.AlignBottom
            color: root.primary
        }
        Elbow {
            corner: "bottomRight"
            fill: root.primary
            Layout.alignment: Qt.AlignBottom
        }
    }

    // The header sweep: one band of light, slid across the top bar and clipped to its straight
    // run between the corners' curves, so it never lights the black outside an elbow. It does
    // faintly tint the grout between the bar's pieces and the black round the status pill.
    Item {
        id: sweep

        readonly property int bandWidth: 140
        readonly property real bandAlpha: 0.25
        readonly property int sweepMs: 2400
        readonly property int minGapMs: 10000
        readonly property int maxGapMs: 12000

        anchors {
            top: parent.top
            left: parent.left
            right: parent.right
            leftMargin: root.outerR
            rightMargin: root.outerR
        }
        height: root.barH
        clip: true
        visible: animation.running

        Timer {
            running: root.sweepOn && root.visible
            repeat: true
            interval: sweep.minGapMs + Math.random() * (sweep.maxGapMs - sweep.minGapMs)
            onTriggered: {
                animation.restart();
                interval = sweep.minGapMs + Math.random() * (sweep.maxGapMs - sweep.minGapMs);
            }
        }

        Rectangle {
            id: band

            width: sweep.bandWidth
            height: parent.height
            x: -width
            gradient: Gradient {
                orientation: Gradient.Horizontal

                GradientStop { position: 0; color: Qt.alpha(root.sweepColor, 0) }
                GradientStop { position: 0.5; color: Qt.alpha(root.sweepColor, sweep.bandAlpha) }
                GradientStop { position: 1; color: Qt.alpha(root.sweepColor, 0) }
            }
        }

        NumberAnimation {
            id: animation

            target: band
            property: "x"
            from: -sweep.bandWidth
            to: sweep.width
            duration: sweep.sweepMs
            easing.type: Easing.InOutSine
        }
    }
}
