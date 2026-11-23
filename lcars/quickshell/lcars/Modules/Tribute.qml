import Quickshell
import Quickshell.Wayland
import QtQuick
import ".."

// Memorial card centred on `screen`, with the credit its photograph's licence asks for (see
// assets/tribute-attribution.txt). Opened only through show(); nothing is drawn while closed.
// Closes on click, on Escape, or after displaySeconds.
Scope {
    id: root

    required property var screen
    readonly property int displaySeconds: 12
    readonly property url imageSource: "file://" + Quickshell.env("HOME") + "/.config/themes/active/assets/tribute.jpg"
    readonly property int bracketWidth: 48
    readonly property int imageWidth: 560
    readonly property int imageHeight: 840
    readonly property int grout: Theme.geometry("g")
    property bool shown: false

    function show() {
        shown = true;
        closeTimer.restart();
    }

    function hide() {
        shown = false;
        closeTimer.stop();
    }

    Timer {
        id: closeTimer

        interval: root.displaySeconds * 1000
        onTriggered: root.hide()
    }

    PanelWindow {
        screen: root.screen
        visible: root.shown
        implicitWidth: card.width
        implicitHeight: card.height
        exclusionMode: ExclusionMode.Ignore
        color: "transparent"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "lcars-popup"
        WlrLayershell.keyboardFocus: root.shown ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None

        Rectangle {
            id: card

            focus: true
            width: root.bracketWidth + root.grout + column.width
            height: column.height
            color: Theme.color("black")
            Keys.onEscapePressed: root.hide()

            Rectangle {
                id: bracket

                width: root.bracketWidth
                height: parent.height
                color: Theme.color("orange")
                topLeftRadius: width / 2
                bottomLeftRadius: width / 2
            }

            Column {
                id: column

                x: bracket.width + root.grout
                spacing: root.grout

                Image {
                    id: photo

                    visible: status === Image.Ready
                    width: visible ? root.imageWidth : 0
                    height: visible ? root.imageHeight : 0
                    source: root.shown ? root.imageSource : ""
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                }

                Column {
                    leftPadding: root.grout
                    rightPadding: root.grout
                    topPadding: root.grout
                    bottomPadding: root.grout
                    width: root.imageWidth

                    Text {
                        text: "PATRICK STEWART"
                        color: Theme.role("text_label")
                        font.family: Theme.displayFamily
                        font.hintingPreference: Font.PreferFullHinting
                        font.pixelSize: 40
                    }

                    Text {
                        text: "1940 – 2026"
                        color: Theme.role("text_label")
                        font.family: Theme.displayFamily
                        font.hintingPreference: Font.PreferFullHinting
                        font.pixelSize: 28
                    }

                    // The photograph's licence asks for its credit wherever it is shown.
                    Text {
                        visible: photo.visible
                        topPadding: root.grout
                        text: "PHOTO: BETH MADISON · CC BY 2.0 · CROPPED"
                        color: Theme.role("text_body")
                        font.family: Theme.displayFamily
                        font.hintingPreference: Font.PreferFullHinting
                        font.pixelSize: 16
                    }
                }
            }

            MouseArea {
                anchors.fill: parent
                onClicked: root.hide()
            }
        }
    }
}
