import QtQuick
import QtQuick.Layouts

// Top and bottom LCARS bars with elbows at the four outer corners. The geometry tokens (bar height
// h, side width W, outer radius R, inner radius r, grout g, and chamfer for straight-cut corners)
// arrive as properties, so the component needs no theme. The top-left elbow carries the registry text; the top bar ends in a slate pill.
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
    // Text on a bar is never taller than the bar allows, as on the frame's bars.
    readonly property int barLabelSize: Math.min(labelSize, Math.round(barH * 0.72))
    readonly property string registry: "LCARS 47 · " + host.toUpperCase() + " · " + output.toUpperCase()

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
}
