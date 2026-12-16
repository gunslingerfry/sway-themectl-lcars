import QtQuick
import Quickshell
import "../Frame"
import "../Popups"
import ".."

// The to-do list's block: how many items are open and, above that, the item marked in the window
// to show here, on up to two lines. With none marked the block is the height of one line.
// A click opens the list's window (Popups/TodoPopup), where items are added, checked off, marked,
// and brought back. The list itself is TodoList.
Block {
    id: root

    readonly property var screen: QsWindow.window?.screen ?? null
    readonly property int count: TodoList.items.length
    readonly property string line: Theme.relabel(label) + " " + count   // its one line on a strip

    label: "Tasks"
    quiet: count === 0
    hoverable: true
    // The marked item above the label line, which carries the count at its other end.
    implicitHeight: shownText.implicitHeight + labelHeight + 2 * padding
    onClicked: PopupState.toggle("todo")
    Component.onCompleted: PopupState.register("todo", root)

    Text {
        anchors {
            left: root.mirrored ? undefined : parent.left
            right: root.mirrored ? parent.right : undefined
            margins: root.padding
        }
        y: root.labelItem.y + root.labelItem.baselineOffset - baselineOffset   // baselines matched
        text: root.count
        color: Theme.blockInk
        font.family: Theme.displayFamily
        font.hintingPreference: Font.PreferFullHinting
        font.pixelSize: 28
    }

    Text {
        id: shownText

        anchors {
            top: parent.top
            left: parent.left
            right: parent.right
            margins: root.padding
        }
        horizontalAlignment: root.mirrored ? Text.AlignLeft : Text.AlignRight
        text: TodoList.shown !== "" ? TodoList.shown : " "
        textFormat: Text.PlainText
        color: Theme.blockInk
        wrapMode: Text.Wrap
        maximumLineCount: 2
        elide: Text.ElideRight
        font.family: Theme.displayFamily
        font.hintingPreference: Font.PreferFullHinting
        font.pixelSize: root.labelSize
        font.capitalization: Font.AllUppercase
    }
}
