import QtQuick
import QtQuick.Layouts
import ".."

// One readout line: label on the inner side, figures on the outer side, all uppercase.
// A label too long for its share of the width is cut after the last character that fits.
// figureChars > 0 gives every figure a fixed width of that many digits so columns line up.
Item {
    id: root

    property string label
    property var values: []
    property color labelColor: Theme.role("text_label")
    property color valueColor: Theme.role("text_label")
    property var valueColors: []          // optional per-column override of valueColor
    property int figureChars: 0
    readonly property int labelSize: 16
    readonly property int figureSize: 12

    TextMetrics {
        id: digits

        font.family: Theme.font("mono")
        font.hintingPreference: Font.PreferFullHinting
        font.pixelSize: root.figureSize
        text: "0".repeat(root.figureChars)
    }

    RowLayout {
        anchors.fill: parent
        spacing: Theme.geometry("g")

        Text {
            text: root.label
            textFormat: Text.PlainText      // a label may be a process's name
            color: root.labelColor
            // One line that breaks anywhere: a clean cut at the last whole character, no ellipsis.
            wrapMode: Text.WrapAnywhere
            maximumLineCount: 1
            font.family: Theme.displayFamily
            font.hintingPreference: Font.PreferFullHinting
            font.pixelSize: root.labelSize
            font.capitalization: Font.AllUppercase
            Layout.fillWidth: true
        }

        Repeater {
            model: root.values

            Text {
                required property string modelData
                required property int index

                text: modelData
                textFormat: Text.PlainText
                color: index < root.valueColors.length ? root.valueColors[index] : root.valueColor
                horizontalAlignment: Text.AlignRight
                font.family: Theme.font("mono")
                font.hintingPreference: Font.PreferFullHinting
                font.pixelSize: root.figureSize
                font.capitalization: Font.AllUppercase
                Layout.preferredWidth: root.figureChars > 0 ? digits.advanceWidth : implicitWidth
            }
        }
    }
}
