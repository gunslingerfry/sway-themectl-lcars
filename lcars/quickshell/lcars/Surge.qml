pragma Singleton

import QtQuick
import Quickshell
import "."

// What moves through a conduit theme's ductwork. Load shows as flow and pressure: a light sweeps
// round the frame and shows wherever it leaks, sooner and faster as the one-minute load rises,
// and the leaks themselves strengthen. Past twice oversubscribed, `stress` rises and the
// frame's damage acts up. A red alert turns all conduit light to the urgent colour.
//   strain   0..1   half the threads busy .. twice oversubscribed (as the drift effect uses)
//   stress   0..1   twice .. three and a half times oversubscribed
//   pressure 0.5..1 the steady strength of every leak
//   light           the colour of conduit light right now
//   head            0..1, where the sweep's light is round the loop while `sweeping`
//   boost(place)    0..1, how much the sweep lifts a glow sitting at `place` (see place())
Singleton {
    id: root

    readonly property real perThread: SystemStats.load / SystemStats.threads
    readonly property real strain: Fx.strain ? Math.min(1, Fx.strainGain * Math.max(0, (perThread - 0.5) / 1.5)) : 0
    readonly property real stress: Fx.strain ? Math.max(0, Math.min(1, (perThread - 2) / 1.5)) : 0
    readonly property real pressure: 0.5 + 0.5 * strain
    // The sweep: a single light that leaves the torn duct in the bottom-left corner, runs the whole
    // loop of ductwork (left along the footer to the corner, up the left spine, across the header
    // of every screen, down the right spine, and back along the footer) and arrives at the far
    // side of the same tear, where it sets off the smoke. Then the ducts rest. Load shortens both
    // the lap and the rest.
    readonly property real lap: 42 - 28 * strain               // seconds to go round: a slow drift at idle
    readonly property real rest: 3 + 9 * (1 - strain)          // seconds between laps
    property real since: 0                                     // seconds since the current lap began
    readonly property int walkEvery: Fx.shiftPeriod * 1000    // milliseconds between steps of the sidebars' colour walk
    readonly property bool sweeping: since < lap
    // Where the light is round the loop. It starts a little before the loop's beginning and runs
    // a little past its end, so its glow grows in from nothing at the tear and its tail has fully
    // cleared before the lap is over; nothing switches on or off.
    readonly property real head: -lead + (since / lap) * (1 + lead + tail)
    readonly property real arrival: lap * (1 + lead) / (1 + lead + tail)   // seconds into the lap when it reaches the tear again
    readonly property real sinceArrival: since - arrival      // negative while the light is still on its way
    // The desk the loop runs round: every screen side by side.
    readonly property real deskLeft: Quickshell.screens.reduce((least, s) => Math.min(least, s.x), Infinity)
    readonly property real deskRight: Quickshell.screens.reduce((most, s) => Math.max(most, s.x + s.width), -Infinity)
    readonly property real deskHeight: Quickshell.screens.reduce((most, s) => Math.max(most, s.height), 0)
    readonly property real tearAt: deskLeft + 100              // x of the torn duct, on the footer
    // The one clock all conduit motion runs on, in seconds, stepped ten times a second. Glows,
    // hoses, and scan bands read it instead of animating themselves, so the frame is redrawn ten
    // times a second, not at the display's refresh rate.
    property real beat: 0

    // A slow swing between -1 and 1 with the given period in seconds, offset by `phase` (0..1).
    function swing(period, phase) {
        return Math.sin(2 * Math.PI * (beat / period + phase));
    }

    readonly property color calm: Theme.role("frame_secondary")
    readonly property color alarm: Theme.role("urgent")
    readonly property real alert: Alert.active ? 0.55 + 0.45 * Alert.mix : 0
    readonly property color light: Qt.rgba(calm.r + (alarm.r - calm.r) * alert, calm.g + (alarm.g - calm.g) * alert,
                                           calm.b + (alarm.b - calm.b) * alert, 1)

    // The tint the sweep lays on the ducts themselves: a deeper shade of the light, so the metal
    // looks lit from within and not painted over.
    readonly property color wash: Qt.darker(light, 1.9)

    // A point's place round the loop, 0..1, from its position on the desk (x across every screen,
    // y down). The point is taken to lie on whichever edge it is nearest.
    function place(x, y) {
        const width = deskRight - deskLeft, height = deskHeight, lead = tearAt - deskLeft;
        const toTop = y, toBottom = height - y, toLeft = x - deskLeft, toRight = deskRight - x;
        const nearest = Math.min(toTop, toBottom, toLeft, toRight);
        let run;
        if (nearest === toBottom) {
            run = x <= tearAt ? tearAt - x : lead + height + width + height + (deskRight - x);
        } else if (nearest === toLeft) {
            run = lead + (height - y);
        } else if (nearest === toTop) {
            run = lead + height + (x - deskLeft);
        } else {
            run = lead + height + width + y;
        }
        return Math.max(0, Math.min(1, run / (2 * (width + height))));
    }

    // How much the passing light lifts whatever sits at `place`. It swells as the light comes up
    // (over `lead` of the loop) and dies away behind it (over `tail`), both eased, so one thing
    // dims while the next brightens with no hard hand-off.
    readonly property real lead: 0.09
    readonly property real tail: 0.14

    function boost(place) {
        return swell(place, lead, tail);
    }

    // The same for a screen or plate, over a much shorter stretch, so the light is seen to reach
    // each one in turn where the ducts' long band would lift a whole column together.
    readonly property real loop: 2 * (deskRight - deskLeft + deskHeight)      // px round the frame
    readonly property real nearLead: 250 / loop
    readonly property real nearTail: 400 / loop

    function near(place) {
        return swell(place, nearLead, nearTail);
    }

    function swell(place, lead, tail) {
        if (!sweeping) {
            return 0;
        }
        const behind = head - place;
        const part = behind < 0 ? 1 + behind / lead : 1 - behind / tail;
        return part <= 0 ? 0 : part * part * (3 - 2 * part);
    }

    // The sidebars' colour order walks down the column while Fx.shift is on: every Fx.shiftPeriod
    // seconds each block takes the colour of the block above it, fading over Fx.shiftFade seconds.
    // `walk` counts the places walked, a fraction while a step is under way.
    property real walked: 0
    readonly property real walk: Fx.shift ? walked : 0

    // The rotation colour of sidebar place `index`, after the walk.
    function sideColor(index) {
        const count = Theme.sideRotation.length;
        const whole = Math.floor(walk);
        const part = Math.round((walk - whole) * 48) / 48;     // coarse, so a fade repaints about once a second
        const leaving = Theme.sideColor((((index - whole) % count) + count) % count);
        if (part === 0) {
            return leaving;
        }
        // The theme hands colours out as text; lighter() by nothing turns each into a colour to mix.
        const from = Qt.lighter(leaving, 1);
        const to = Qt.lighter(Theme.sideColor((((index - whole - 1) % count) + count) % count), 1);
        return Qt.rgba(from.r + (to.r - from.r) * part, from.g + (to.g - from.g) * part, from.b + (to.b - from.b) * part, 1);
    }

    Timer {
        interval: root.walkEvery
        running: Fx.shift
        repeat: true
        onTriggered: {
            step.from = root.walked;
            step.to = root.walked + 1;
            step.start();
        }
    }

    NumberAnimation {
        id: step

        target: root
        property: "walked"
        duration: Math.min(Fx.shiftFade, Fx.shiftPeriod) * 1000
        onFinished: root.walked = Math.round(root.walked) % Theme.sideRotation.length
    }

    Timer {
        interval: 100
        running: Theme.conduit && Fx.drift
        repeat: true
        onTriggered: {
            root.beat += interval / 1000;
            root.since = root.since + interval / 1000 >= root.lap + root.rest ? 0 : root.since + interval / 1000;
        }
    }
}
