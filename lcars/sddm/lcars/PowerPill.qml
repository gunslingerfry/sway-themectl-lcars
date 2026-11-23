import QtQuick

// Pill for a destructive action. Contract: the first click arms it ("CONFIRM <action>" in armColor
// for armTimeout ms); a second click while armed emits confirmed().
Pill {
    id: root

    property string action
    property color idleFill: "#eb943a"
    property color idleHoverFill: "#fcc19f"
    property color armColor: "#ff2200"
    property int armTimeout: 3000
    property bool armed: false

    signal confirmed

    text: armed ? "CONFIRM " + action : action
    fill: armed ? armColor : idleFill
    hoverFill: armed ? armColor : idleHoverFill
    onClicked: {
        if (armed) {
            armed = false;
            confirmed();
        } else {
            armed = true;
        }
    }

    Timer {
        interval: root.armTimeout
        running: root.armed
        onTriggered: root.armed = false
    }
}
