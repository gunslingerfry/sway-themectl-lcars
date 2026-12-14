import QtQuick
import ".."

// Butterscotch pill holding a black prompt and the entry field. Navigation keys are reported, not handled.
// In a theme with plates (Theme.plates) it is a plate instead: square, dark, outlined, and lettered in its colour.
// `plain` shows the typed text as written, in the body face, as for a command; else it is in capitals.
// The entry field exists only while `active`: a TextInput sets the pointer cursor, and Quickshell 0.3 aborts
// at exit when it tears down an item that was the last cursor owner of a window (QPixmap after QGuiApplication).
Rectangle {
    id: root

    property string prompt: "APPS"
    property bool active: true
    property bool plain: false
    property string text
    readonly property int inset: Theme.geometry("g")
    readonly property color tint: Theme.role("focus")

    signal moved(int delta)
    signal accepted()
    signal cancelled()

    function focusInput() {
        field.item?.forceActiveFocus();
    }

    implicitHeight: Theme.geometry("pill_h")
    radius: Theme.plates ? 2 : height / 2
    color: Theme.plates ? Qt.rgba(tint.r * 0.14, tint.g * 0.14, tint.b * 0.14, 1) : tint
    border.width: Theme.plates ? 1 : 0
    border.color: tint

    Text {
        id: label

        anchors {
            left: parent.left
            leftMargin: root.height / 2
            verticalCenter: parent.verticalCenter
        }
        text: root.prompt
        color: Theme.plates ? Qt.lighter(root.tint, 1.2) : Theme.role("text_on_color")
        font.family: Theme.displayFamily
        font.hintingPreference: Font.PreferFullHinting
        font.pixelSize: Theme.font("size_label")
        font.capitalization: Font.AllUppercase
    }

    Rectangle {
        id: slot

        anchors {
            left: label.right
            leftMargin: root.height / 2
            right: parent.right
            top: parent.top
            bottom: parent.bottom
            margins: root.inset
        }
        radius: Theme.plates ? 0 : height / 2
        color: Theme.color("black")
        border.width: Theme.plates ? 1 : 0
        border.color: Qt.darker(root.tint, 2)
        clip: true

        Loader {
            id: field

            anchors {
                fill: parent
                leftMargin: root.height / 2
                rightMargin: root.height / 2
            }
            active: root.active
            focus: true

            sourceComponent: TextInput {
                text: root.text
                onTextEdited: root.text = text
                verticalAlignment: TextInput.AlignVCenter
                color: Theme.role("text_label")
                selectionColor: Theme.role("focus")
                selectedTextColor: Theme.role("text_on_color")
                font.family: root.plain ? Theme.font("body") : Theme.displayFamily
                font.hintingPreference: Font.PreferFullHinting
                font.pixelSize: root.plain ? 18 : Theme.font("size_label")
                font.capitalization: root.plain ? Font.MixedCase : Font.AllUppercase
                cursorDelegate: Rectangle {
                    width: 2
                    color: Theme.role("text_label")
                }
                focus: true
                onAccepted: root.accepted()
                Keys.onEscapePressed: root.cancelled()
                Keys.onDownPressed: root.moved(1)
                Keys.onUpPressed: root.moved(-1)
                Keys.onTabPressed: root.moved(1)
                Keys.onBacktabPressed: root.moved(-1)
            }
        }
    }
}
