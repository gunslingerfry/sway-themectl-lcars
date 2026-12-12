import Quickshell
import Quickshell.Widgets
import QtQuick
import ".."

// One launcher row: icon, uppercase name, and the generic name at the right. An entry with no
// icon of its own gets the generic one. `glyph` is a character drawn where the icon goes, as for
// an emoji. `plain` is for text from the clipboard: no icon at all, and the name as it is
// written, in the body face.
// `chips` are colours, such as a theme's, drawn as a short bar of segments where the icon goes.
// `chipSlots` keeps room for that many chips and no icon, so names line up in a list of rows
// with fewer chips or none.
// Selected rows are a butterscotch pill with black text. In a conduit theme the selected row is a
// plate instead, dark, outlined, and lettered in its colour, and the others let the screen show.
Rectangle {
    id: root

    required property string name
    required property string genericName
    required property string icon
    property string glyph
    property bool plain: false
    property var chips: []
    property int chipSlots: 0
    property bool selected: false
    readonly property int padding: Theme.geometry("h") / 2
    readonly property int iconSize: 32
    readonly property int nameSize: 22
    readonly property bool plate: Theme.plates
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

    Item {
        id: image

        anchors {
            left: parent.left
            leftMargin: root.padding
            verticalCenter: parent.verticalCenter
        }
        width: root.chipSlots > 0 || root.chips.length > 0 ? chipBar.span(Math.max(root.chipSlots, root.chips.length))
             : root.glyph !== "" || !root.plain ? root.iconSize : 0
        height: root.iconSize

        IconImage {
            visible: root.glyph === "" && !root.plain && root.chips.length === 0 && root.chipSlots === 0
            implicitSize: root.iconSize
            asynchronous: true
            source: visible ? root.iconSource(root.icon) : ""
        }

        Text {
            visible: root.glyph !== ""
            anchors.centerIn: parent
            text: root.glyph
            textFormat: Text.PlainText
            font.pixelSize: 26
        }

        // On a black pill of its own, so the colours read on a selected row too.
        Rectangle {
            id: chipBar

            readonly property int chipWidth: 11
            readonly property int gap: 3

            // The width of a bar of `count` chips.
            function span(count) {
                return 2 * gap + 2 + count * (chipWidth + gap) - gap;
            }

            visible: root.chips.length > 0
            anchors.verticalCenter: parent.verticalCenter
            width: span(root.chips.length)
            height: 26
            radius: root.plate ? 2 : height / 2
            color: Theme.color("black")

            Row {
                anchors.centerIn: parent
                spacing: chipBar.gap

                Repeater {
                    model: root.chips

                    Rectangle {
                        required property string modelData
                        required property int index
                        readonly property real end: root.plate ? 0 : height / 2

                        width: chipBar.chipWidth
                        height: chipBar.height - 2 * chipBar.gap - 2
                        color: modelData
                        topLeftRadius: index === 0 ? end : 0
                        bottomLeftRadius: index === 0 ? end : 0
                        topRightRadius: index === root.chips.length - 1 ? end : 0
                        bottomRightRadius: index === root.chips.length - 1 ? end : 0
                    }
                }
            }
        }
    }

    Text {
        id: title

        anchors {
            left: image.right
            leftMargin: image.width > 0 ? root.padding / 2 : 0
            right: detail.left
            rightMargin: root.padding / 2
            verticalCenter: parent.verticalCenter
        }
        text: root.name
        textFormat: Text.PlainText      // a name is shown as it is written: copied text may hold markup
        color: root.textColor
        elide: Text.ElideRight
        font.family: root.plain ? Theme.font("body") : Theme.displayFamily
        font.hintingPreference: Font.PreferFullHinting
        font.pixelSize: root.plain ? 18 : root.nameSize
        font.capitalization: root.plain ? Font.MixedCase : Font.AllUppercase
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
        textFormat: Text.PlainText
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
