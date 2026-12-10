import QtQuick
import "Hair"

// Hairline theme: a small square-cornered box outlined and lettered in `fill`, in the label face;
// hovered, its outline is at full strength over a faint wash. `lit` (new here) makes it a solid box
// in `fill` with `text_on_color` lettering, for a switch that is on. A pill that is not
// `interactive` is a plain label with a bright 2 px mark at its left end, no box.
// Keeps the members of lcars-notify/Pill.qml: `labelSize` is the most the label is drawn at, and
// the implicit size is the label's width plus the height, as in the base.
Rectangle {
    id: root

    property string text
    property color fill: Theme.color("butterscotch")
    property int labelSize: Theme.font("size_label") - 4
    property bool interactive: true
    property bool lit: false

    signal clicked()

    readonly property bool hovered: interactive && mouse.containsMouse

    implicitHeight: Theme.geometry("h")
    implicitWidth: label.implicitWidth + height
    radius: 0
    color: lit ? fill : hovered ? Qt.alpha(fill, 0.12) : "transparent"
    border.width: interactive || lit ? Theme.lookup("hairline", "line", 1) : 0
    border.color: Qt.alpha(fill, hovered || lit ? 1 : 0.75)

    Rectangle {
        visible: !root.interactive && !root.lit
        anchors.verticalCenter: parent.verticalCenter
        width: 2
        height: Math.min(root.height, label.implicitHeight + 4)
        color: root.fill
    }

    Label {
        id: label

        anchors.centerIn: parent
        text: root.text
        color: root.lit ? Theme.role("text_on_color") : root.fill
        font.pixelSize: Math.min(root.labelSize, Theme.lookup("hairline", "label_size", 10))
    }

    MouseArea {
        id: mouse

        anchors.fill: parent
        enabled: root.interactive
        hoverEnabled: true
        onClicked: root.clicked()
    }
}
