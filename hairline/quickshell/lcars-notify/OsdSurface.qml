import Quickshell
import Quickshell.Wayland
import QtQuick
import "Hair"

// Hairline theme: the volume and brightness display as a small panel at the bottom centre of one
// output: the ground colour at 92% with an outline and corner brackets, the name as a label in the
// label face, the level as a tick bar, and the percentage in the display face; all in the warning
// colour while muted. Click-through.
// Keeps the members of lcars-notify/OsdSurface.qml, its window, its size, and its place.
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

    Panel {
        id: face

        anchors.fill: parent
        tone: root.muted ? Theme.role("warning") : Theme.color("orange")

        Label {
            id: name

            anchors {
                left: parent.left
                leftMargin: 2 * Theme.geometry("g")
                verticalCenter: parent.verticalCenter
            }
            text: root.muted ? "Muted" : root.label
            color: face.tone
        }

        Text {
            id: percent

            anchors {
                right: parent.right
                rightMargin: 2 * Theme.geometry("g")
                verticalCenter: parent.verticalCenter
            }
            width: contentWidth
            text: Math.round(root.fraction * 100) + "%"
            color: root.muted ? face.tone : Theme.role("text_body")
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
            fill: face.tone
            fraction: root.muted ? 0 : root.fraction
        }
    }
}
