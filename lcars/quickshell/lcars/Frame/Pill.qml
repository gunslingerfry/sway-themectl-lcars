import QtQuick
import Quickshell
import QtQuick.Shapes
import ".."

// Small indicator pill. Precedence: urgent, active, empty, plain.
// One that is a `button` shows that it answers a click: lit a little under the pointer, and more while
// held down. While `busy` its glyph turns, for what the click asked for and has not come yet.
// In a conduit theme it is a small bare screen instead: square, dark, outlined and lettered in
// its state's colour, the active one lit brighter.
Rectangle {
    id: root

    property color fill: Theme.role("inactive")
    property string text                 // the number, Antonio
    property string detail               // workspace label and icon glyphs, Nerd Font, drawn larger
    property bool active: false
    property bool urgent: false
    property bool empty: false
    property bool cracked: false         // conduit themes: the left end of the screen is broken and dark
    property real fault: 0               // conduit themes: 0..1, where below 0.3 the picture stutters now and then
    property bool button: false          // it answers a click, and shows it under the pointer
    property bool busy: false            // its glyph turns
    readonly property int padding: Theme.geometry("h") / 2

    signal clicked()

    // Where it lies round the sweep's loop, and how lit it is as the light passes (conduit themes).
    property real place: 0
    readonly property real lit: Theme.conduit ? Surge.near(place) : 0

    function locate() {
        const mid = mapToItem(null, width / 2, height / 2);
        place = Surge.place(mid.x + (QsWindow.window?.screen?.x ?? 0), mid.y);
    }

    // Layout can move this after it was first placed, so find the spot again as each lap begins.
    Connections {
        target: Surge

        function onSweepingChanged() {
            if (Surge.sweeping) {
                root.locate();
            }
        }
    }

    Component.onCompleted: Qt.callLater(locate)
    onXChanged: Qt.callLater(locate)
    onWidthChanged: Qt.callLater(locate)

    implicitWidth: content.implicitWidth + 2 * padding
    implicitHeight: Theme.geometry("h") - Theme.geometry("g")   // one grout of air inside the bar
    readonly property color state: urgent ? Theme.role("urgent") : active ? Theme.role("focus") : empty ? Theme.role("text_dim") : fill
    readonly property real glow: (active || urgent ? 0.32 : 0.1) + 0.2 * lit

    radius: Theme.conduit ? 2 : height / 2
    color: Theme.conduit ? Qt.rgba(state.r * glow, state.g * glow, state.b * glow, 1)
         : urgent ? Theme.role("urgent") : active ? Theme.role("focus") : empty ? Theme.color("black") : fill
    border.width: Theme.conduit ? 1 : empty && !urgent && !active ? Theme.geometry("border") : 0
    border.color: Theme.conduit ? Qt.lighter(state, 1 + 0.8 * lit) : Theme.role("inactive")

    readonly property color textColor: Theme.conduit ? Qt.lighter(state, 1.25 + 0.6 * lit)
                                     : empty && !urgent && !active ? Theme.role("text_dim") : Theme.role("text_on_color")

    SequentialAnimation on opacity {
        running: Theme.conduit && root.fault > 0 && root.fault < 0.3 && Fx.drift
        loops: Animation.Infinite

        PauseAnimation { duration: 7000 + 60000 * root.fault }
        NumberAnimation { to: 0.2; duration: 40 }
        NumberAnimation { to: 0.9; duration: 60 }
        PauseAnimation { duration: 80 }
        NumberAnimation { to: 0.1; duration: 30 }
        PauseAnimation { duration: 60 }
        NumberAnimation { to: 0.6; duration: 50 }
        NumberAnimation { to: 1; duration: 110 }
    }

    // A button's answer to the pointer, under its lettering.
    Rectangle {
        anchors.fill: parent
        visible: root.button
        radius: root.radius
        color: Theme.role("text_body")
        opacity: mouse.pressed ? 0.42 : mouse.containsMouse ? 0.2 : 0
    }

    Row {
        id: content

        anchors.centerIn: parent
        spacing: 9

        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: root.text
            color: root.textColor
            font.family: Theme.displayFamily
            font.hintingPreference: Font.PreferFullHinting
            font.pixelSize: root.height - 8
            font.capitalization: Font.AllUppercase
        }

        Text {
            id: glyph

            anchors.verticalCenter: parent.verticalCenter
            visible: root.detail.length > 0
            text: root.detail
            color: root.textColor
            font.family: Theme.font("mono_nerd")
            font.hintingPreference: Font.PreferFullHinting
            font.pixelSize: root.height - 2

            RotationAnimation on rotation {
                running: root.busy && glyph.visible
                from: 0
                to: 360
                duration: 900
                loops: Animation.Infinite
                onRunningChanged: {
                    if (!running) {
                        glyph.rotation = 0;
                    }
                }
            }
        }
    }

    ScreenCrack {
        visible: Theme.conduit && root.cracked
        anchors.fill: parent
        tone: root.state
        seed: 0.58
        // The left end: the right one moves as window icons come and go.
        fromLeft: true
        reach: 15
    }

    MouseArea {
        id: mouse

        anchors.fill: parent
        hoverEnabled: root.button
        onClicked: root.clicked()
    }
}
