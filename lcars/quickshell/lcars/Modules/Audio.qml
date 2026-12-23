import QtQuick
import Quickshell
import Quickshell.Services.Pipewire
import "../Sidebar"
import ".."

// Default sink volume. Wheel adjusts by 2%, right click mutes, left click makes the next output the
// default (bin/switch-output.sh, which needs pactl or wpctl and does nothing without either).
ValueBlock {
    id: root

    readonly property PwNode sink: Pipewire.defaultAudioSink
    readonly property var audio: sink ? sink.audio : null
    readonly property real step: 0.02
    readonly property real level: audio && !audio.muted ? audio.volume * 100 : NaN   // on a strip, beside the label and value

    label: "AUDIO"
    tilt: Theme.conduit ? 0.8 : 0       // conduit themes: this screen has been knocked askew
    value: !audio ? "--" : audio.muted ? "MUTED" : Math.round(audio.volume * 100) + "%"
    detail: sink ? sink.description : "NO OUTPUT"
    hoverable: true
    quiet: !audio || audio.muted    // muted, or no output device

    PwObjectTracker {
        objects: root.sink ? [root.sink] : []
    }

    onClicked: Quickshell.execDetached([Quickshell.env("HOME") + "/.config/themes/active/bin/switch-output.sh"])
    onRightClicked: {
        if (audio) {
            audio.muted = !audio.muted;
        }
    }
    onWheel: delta => {
        if (audio) {
            audio.volume = Math.max(0, Math.min(1, audio.volume + (delta > 0 ? step : -step)));
        }
    }
}
