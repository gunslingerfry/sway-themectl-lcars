import QtQuick
import "../Frame"
import ".."

// Hairline theme: sidebar block with a large value above smaller detail lines, label in the
// bottom corner. The value is drawn at no more than `hairline.value_size` and shrinks to fit the
// width before it elides; the detail lines are in the block's colour. Value and details follow
// the label side. `details` adds any number of small lines after detail and detail2; `headless`
// leaves the large value out.
// Keeps the members of lcars/Sidebar/ValueBlock.qml; its height reserves the label's real height.
Block {
    id: root

    property string value
    property string detail
    property string detail2        // optional second small line under detail
    property var details: []       // more small lines, after those two
    property bool headless: false
    property int valueSize: 30
    property int detailSize: 16

    implicitHeight: body.implicitHeight + (label.length > 0 ? labelHeight : 0) + 2 * padding   // a blank label takes no height

    component Line: Text {
        width: parent.width
        textFormat: Text.PlainText      // values may be what a command printed: never markup
        horizontalAlignment: root.mirrored ? Text.AlignLeft : Text.AlignRight
        color: root.tone
        elide: Text.ElideRight
        font.family: Theme.displayFamily
        font.hintingPreference: Font.PreferFullHinting
        font.capitalization: Font.AllUppercase
        font.letterSpacing: 1
        font.pixelSize: Math.min(root.detailSize, Theme.lookup("hairline", "label_size", 10) + 2)
    }

    Column {
        id: body

        anchors {
            top: parent.top
            left: parent.left
            right: parent.right
            margins: root.padding
        }
        spacing: 2

        Line {
            visible: !root.headless
            text: root.value
            color: Theme.blockInk
            font.letterSpacing: 0
            font.pixelSize: Math.min(root.valueSize, Theme.lookup("hairline", "value_size", 22))
            fontSizeMode: Text.HorizontalFit
            minimumPixelSize: 11
        }

        Line {
            visible: root.detail !== ""
            text: root.detail
        }

        Line {
            visible: root.detail2 !== ""
            text: root.detail2
        }

        Repeater {
            model: root.details

            Line {
                required property var modelData

                text: String(modelData)
            }
        }
    }
}
