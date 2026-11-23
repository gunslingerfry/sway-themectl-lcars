import Quickshell
import Quickshell.Services.Pipewire
import QtQuick

// Volume and brightness indicator, shown briefly on the focused output.
// Volume comes from the default sink; brightness only when a backlight device exists.
Scope {
    id: root

    readonly property PwNode sink: Pipewire.defaultAudioSink
    readonly property var audio: sink ? sink.audio : null
    readonly property int hold: 1200
    readonly property int settle: 800   // ignore the values Pipewire reports while binding a sink

    property bool armed: false
    property bool shown: false
    property string label: "Volume"
    property real fraction: 0
    property bool muted: false

    function flash(text, value, isMuted) {
        if (!armed) {
            return;
        }
        label = text;
        fraction = value;
        muted = isMuted;
        shown = true;
        hideTimer.restart();
    }

    function flashVolume() {
        flash("Volume", audio.volume, audio.muted);
    }

    onSinkChanged: {
        armed = false;
        settleTimer.restart();
    }

    PwObjectTracker {
        objects: root.sink ? [root.sink] : []
    }

    Connections {
        target: root.audio
        ignoreUnknownSignals: true

        function onVolumeChanged() {
            root.flashVolume();
        }

        function onMutedChanged() {
            root.flashVolume();
        }
    }

    Backlight {
        id: backlight

        onChanged: root.flash("Brightness", fraction, false)
    }

    Timer {
        id: settleTimer

        interval: root.settle
        running: true
        onTriggered: root.armed = true
    }

    Timer {
        id: hideTimer

        interval: root.hold
        onTriggered: root.shown = false
    }

    Variants {
        model: Quickshell.screens

        OsdSurface {
            required property var modelData

            screen: modelData
            outputName: modelData.name
            shown: root.shown
            label: root.label
            fraction: root.fraction
            muted: root.muted
        }
    }
}
