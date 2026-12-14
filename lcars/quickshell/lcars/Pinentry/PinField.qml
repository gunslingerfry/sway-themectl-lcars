import QtQuick
import ".."
import "Answer.js" as Answer

// A passphrase field that shows one dot for each character, and never the characters: the editor
// itself is invisible. Enter emits accepted(); `wrong` outlines it in the alert colour. The text
// is never logged; clear() empties it.
Item {
    id: root

    readonly property alias length: input.length
    readonly property alias text: input.text
    property bool wrong: false
    readonly property bool plate: Theme.plates
    readonly property int grout: Theme.geometry("g")
    readonly property int dotSize: 8
    readonly property int room: Math.max(1, Math.floor((width - height) / (dotSize + grout)) - 1)
    readonly property color ink: Theme.color("almond")

    signal accepted()

    function clear() {
        input.clear();
    }

    function take() {
        input.forceActiveFocus();
    }

    implicitHeight: Theme.geometry("h")
    activeFocusOnTab: false

    Rectangle {
        anchors.fill: parent
        radius: root.plate ? 2 : height / 2
        color: root.plate ? Qt.rgba(root.ink.r * 0.06, root.ink.g * 0.06, root.ink.b * 0.06, 1) : Theme.color("black")
        border.width: root.plate ? 1 : Theme.geometry("border")
        border.color: root.wrong ? Theme.role("urgent") : input.activeFocus ? Theme.role("focus") : Theme.color("lilac")
    }

    Row {
        anchors {
            left: parent.left
            leftMargin: root.height / 2
            verticalCenter: parent.verticalCenter
        }
        spacing: root.grout

        Repeater {
            model: Answer.dots(input.length, root.room)

            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                width: root.dotSize
                height: root.dotSize
                radius: root.plate ? 1 : width / 2
                color: root.ink
            }
        }

        Rectangle {
            id: caret

            anchors.verticalCenter: parent.verticalCenter
            width: 2
            height: root.dotSize * 2
            color: root.ink
            visible: input.activeFocus

            SequentialAnimation on opacity {
                running: caret.visible
                loops: Animation.Infinite

                NumberAnimation { to: 0; duration: 500 }
                NumberAnimation { to: 1; duration: 500 }
            }
        }
    }

    MouseArea {
        anchors.fill: parent
        onPressed: input.forceActiveFocus()
    }

    TextInput {
        id: input

        width: 1
        height: 1
        opacity: 0
        activeFocusOnTab: true
        echoMode: TextInput.Password
        passwordMaskDelay: 0
        maximumLength: 2048
        inputMethodHints: Qt.ImhSensitiveData | Qt.ImhNoPredictiveText | Qt.ImhNoAutoUppercase | Qt.ImhHiddenText
        onAccepted: root.accepted()
        onTextChanged: root.wrong = false
    }
}
