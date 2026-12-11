import QtQuick
import "../Sidebar"
import ".."
import "../Awake.js" as AwakeLib

// Keeps the screens from going idle (AwakeState): a click turns it on, with the first of the
// `awake.limits`, or off, and a right click turns it on with the next limit. While on it is lit, its
// reading is the time left, or ON without a limit, and its meter the share of the limit left. Lit is
// the `active` colour where blocks are panels, else `ok`: a flat block in `active` would hide its
// meter, which is drawn in that colour. `calm` is the block's colour while off.
MeterCell {
    id: root

    property color calm: Theme.sideColor(0)

    name: "AWAKE"
    reading: AwakeLib.reading(AwakeState.on, AwakeState.left, Theme.label("awake_on", "ON"), Theme.label("awake_off", "OFF"))
    level: AwakeLib.level(AwakeState.on, AwakeState.left, AwakeState.minutes)
    warnAt: NaN
    critAt: NaN
    baseFill: AwakeState.on ? Theme.role(Theme.panels ? "active" : "ok") : calm
    quiet: !AwakeState.on
    hoverable: true
    onClicked: AwakeState.toggle()
    onRightClicked: AwakeState.step()
}
