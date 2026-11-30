import Quickshell
import Quickshell.Wayland
import QtQuick

// Bottom-centre pill on one output. Click-through.
PanelWindow {
    id: root

    required property string outputName
    property bool shown: false
    property string label
    property real fraction: 0
    property bool muted: false
    readonly property int pillWidth: 440

    visible: shown && Outputs.isFocused(outputName)
    anchors.bottom: true
    margins.bottom: Outputs.insetBottom()
    implicitWidth: pillWidth
    implicitHeight: Theme.geometry("pill_h")
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    mask: Region {}
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "lcars-osd"

    Rectangle {
        anchors.fill: parent
        radius: height / 2
        color: Theme.color("black")
        border.width: Theme.geometry("border")
        border.color: root.muted ? Theme.role("warning") : Theme.color("orange")

        Text {
            id: name

            anchors {
                left: parent.left
                leftMargin: parent.height / 2
                verticalCenter: parent.verticalCenter
            }
            text: root.muted ? "Muted" : root.label
            textFormat: Text.PlainText
            color: root.muted ? Theme.role("warning") : Theme.color("almond")
            font.family: Theme.displayFamily
            font.hintingPreference: Font.PreferFullHinting
            font.pixelSize: Theme.font("size_bar")
            font.capitalization: Font.AllUppercase
        }

        Text {
            id: percent

            anchors {
                right: parent.right
                rightMargin: parent.height / 2
                verticalCenter: parent.verticalCenter
            }
            width: contentWidth
            text: Math.round(root.fraction * 100) + "%"
            color: Theme.role("text_body")
            font.family: Theme.displayFamily
            font.hintingPreference: Font.PreferFullHinting
            font.pixelSize: Theme.font("size_bar")
        }

        Meter {
            anchors {
                left: name.right
                right: percent.left
                margins: Theme.geometry("g") * 2
                verticalCenter: parent.verticalCenter
            }
            height: Theme.geometry("h") - Theme.geometry("g")
            fraction: root.muted ? 0 : root.fraction
        }
    }
}
