import QtQuick
import "../Frame"
import ".."

// Sidebar block: a large value above smaller detail lines, label in the bottom corner.
// Value and details follow the label side and elide when they do not fit. `details` adds any
// number of small lines after detail and detail2; `headless` leaves the large value out.
Block {
    id: root

    property string value
    property string detail
    property string detail2        // optional second small line under detail
    property var details: []       // more small lines, after those two
    property bool headless: false
    property int valueSize: 30
    property int detailSize: 16

    FontMetrics {
        id: labelMetrics

        font.family: Theme.displayFamily
        font.hintingPreference: Font.PreferFullHinting
        font.pixelSize: root.labelSize
    }

    implicitHeight: body.implicitHeight + (label.length > 0 ? labelMetrics.height : 0) + 2 * padding   // a blank label takes no height

    component Line: Text {
        width: parent.width
        textFormat: Text.PlainText      // values may be what a command printed: never markup
        horizontalAlignment: root.mirrored ? Text.AlignLeft : Text.AlignRight
        color: Theme.blockInk
        elide: Text.ElideRight
        font.family: Theme.displayFamily
        font.hintingPreference: Font.PreferFullHinting
        font.capitalization: Font.AllUppercase
    }

    Column {
        id: body

        anchors {
            top: parent.top
            left: parent.left
            right: parent.right
            margins: root.padding
        }

        Line {
            visible: !root.headless
            text: root.value
            font.pixelSize: root.valueSize
        }

        Line {
            visible: root.detail !== ""
            text: root.detail
            font.pixelSize: root.detailSize
        }

        Line {
            visible: root.detail2 !== ""
            text: root.detail2
            font.pixelSize: root.detailSize
        }

        Repeater {
            model: root.details

            Line {
                required property var modelData

                text: String(modelData)
                font.pixelSize: root.detailSize
            }
        }
    }
}
