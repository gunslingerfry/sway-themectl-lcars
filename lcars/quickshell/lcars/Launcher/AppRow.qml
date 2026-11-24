import Quickshell
import Quickshell.Widgets
import QtQuick
import ".."

// One launcher row: icon, uppercase name, and the generic name at the right.
// Selected rows are a butterscotch pill with black text. In a conduit theme the selected row is a
// plate instead, dark, outlined, and lettered in its colour, and the others let the screen show.
Rectangle {
    id: root

    required property string name
    required property string genericName
    required property string icon
    property bool selected: false
    readonly property int padding: Theme.geometry("h") / 2
    readonly property int iconSize: 32
    readonly property int nameSize: 22
    readonly property bool plate: Theme.conduit
    readonly property color tint: Theme.role("focus")
    readonly property color textColor: !selected ? Theme.role("text_label") : plate ? Qt.lighter(tint, 1.2) : Theme.role("text_on_color")

    signal clicked()
    signal hovered()

    // Theme icon name or absolute path as an IconImage source.
    function iconSource(name) {
        if (name.startsWith("/")) {
            return "file://" + name;
        }
        return Quickshell.iconPath(name, "application-x-executable");
    }

    radius: plate ? 2 : height / 2
    color: plate ? (selected ? Qt.rgba(tint.r * 0.14, tint.g * 0.14, tint.b * 0.14, 1) : "transparent") : selected ? tint : Theme.color("black")
    border.width: plate && selected ? 1 : 0
    border.color: tint

    IconImage {
        id: image

        anchors {
            left: parent.left
            leftMargin: root.padding
            verticalCenter: parent.verticalCenter
        }
        implicitSize: root.iconSize
        asynchronous: true
        source: root.iconSource(root.icon)
    }

    Text {
        id: title

        anchors {
            left: image.right
            leftMargin: root.padding / 2
            right: detail.left
            rightMargin: root.padding / 2
            verticalCenter: parent.verticalCenter
        }
        text: root.name
        color: root.textColor
        elide: Text.ElideRight
        font.family: Theme.displayFamily
        font.hintingPreference: Font.PreferFullHinting
        font.pixelSize: root.nameSize
        font.capitalization: Font.AllUppercase
    }

    Text {
        id: detail

        anchors {
            right: parent.right
            rightMargin: root.padding
            verticalCenter: parent.verticalCenter
        }
        width: Math.min(implicitWidth, root.width / 3)
        text: root.genericName
        horizontalAlignment: Text.AlignRight
        color: root.selected ? root.textColor : Theme.role("text_dim")
        elide: Text.ElideRight
        font.family: Theme.displayFamily
        font.hintingPreference: Font.PreferFullHinting
        font.pixelSize: Theme.font("size_body") + 2
        font.capitalization: Font.AllUppercase
    }

    MouseArea {
        anchors.fill: parent
        hoverEnabled: true
        onPositionChanged: root.hovered()
        onClicked: root.clicked()
    }
}
