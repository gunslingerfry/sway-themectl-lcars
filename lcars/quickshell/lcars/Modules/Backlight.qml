import QtQuick
import "../Sidebar"
import ".."

// The screen's brightness (BacklightState): its level in per cent beside the name, and a meter of
// it. Each notch of the wheel moves it a step, up brightens, and never below the floor; a click does
// nothing. Hidden where the machine has no backlight device. It reads the level every two seconds
// while it shows. `calm` is the block's colour.
MeterCell {
    id: root

    property color calm: Theme.sideColor(0)

    name: "BRIGHT"
    reading: isFinite(BacklightState.percent) ? BacklightState.percent + "%" : ""
    level: BacklightState.percent
    warnAt: NaN
    critAt: NaN
    baseFill: calm
    available: BacklightState.available
    hoverable: true
    onWheel: delta => BacklightState.wheel(delta)

    Timer {
        interval: 2000
        running: root.visible && root.available
        repeat: true
        onTriggered: BacklightState.read()
    }
}
