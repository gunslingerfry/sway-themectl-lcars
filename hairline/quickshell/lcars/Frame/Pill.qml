import QtQuick
import Quickshell
import ".."

// Hairline theme: small indicator, a square-cornered box outlined and lettered in its state's
// colour. Precedence: urgent, active, empty, plain. Selected (urgent, active, or given the
// `active` role's colour, which is how the workspaces mark the focused one) it is a solid box in
// that colour with `text_on_color` lettering; empty, it is outlined in the dim text colour.
// Keeps the members of lcars/Frame/Pill.qml; cracked, fault, place, and lit are inert here.
Rectangle {
    id: root

    property color fill: Theme.role("inactive")
    property string text                 // the number, display face
    property string detail               // workspace label and icon glyphs, Nerd Font, drawn larger
    property bool active: false
    property bool urgent: false
    property bool empty: false
    property bool cracked: false
    property real fault: 0
    readonly property int padding: Theme.geometry("h") / 2

    signal clicked()

    property real place: 0
    readonly property real lit: Theme.conduit ? Surge.near(place) : 0

    function locate() {
        const mid = mapToItem(null, width / 2, height / 2);
        place = Surge.place(mid.x + (QsWindow.window?.screen?.x ?? 0), mid.y);
    }

    implicitWidth: content.implicitWidth + 2 * padding
    implicitHeight: Theme.geometry("h") - Theme.geometry("g")   // one grout of air inside the bar
    readonly property color state: urgent ? Theme.role("urgent") : active ? Theme.role("focus") : empty ? Theme.role("text_dim") : fill
    readonly property real glow: (active || urgent ? 0.32 : 0.1) + 0.2 * lit
    readonly property bool selected: urgent || active || lit > 0 || (!empty && Qt.colorEqual(fill, Theme.role("active")))

    radius: 0
    color: selected ? state : "transparent"
    border.width: 1
    border.color: selected ? state : Qt.alpha(state, empty ? 0.6 : 0.75)

    readonly property color textColor: selected ? Theme.role("text_on_color") : state

    Row {
        id: content

        anchors.centerIn: parent
        spacing: 9

        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: root.text
            textFormat: Text.PlainText
            color: root.textColor
            font.family: Theme.lookup("hairline", "label_font", Theme.displayFamily)
            font.hintingPreference: Font.PreferFullHinting
            font.pixelSize: Math.min(root.height - 8, Theme.lookup("hairline", "label_size", 10))
            font.letterSpacing: 1
            font.capitalization: Font.AllUppercase
            renderType: Text.NativeRendering
        }

        Text {
            anchors.verticalCenter: parent.verticalCenter
            visible: root.detail.length > 0
            text: root.detail
            textFormat: Text.PlainText
            color: root.textColor
            font.family: Theme.font("mono_nerd")
            font.hintingPreference: Font.PreferFullHinting
            font.pixelSize: root.height - 4
        }
    }

    MouseArea {
        anchors.fill: parent
        onClicked: root.clicked()
    }
}
