import QtQuick

// Authorization field with a status line. Pure QtQuick: the host supplies busy/denied/granted and
// the caps-lock state, and decides what submit(code) means.
// Contract: typing is ignored while busy or granted; Enter submits a non-empty code; Escape clears.
// capsHint(on) reports what the typed letters imply about caps lock, since Qt exposes no lock state.
// `plate` draws the field and the CAPS mark as the frame draws its plates in a conduit theme:
// square, thinly outlined, dark inside.
Item {
    id: root

    property bool busy: false
    property bool denied: false
    property bool granted: false
    property bool capsLock: false
    property alias code: input.text
    readonly property bool inputFocus: input.activeFocus

    property string fontFamily: "Antonio"
    property color frameColor: "#eb943a"
    property color focusColor: "#ea9c72"
    property color glyphColor: "#fcc19f"
    property color textColor: "#f5f6fa"
    property color urgentColor: "#ff2200"
    property color warningColor: "#ffcc66"
    property color backgroundColor: "#000000"
    property color onColor: "#000000"
    property int fieldWidth: 760
    property int fieldHeight: 80
    property int borderWidth: 2
    property bool plate: false
    property int glyphSize: 26
    property int statusSize: 30
    property int grout: 6

    readonly property int glyphPitch: glyphSize + 2 * grout
    readonly property int maxGlyphs: Math.max(1, Math.floor((fieldWidth - fieldHeight) / glyphPitch) - 1)
    readonly property string status: granted ? "ACCESS GRANTED" : denied ? "ACCESS DENIED" : busy ? "VERIFYING" : "ENTER AUTHORIZATION CODE"
    readonly property color statusTint: granted ? glyphColor : denied ? urgentColor : busy ? focusColor : textColor
    property real shiftX: 0
    property real statusOpacity: 1

    signal submit(string code)
    signal capsHint(bool on)

    function clear() {
        input.text = "";
    }

    function focusInput() {
        input.forceActiveFocus();
    }

    function noteKey(event) {
        if (event.key === Qt.Key_CapsLock) {
            if (!event.isAutoRepeat) {
                capsHint(!capsLock);
            }
            return;
        }
        const chord = Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier;
        if ((event.modifiers & chord) || event.text.length !== 1) {
            return;
        }
        const upper = event.text !== event.text.toLowerCase();
        const lower = event.text !== event.text.toUpperCase();
        if (upper === lower) {
            return;
        }
        const on = upper !== ((event.modifiers & Qt.ShiftModifier) !== 0);
        if (on !== capsLock) {
            capsHint(on);
        }
    }

    onDeniedChanged: {
        if (denied) {
            shake.restart();
            pulse.restart();
        } else {
            shake.stop();
            pulse.stop();
            shiftX = 0;
            statusOpacity = 1;
        }
    }

    implicitWidth: fieldWidth
    implicitHeight: field.height + 3 * grout + statusRow.height

    SequentialAnimation {
        id: shake

        // 300 ms in six 50 ms steps.
        NumberAnimation { target: root; property: "shiftX"; to: -18; duration: 50 }
        NumberAnimation { target: root; property: "shiftX"; to: 18; duration: 50 }
        NumberAnimation { target: root; property: "shiftX"; to: -12; duration: 50 }
        NumberAnimation { target: root; property: "shiftX"; to: 12; duration: 50 }
        NumberAnimation { target: root; property: "shiftX"; to: -6; duration: 50 }
        NumberAnimation { target: root; property: "shiftX"; to: 0; duration: 50 }
    }

    SequentialAnimation {
        id: pulse

        // 1 Hz for 2 s.
        loops: 2
        NumberAnimation { target: root; property: "statusOpacity"; to: 0.3; duration: 500 }
        NumberAnimation { target: root; property: "statusOpacity"; to: 1; duration: 500 }
    }

    Item {
        id: field

        width: root.fieldWidth
        height: root.fieldHeight
        transform: Translate { x: root.shiftX }

        Rectangle {
            anchors.fill: parent
            radius: root.plate ? 2 : height / 2
            color: root.backgroundColor
            border.width: root.plate ? 1 : root.borderWidth
            border.color: root.denied ? root.urgentColor : input.activeFocus ? root.focusColor : root.frameColor
        }

        Row {
            anchors.centerIn: parent
            spacing: root.grout * 2

            Repeater {
                model: Math.min(input.length, root.maxGlyphs)

                Rectangle {
                    width: root.glyphSize
                    height: root.glyphSize
                    anchors.verticalCenter: parent.verticalCenter
                    color: root.glyphColor
                }
            }

            Rectangle {
                id: caret

                width: root.grout
                height: root.glyphSize * 1.6
                anchors.verticalCenter: parent.verticalCenter
                color: root.glyphColor
                visible: input.activeFocus && !root.busy && !root.granted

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

        // Invisible editor: glyphs are drawn above, so the text itself never renders.
        TextInput {
            id: input

            width: 1
            height: 1
            opacity: 0
            focus: true
            echoMode: TextInput.Password
            readOnly: root.busy || root.granted
            maximumLength: 512
            inputMethodHints: Qt.ImhSensitiveData | Qt.ImhNoPredictiveText | Qt.ImhNoAutoUppercase
            onAccepted: {
                if (!root.busy && !root.granted && length > 0) {
                    root.submit(text);
                }
            }
            Keys.onPressed: event => root.noteKey(event)
            Keys.onEscapePressed: {
                if (!root.busy && !root.granted) {
                    root.clear();
                }
            }
        }
    }

    Item {
        id: statusRow

        y: field.height + 3 * root.grout
        width: root.fieldWidth
        height: Math.max(statusLabel.implicitHeight, capsPill.height)

        Text {
            id: statusLabel

            anchors.centerIn: parent
            text: root.status
            color: root.statusTint
            opacity: root.statusOpacity
            font.family: root.fontFamily
            font.hintingPreference: Font.PreferFullHinting
            font.pixelSize: root.statusSize
            font.capitalization: Font.AllUppercase
        }

        Rectangle {
            id: capsPill

            visible: root.capsLock
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            height: root.statusSize + root.grout * 2
            width: capsLabel.implicitWidth + height
            radius: root.plate ? 2 : height / 2
            color: root.plate ? Qt.rgba(root.warningColor.r * 0.14, root.warningColor.g * 0.14, root.warningColor.b * 0.14, 1) : root.warningColor
            border.width: root.plate ? 1 : 0
            border.color: root.warningColor

            Text {
                id: capsLabel

                anchors.centerIn: parent
                text: "CAPS"
                color: root.plate ? Qt.lighter(root.warningColor, 1.2) : root.onColor
                font.family: root.fontFamily
                font.hintingPreference: Font.PreferFullHinting
                font.pixelSize: root.statusSize - 4
            }
        }
    }
}
