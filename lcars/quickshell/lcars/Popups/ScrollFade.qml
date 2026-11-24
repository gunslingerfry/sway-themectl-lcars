import QtQuick
import ".."

// Marks rows hidden past one edge of a Flickable: a fade to `shade` with an arrow on it.
// Shown only while `flickable` can still scroll toward that edge. Place it as a sibling of the
// Flickable; it takes no clicks, so the row under it still answers.
Rectangle {
    id: root

    required property Flickable flickable
    property bool atBottom: true
    property color shade: Theme.color("black")
    readonly property bool more: atBottom ? !flickable.atYEnd : !flickable.atYBeginning
    readonly property color clear: Qt.rgba(shade.r, shade.g, shade.b, 0)

    x: flickable.x
    y: atBottom ? flickable.y + flickable.height - height : flickable.y
    width: flickable.width
    height: Theme.geometry("h")
    opacity: more ? 1 : 0
    visible: opacity > 0
    gradient: Gradient {
        GradientStop {
            position: 0
            color: root.atBottom ? root.clear : root.shade
        }

        GradientStop {
            position: 0.8
            color: root.atBottom ? root.shade : root.clear
        }
    }

    Behavior on opacity {
        NumberAnimation {
            duration: 120
        }
    }

    Text {
        anchors {
            horizontalCenter: parent.horizontalCenter
            top: root.atBottom ? undefined : parent.top
            bottom: root.atBottom ? parent.bottom : undefined
        }
        text: root.atBottom ? "▼" : "▲"
        color: Theme.role("focus")
        font.pixelSize: 12
    }
}
