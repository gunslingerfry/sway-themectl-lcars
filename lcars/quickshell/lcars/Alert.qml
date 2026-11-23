pragma Singleton

import QtQuick
import Quickshell

// Red alert state shared by every screen. raise() starts a six second alert; acknowledge() ends it early.
// While active, `mix` pulses 0..1 once per second for the frame to blend its primary blocks toward mars.
// Raised by Modules/Notify (critical notification) and by the CPU temperature crossing tempLimit.
Singleton {
    id: root

    readonly property int durationMs: 6000
    readonly property int pulseMs: 1000
    readonly property real tempLimit: 90
    readonly property real tempRearm: 85   // below this the temperature trigger may fire again

    property bool active: false
    property real phase: 0
    readonly property real mix: active ? phase : 0
    property bool overheated: false

    function raise() {
        if (!Fx.redalert || active) {
            return;
        }
        phase = 0;
        active = true;
        pulse.restart();
    }

    function acknowledge() {
        if (active) {
            pulse.stop();
            active = false;
        }
    }

    function checkTemp(celsius) {
        if (celsius >= tempLimit && !overheated) {
            overheated = true;
            raise();
        } else if (celsius < tempRearm) {
            overheated = false;
        }
    }

    SequentialAnimation {
        id: pulse

        loops: root.durationMs / root.pulseMs
        onFinished: root.active = false

        NumberAnimation {
            target: root
            property: "phase"
            from: 0
            to: 1
            duration: root.pulseMs / 2
            easing.type: Easing.InOutSine
        }

        NumberAnimation {
            target: root
            property: "phase"
            from: 1
            to: 0
            duration: root.pulseMs / 2
            easing.type: Easing.InOutSine
        }
    }

    Connections {
        target: Fx

        function onRedalertChanged() {
            if (!Fx.redalert) {
                root.acknowledge();
            }
        }
    }

    Connections {
        target: SystemStats
        enabled: Fx.redalert

        function onTempChanged() {
            root.checkTemp(SystemStats.temp);
        }
    }
}
