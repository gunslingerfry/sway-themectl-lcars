import QtQuick
import Quickshell
import QtQuick.Shapes
import ".."
import "Later.js" as Later

// Ductwork filling the item: a large duct that runs the whole length, a small duct beside it laid
// in sections with flanged ends, and flex hoses that leave the large duct, run alongside it in a
// lane on either side, and either rejoin it or stop open and glowing in `tone`. Across the item,
// from the outer edge: a flex lane, the large duct, a flex lane, the small duct; `flip` puts the
// outer edge on the far side (a footer, or a mirrored spine). Straps with bolts clamp the small
// duct to the large one wherever the small duct runs. A section that reaches the item's
// edge has no fitting there, so it joins the neighbouring piece. The large duct is dirty: soot,
// rust, scrapes, and long stains at uneven intervals. The layout is fixed per position.
// Ducts run left to right, or top to bottom when `vertical`.
Item {
    id: root

    property color tone: Theme.role("frame_primary")
    // What shines out of the ductwork: the theme's brightest frame colour, whatever this piece's own.
    readonly property color light: Surge.light
    property bool vertical: false
    property bool flip: false
    property bool plain: false        // only the two ducts, unbroken: short connecting pieces
    property int jointEvery: 190      // px between flanged joints on the large duct
    readonly property real across: vertical ? width : height
    readonly property real along: vertical ? height : width
    readonly property int lane: Math.round(across * 0.19)
    readonly property int large: Math.round(across * 0.40)
    readonly property int small: across - 2 * lane - large - 3
    property real origin: 0           // this item's place on screen, folded into the seed
    property real startPlace: 0       // where this piece's two ends lie round the sweep's loop
    property real endPlace: 0
    readonly property real seed: origin + along * 0.0013
    readonly property bool busy: !plain && along >= 110
    readonly property bool brief: !plain && !busy && along >= 56      // room for one gap or one hose
    readonly property var sections: busy ? cut(along, seed) : brief ? gap(along, seed) : whole(along)
    readonly property var hoses: busy ? branch(along, seed) : brief && noise(131) < 0.4 ? stub(along, seed) : []

    function locate() {
        const at = mapToItem(null, 0, 0);
        origin = at.x * 0.0137 + at.y * 0.0071;
        const shift = QsWindow.window?.screen?.x ?? 0;
        const across = place(lane + 1, large) + large / 2;
        const from = vertical ? mapToItem(null, across, 0) : mapToItem(null, 0, across);
        const to = vertical ? mapToItem(null, across, height) : mapToItem(null, width, across);
        startPlace = Surge.place(from.x + shift, from.y);
        endPlace = Surge.place(to.x + shift, to.y);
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

    property bool gone: false     // being destroyed: a place found now would be thrown away

    onAlongChanged: Qt.callLater(Later.locate, root)
    Component.onCompleted: Qt.callLater(Later.locate, root)
    Component.onDestruction: gone = true

    function whole(along) {
        return [{ "start": 0, "length": along, "openStart": false, "openEnd": false }];
    }

    // A short piece: the small duct runs through, or has one gap somewhere inside it.
    function gap(along, seed) {
        if (noise(113) < 0.45) {
            return whole(along);
        }
        const width = 14 + 16 * noise(117), at = 10 + (along - width - 20) * noise(119);
        return [{ "start": 0, "length": at, "openStart": false, "openEnd": true },
                { "start": at + width, "length": along - at - width, "openStart": true, "openEnd": false }];
    }

    // A short piece's one flex hose.
    function stub(along, seed) {
        const length = Math.min(along - 16, 26 + 40 * noise(123));
        return [{ "start": 6 + (along - length - 12) * noise(127), "length": length, "inner": noise(137) < 0.5, "rejoins": noise(139) < 0.5 }];
    }
    readonly property var joints: seams(along, jointEvery, seed)
    readonly property var clamps: straps(along, sections, seed)
    readonly property var grime: plain ? [] : stains(along, seed)
    readonly property var smallGrime: plain ? [] : smudges(sections, seed)

    // A shading stop position: ducts are lit on their outer side, so a flipped item mirrors it.
    function lit(position) {
        return flip ? 1 - position : position;
    }

    // Offset of a lane or duct from the item's near edge, given its offset from the outer edge.
    function place(offset, size) {
        return flip ? across - offset - size : offset;
    }

    function noise(n) {
        const v = Math.sin(n * 12.9898 + root.seed * 78.233) * 43758.5453;
        return v - Math.floor(v);
    }

    // The small duct's sections.
    function cut(along, seed) {
        const out = [];
        let at = noise(7.1) < 0.4 ? 14 + 50 * noise(3.3) : 0, n = 0;
        while (at < along - 30) {
            n++;
            let length = 60 + 200 * noise(17 + n);
            if (at + length > along - 44) {
                length = along - at;
            }
            out.push({ "start": at, "length": length, "openStart": at > 0, "openEnd": at + length < along });
            at += length + 20 + 50 * noise(29 + n);
        }
        return out;
    }

    // Flex hoses off the large duct: [{ start, length, inner, rejoins }].
    function branch(along, seed) {
        const out = [];
        let at = 24 + 70 * noise(51), n = 0;
        while (at < along - 70) {
            n++;
            const length = Math.min(along - at - 14, 46 + 120 * noise(61 + n));
            out.push({ "start": at, "length": length, "inner": noise(71 + n) < 0.5, "rejoins": noise(83 + n) < 0.55 });
            at += length + 40 + 130 * noise(97 + n);
        }
        return out;
    }

    // Dirt on the large duct, a patch every 70 px or so: { at, length, kind, across } where kind is
    // "soot" (a dark band round the duct), "rust" (a brown patch on one side), "scratch" (a short
    // bright scrape), or "streak" (a long faint stain), and across is 0..1 over the duct's width.
    function stains(along, seed) {
        const out = [];
        for (let at = 30 * noise(301), n = 0; at < along - 8; n++) {
            const pick = noise(311 + n);
            const kind = pick < 0.34 ? "soot" : pick < 0.6 ? "rust" : pick < 0.82 ? "scratch" : "streak";
            const length = kind === "scratch" ? 7 + 16 * noise(331 + n) : kind === "streak" ? 60 + 90 * noise(331 + n) : 14 + 40 * noise(331 + n);
            out.push({ "at": at, "length": Math.min(length, along - at), "kind": kind, "across": noise(347 + n), "weight": 0.5 + 0.5 * noise(353 + n) });
            at += length * 0.6 + 25 + 80 * noise(367 + n);
        }
        return out;
    }

    // Dirt on the small duct: at most one soot or rust patch per section, clear of its ends.
    function smudges(sections, seed) {
        const out = [];
        sections.forEach((part, n) => {
            if (part.length < 40 || noise(401 + n) < 0.3) {
                return;
            }
            const length = Math.min(part.length - 16, 10 + 30 * noise(409 + n));
            out.push({ "at": part.start + 8 + (part.length - 16 - length) * noise(419 + n), "length": length,
                       "rust": noise(421 + n) < 0.45, "weight": 0.5 + 0.5 * noise(431 + n) });
        });
        return out;
    }

    // Where a strap ties the small duct to the large one: spaced along the run, and only where
    // the small duct is actually there to hold.
    function straps(along, sections, seed) {
        const out = [];
        for (let at = 18 + 50 * noise(151); at < along - 12; at += 70 + 80 * noise(157 + out.length)) {
            if (sections.some(part => at > part.start + 9 && at < part.start + part.length - 9)) {
                out.push(at);
            }
        }
        return out;
    }

    function seams(along, every, seed) {
        const out = [];
        for (let at = every * (0.3 + 0.5 * noise(91)); at < along - 10; at += every * (0.7 + 0.6 * noise(out.length + 5))) {
            out.push(at);
        }
        return out;
    }

    Rectangle {      // the large duct
        readonly property real offset: root.place(root.lane + 1, root.large)

        x: root.vertical ? offset : 0
        y: root.vertical ? 0 : offset
        width: root.vertical ? root.large : root.width
        height: root.vertical ? root.height : root.large
        gradient: Gradient {
            orientation: root.vertical ? Gradient.Horizontal : Gradient.Vertical

            GradientStop { position: root.lit(0); color: Qt.darker(Theme.metal, 2.0) }
            GradientStop { position: root.lit(0.28); color: Qt.lighter(Theme.metal, 1.6) }
            GradientStop { position: root.lit(0.55); color: Theme.metal }
            GradientStop { position: root.lit(1); color: Qt.darker(Theme.metal, 2.8) }
        }
    }

    // The sweep's light, seen through the large duct's skin as it passes along this piece: one long
    // soft band, as long as the sweep's whole rise and fall, sliding along the duct. Being that
    // long and that gradual, it moves without visible steps even on the ten-per-second clock.
    Item {
        id: passing

        readonly property real ductAt: root.place(root.lane + 1, root.large)
        readonly property real span: root.endPlace - root.startPlace              // signed: which way the light runs here
        readonly property real perPlace: span !== 0 ? root.along / span : 0       // px of this piece per unit of loop
        readonly property real headAt: (Surge.head - root.startPlace) * perPlace  // px along this piece, may lie outside it
        readonly property real ahead: Surge.lead * Math.abs(perPlace)
        readonly property real behind: Surge.tail * Math.abs(perPlace)
        readonly property bool forward: perPlace > 0
        readonly property real from: forward ? headAt - behind : headAt - ahead
        readonly property real peak: (forward ? behind : ahead) / Math.max(1, ahead + behind)

        visible: Surge.sweeping && span !== 0 && from < root.along && from + ahead + behind > 0
        clip: true
        x: root.vertical ? ductAt : 0
        y: root.vertical ? 0 : ductAt
        width: root.vertical ? root.large : root.width
        height: root.vertical ? root.height : root.large

        Rectangle {
            x: root.vertical ? 0 : passing.from
            y: root.vertical ? passing.from : 0
            width: root.vertical ? parent.width : passing.ahead + passing.behind
            height: root.vertical ? passing.ahead + passing.behind : parent.height
            gradient: Gradient {
                orientation: root.vertical ? Gradient.Vertical : Gradient.Horizontal

                GradientStop { position: 0; color: Qt.alpha(Surge.wash, 0) }
                GradientStop { position: passing.peak; color: Qt.alpha(Surge.wash, 0.55) }
                GradientStop { position: 1; color: Qt.alpha(Surge.wash, 0) }
            }
        }
    }

    Repeater {       // dirt on the large duct, under its fittings
        model: root.grime

        Item {
            id: stain

            required property var modelData
            readonly property real ductAt: root.place(root.lane + 1, root.large)
            readonly property bool band: modelData.kind === "soot" || modelData.kind === "streak"
            // How much of the duct's width the mark covers, and where across it the mark starts.
            readonly property real cover: band ? root.large : modelData.kind === "rust" ? root.large * 0.55 : 1.5
            readonly property real offset: band ? 0 : (root.large - cover) * modelData.across
            readonly property color tone: modelData.kind === "rust" ? Qt.rgba(0.45, 0.25, 0.09, 0.55 * modelData.weight)
                                        : modelData.kind === "scratch" ? Qt.alpha(Qt.lighter(Theme.metal, 2.2), 0.55 * modelData.weight)
                                        : modelData.kind === "streak" ? Qt.rgba(0, 0, 0, 0.28 * modelData.weight)
                                        : Qt.rgba(0, 0, 0, 0.6 * modelData.weight)

            x: root.vertical ? ductAt + offset : modelData.at
            y: root.vertical ? modelData.at : ductAt + offset
            width: root.vertical ? cover : modelData.length
            height: root.vertical ? modelData.length : cover

            Rectangle {      // fades in and out along the duct, so a patch has no hard ends
                anchors.fill: parent
                gradient: Gradient {
                    orientation: root.vertical ? Gradient.Vertical : Gradient.Horizontal

                    GradientStop { position: 0; color: Qt.alpha(stain.tone, 0) }
                    GradientStop { position: 0.3; color: stain.tone }
                    GradientStop { position: 0.65; color: stain.tone }
                    GradientStop { position: 1; color: Qt.alpha(stain.tone, 0) }
                }
            }
        }
    }

    Repeater {       // its flanged joints, each leaking a seam of light
        model: root.joints

        Item {
            required property real modelData
            required property int index
            readonly property real offset: root.place(root.lane + 1, root.large) - 2

            z: 2             // its light falls across the lanes and the small duct
            x: root.vertical ? offset : modelData - 3
            y: root.vertical ? modelData - 3 : offset
            width: root.vertical ? root.large + 4 : 6
            height: root.vertical ? 6 : root.large + 4

            Rectangle {
                anchors.fill: parent
                color: Qt.lighter(Theme.metal, 1.5)
                border.width: 1
                border.color: Qt.darker(Theme.metal, 2.2)
            }

            // Light escapes sideways out of the fitting's seam, to one side of the duct or the
            // other, and from some fittings not at all. It fades fast.
            ConduitGlow {
                readonly property real pick: root.noise(parent.index * 5 + 19)
                readonly property bool outward: (pick < 0.5) !== root.flip   // toward the item's near edge
                readonly property int spill: root.lane + 12

                // More fittings leak as the pressure rises.
                visible: pick < 0.36 + 0.14 * Surge.strain || pick > 0.64 - 0.14 * Surge.strain
                phase: root.noise(parent.index + 11)
                x: root.vertical ? (outward ? -spill : parent.width) : -3
                y: root.vertical ? -3 : (outward ? -spill : parent.height)
                width: root.vertical ? spill : parent.width + 6
                height: root.vertical ? parent.height + 6 : spill

                ConduitBloom {   // dimmer than an open mouth: a leak is a seam, not an opening
                    x: root.vertical ? (parent.outward ? parent.width : 0) : parent.width / 2
                    y: root.vertical ? parent.height / 2 : (parent.outward ? parent.height : 0)
                    radius: parent.spill
                    tone: root.light
                    strength: 0.5
                }
            }
        }
    }

    Repeater {       // the small duct, in sections
        model: root.sections

        Item {
            id: section

            required property var modelData
            required property int index
            readonly property real offset: root.place(2 * root.lane + root.large + 3, root.small)
            // About half the sections with a cut end have sagged or been knocked a little out of
            // line. A section turns about its held end, or its middle when both ends are cut, and
            // never so far that its free end strays more than a few pixels.
            readonly property bool free: modelData.openStart || modelData.openEnd
            readonly property real knock: free && root.noise(index * 7 + 503) < 0.55
                ? (root.noise(index * 7 + 509) < 0.5 ? -1 : 1) * Math.min(2.4, 0.7 + 1.7 * root.noise(index * 7 + 521),
                                                                           Math.atan(5 / Math.max(20, modelData.length)) * 180 / Math.PI)
                : 0

            x: root.vertical ? offset : modelData.start
            y: root.vertical ? modelData.start : offset
            width: root.vertical ? root.small : modelData.length
            height: root.vertical ? modelData.length : root.small
            rotation: knock
            transformOrigin: modelData.openStart && modelData.openEnd ? Item.Center
                           : modelData.openEnd ? (root.vertical ? Item.Top : Item.Left)
                           : (root.vertical ? Item.Bottom : Item.Right)

            Rectangle {
                anchors.fill: parent
                antialiasing: true
                gradient: Gradient {
                    orientation: root.vertical ? Gradient.Horizontal : Gradient.Vertical

                    GradientStop { position: root.lit(0); color: Qt.darker(Theme.metal, 2.0) }
                    GradientStop { position: root.lit(0.3); color: Qt.lighter(Theme.metal, 1.6) }
                    GradientStop { position: root.lit(1); color: Qt.darker(Theme.metal, 2.8) }
                }
            }

            Repeater {
                model: [section.modelData.openStart, section.modelData.openEnd]

                Item {
                    required property bool modelData
                    required property int index

                    visible: modelData
                    x: root.vertical ? -2 : (index === 0 ? 0 : section.width - 3)
                    y: root.vertical ? (index === 0 ? 0 : section.height - 3) : -2
                    width: root.vertical ? root.small + 4 : 3
                    height: root.vertical ? 3 : root.small + 4

                    // No two ends are finished alike. By `kind`: a square flange; a flange knocked
                    // crooked; a bare end sawn off at a slant; a ragged tear; or a split, where the
                    // duct has been sliced open along its length and tapers to a point.
                    id: cap

                    readonly property real pick: root.noise(section.index * 11 + index * 5 + 601)
                    readonly property string kind: pick < 0.18 ? "flange" : pick < 0.32 ? "crooked" : pick < 0.54 ? "sawn" : pick < 0.76 ? "torn" : "split"
                    readonly property real turn: (root.noise(section.index * 11 + index * 5 + 607) - 0.5) * 2    // -1..1
                    readonly property bool fitted: kind === "flange" || kind === "crooked"

                    Rectangle {      // the fitting, square or knocked askew and a little off centre
                        visible: cap.fitted
                        anchors.centerIn: parent
                        anchors.horizontalCenterOffset: !root.vertical || cap.kind === "flange" ? 0 : cap.turn * 1.5
                        anchors.verticalCenterOffset: root.vertical || cap.kind === "flange" ? 0 : cap.turn * 1.5
                        width: parent.width
                        height: parent.height
                        rotation: cap.kind === "crooked" ? cap.turn * 14 : 0
                        antialiasing: true
                        color: Qt.lighter(Theme.metal, 1.3 + 0.3 * cap.pick)
                        border.width: 1
                        border.color: Qt.darker(Theme.metal, 2.2)
                    }

                    // An unfitted end: part of the duct is cut away. The outline is worked out for
                    // a duct running left to right and ending at x = 3, as [distance back from the
                    // end, fraction across], then mirrored for a duct that starts here and turned
                    // for a spine.
                    Shape {
                        id: cutEnd

                        readonly property real h: root.small + 4
                        readonly property bool high: cap.turn > 0          // which side a slant or split favours
                        readonly property var edge: cap.kind === "sawn" ? [[7, 0], [3.5, 0.5], [0, 1]]
                                                  : cap.kind === "torn" ? [[6, 0], [1, 0.22], [5, 0.42], [0, 0.6], [4, 0.8], [1, 1]]
                                                  : [[16 + 10 * cap.pick, 0], [9, 0.3], [0, 0.62]]      // split: a long shallow slice
                        // The cut-away region: along the edge, then out past the end and back.
                        readonly property var outline: edge.map(p => point(p[0], p[1])).concat([point(-2, cap.kind === "split" ? 0.62 : 1.1), point(-2, -0.1), point(edge[0][0], -0.1)])
                        // The bright raw edge, kept inside the duct's own thickness.
                        readonly property var lip: edge.map(p => point(p[0], Math.max(0.2, Math.min(0.8, p[1]))))

                        function point(back, across) {
                            const x = 3 - back, y = (high ? across : 1 - across) * h;
                            return Qt.point(cap.index === 0 ? 3 - x : x, y);
                        }

                        visible: !cap.fitted
                        x: root.vertical ? parent.width : 0
                        rotation: root.vertical ? 90 : 0
                        transformOrigin: Item.TopLeft
                        preferredRendererType: Shape.CurveRenderer

                        ShapePath {
                            strokeWidth: -1
                            fillColor: Theme.role("bg")

                            PathPolyline { path: cutEnd.outline }
                        }

                        ShapePath {      // the raw edge catches a little light
                            fillColor: "transparent"
                            strokeColor: Qt.alpha(Qt.lighter(Theme.metal, 2.0), 0.85)
                            strokeWidth: 1

                            PathPolyline { path: cutEnd.lip }
                        }
                    }

                    // The light. A fitted end is sealed and dark. A cut end leaks from the
                    // cut itself: the glow sits back over the middle of the cut, on the side that
                    // was opened, and for a long split it is drawn out along the slice.
                    ConduitMouth {
                        visible: !cap.fitted       // a properly capped end is sealed and gives off nothing

                        readonly property real back: cap.fitted ? -1 : cutEnd.edge[0][0] * 0.5            // px in from the end
                        readonly property real side: cap.fitted ? 0 : (cutEnd.high ? -1 : 1) * root.small * 0.25
                        readonly property real run: cap.index === 0 ? back : 3 - back

                        x: root.vertical ? parent.width / 2 - side : run
                        y: root.vertical ? run : parent.height / 2 + side
                        bore: root.small
                        vertical: root.vertical
                        outward: cap.index === 0 ? -1 : 1
                        tone: root.light
                        phase: root.noise(section.index * 3 + cap.index + 40)
                        showLip: cap.fitted
                        spread: cap.kind === "split" ? 2.2 : 1
                        reach: cap.fitted ? 1.9 : 1.5
                    }
                }
            }
        }
    }

    Repeater {       // dirt on the small duct
        model: root.smallGrime

        Rectangle {
            id: smudge

            required property var modelData
            readonly property real offset: root.place(2 * root.lane + root.large + 3, root.small)
            readonly property color tone: modelData.rust ? Qt.rgba(0.45, 0.25, 0.09, 0.6 * modelData.weight) : Qt.rgba(0, 0, 0, 0.6 * modelData.weight)

            x: root.vertical ? offset : modelData.at
            y: root.vertical ? modelData.at : offset
            width: root.vertical ? root.small : modelData.length
            height: root.vertical ? modelData.length : root.small
            gradient: Gradient {
                orientation: root.vertical ? Gradient.Vertical : Gradient.Horizontal

                GradientStop { position: 0; color: Qt.alpha(smudge.tone, 0) }
                GradientStop { position: 0.5; color: smudge.tone }
                GradientStop { position: 1; color: Qt.alpha(smudge.tone, 0) }
            }
        }
    }

    Repeater {       // clamps: a strap across both ducts with a bolt at each end
        model: root.clamps

        Rectangle {
            id: strap

            required property real modelData
            readonly property real span: root.large + root.lane + root.small + 6
            readonly property real offset: root.place(root.lane - 1, span)

            z: 1
            x: root.vertical ? offset : modelData - 2
            y: root.vertical ? modelData - 2 : offset
            width: root.vertical ? span : 5
            height: root.vertical ? 5 : span
            color: Qt.darker(Theme.metal, 1.3)
            border.width: 1
            border.color: Qt.lighter(Theme.metal, 1.7)

            Repeater {
                model: 2

                Rectangle {
                    required property int index

                    x: root.vertical ? (index === 0 ? 1 : strap.width - 4) : 1
                    y: root.vertical ? 1 : (index === 0 ? 1 : strap.height - 4)
                    width: 3
                    height: 3
                    radius: 1.5
                    color: Qt.lighter(Theme.metal, 2.2)
                }
            }
        }
    }

    Repeater {       // flex hoses in the lanes, with a take-off fitting where each meets the large duct
        model: root.hoses

        Item {
            id: hose

            required property var modelData
            required property int index
            readonly property real laneAt: root.place(modelData.inner ? root.lane + root.large + 2 : 0, root.lane)
            readonly property real ductAt: root.place(root.lane + 1, root.large)

            // A hose that does not rejoin has sprung loose: its last stretch hangs and its open tip sways.
            readonly property bool loose: !modelData.rejoins
            // Along a bar, half the loose hoses have come away at their near end instead of their
            // far one: the whole hose is drawn mirrored about its middle. Down a spine the free end
            // is always the lower one.
            readonly property bool reversed: loose && !root.vertical && root.noise(index + 211) < 0.5

            transform: Scale {
                origin.x: hose.modelData.start + hose.modelData.length / 2
                xScale: hose.reversed ? -1 : 1
            }
            readonly property real tail: loose ? Math.min(30, modelData.length * 0.5) : 0
            readonly property real bendAt: modelData.start + modelData.length - tail
            readonly property real mid: laneAt + root.lane / 2
            // Gravity decides the bend. Along a bar the free end droops a fixed amount and its tip
            // swings left and right. Down a spine it already hangs straight and swings side to side.
            readonly property real reach: root.vertical ? 2 + 3 * root.noise(index + 67) : 9 + 13 * root.noise(index + 67)
            readonly property real amp: root.vertical ? 1 + reach * 0.3 : 1.5 + reach * 0.12   // a few pixels: it hangs, it does not flail
            readonly property real sway: amp * Surge.swing(7 + 6 * root.noise(index + 69), root.noise(index + 71))
            readonly property real curl: root.vertical ? sway : reach              // across the run
            readonly property real tipAt: bendAt + tail * 0.9 + (root.vertical ? 0 : sway)   // along the run

            FlexDuct {
                x: root.vertical ? hose.laneAt : hose.modelData.start
                y: root.vertical ? hose.modelData.start : hose.laneAt
                width: root.vertical ? root.lane : hose.modelData.length - hose.tail
                height: root.vertical ? hose.modelData.length - hose.tail : root.lane
                vertical: root.vertical
                flip: root.flip
                tone: root.light
                phase: root.noise(hose.index + 23)
                capEnd: !hose.loose
            }

            Shape {
                visible: hose.loose
                z: 3
                preferredRendererType: Shape.CurveRenderer

                ShapePath {
                    fillColor: "transparent"
                    strokeColor: Qt.darker(Theme.metal, 2.2)
                    strokeWidth: root.lane * 1
                    strokeStyle: ShapePath.SolidLine
                    dashPattern: [2 / root.lane, 2.4 / root.lane]
                    capStyle: ShapePath.FlatCap
                    startX: root.vertical ? hose.mid : hose.bendAt
                    startY: root.vertical ? hose.bendAt : hose.mid

                    PathCubic {
                        control1X: root.vertical ? hose.mid : hose.bendAt + hose.tail * 0.6
                        control1Y: root.vertical ? hose.bendAt + hose.tail * 0.6 : hose.mid
                        control2X: root.vertical ? hose.mid + hose.curl * 0.3 : hose.tipAt + hose.tail * 0.1
                        control2Y: root.vertical ? hose.bendAt + hose.tail : hose.mid + hose.curl * 0.3
                        x: root.vertical ? hose.mid + hose.curl : hose.tipAt
                        y: root.vertical ? hose.tipAt : hose.mid + hose.curl
                    }
                }

                ShapePath {
                    fillColor: "transparent"
                    strokeColor: Qt.lighter(Theme.metal, 1.5)
                    strokeWidth: root.lane * 0.45
                    strokeStyle: ShapePath.SolidLine
                    dashPattern: [2 / root.lane, 2.4 / root.lane]
                    capStyle: ShapePath.FlatCap
                    startX: root.vertical ? hose.mid : hose.bendAt
                    startY: root.vertical ? hose.bendAt : hose.mid

                    PathCubic {
                        control1X: root.vertical ? hose.mid : hose.bendAt + hose.tail * 0.6
                        control1Y: root.vertical ? hose.bendAt + hose.tail * 0.6 : hose.mid
                        control2X: root.vertical ? hose.mid + hose.curl * 0.3 : hose.tipAt + hose.tail * 0.1
                        control2Y: root.vertical ? hose.bendAt + hose.tail : hose.mid + hose.curl * 0.3
                        x: root.vertical ? hose.mid + hose.curl : hose.tipAt
                        y: root.vertical ? hose.tipAt : hose.mid + hose.curl
                    }
                }

                ShapePath {
                    fillColor: "transparent"
                    strokeColor: Qt.rgba(0, 0, 0, 0.55)
                    strokeWidth: root.lane * 1
                    strokeStyle: ShapePath.DashLine
                    dashPattern: [2 / root.lane, 2.4 / root.lane]
                    capStyle: ShapePath.FlatCap
                    startX: root.vertical ? hose.mid : hose.bendAt
                    startY: root.vertical ? hose.bendAt : hose.mid

                    PathCubic {
                        control1X: root.vertical ? hose.mid : hose.bendAt + hose.tail * 0.6
                        control1Y: root.vertical ? hose.bendAt + hose.tail * 0.6 : hose.mid
                        control2X: root.vertical ? hose.mid + hose.curl * 0.3 : hose.tipAt + hose.tail * 0.1
                        control2Y: root.vertical ? hose.bendAt + hose.tail : hose.mid + hose.curl * 0.3
                        x: root.vertical ? hose.mid + hose.curl : hose.tipAt
                        y: root.vertical ? hose.tipAt : hose.mid + hose.curl
                    }
                }
            }

            ConduitMouth {
                visible: hose.loose
                z: 3
                x: root.vertical ? hose.mid + hose.curl : hose.tipAt
                y: root.vertical ? hose.tipAt + 1 : hose.mid + hose.curl + 1
                bore: root.lane
                vertical: true           // a hanging tip opens downward on a bar and a spine alike
                tone: root.light
                phase: root.noise(hose.index + 23)
            }

            Repeater {   // the saddle fittings on the large duct at the take-off and the rejoin
                model: hose.modelData.rejoins ? [hose.modelData.start, hose.modelData.start + hose.modelData.length - 7] : [hose.modelData.start]

                Rectangle {
                    required property real modelData

                    x: root.vertical ? Math.min(hose.laneAt, hose.ductAt) : modelData
                    y: root.vertical ? modelData : Math.min(hose.laneAt, hose.ductAt)
                    width: root.vertical ? root.lane + root.large * 0.5 : 7
                    height: root.vertical ? 7 : root.lane + root.large * 0.5
                    color: Qt.lighter(Theme.metal, 1.35)
                    border.width: 1
                    border.color: Qt.darker(Theme.metal, 2.2)
                }
            }
        }
    }
}
