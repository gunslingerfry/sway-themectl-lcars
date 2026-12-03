import QtQuick
import QtQuick.Shapes

// A frame of exposed ductwork round the whole screen, for conduit themes in place of LockBars: a
// large duct and a small one inside it along all four edges, sweeping round the corners, with
// flanged joints that leak light, loose hoses hanging from the top run, and two lettered plates.
// The ducts are worn as the frame's are: soot and rust blooms on each bend, straps with bolts, stains
// on the large duct and smudges on the small, the small duct in cut sections, and one torn place in
// the large duct at the bottom left. All of it is static and placed by noise(), so it never changes.
// Colours and sizes arrive as properties, so the component needs no theme.
Item {
    id: root

    property int barH: 36
    property int outerR: 40
    property bool running: true         // false stills the hoses and the glows
    property color metal: "#565c58"
    property color light: "#66ff99"
    property color rust: "#73401a"      // rust blooms and stains
    property color ground: "#000000"    // what shows where a duct is cut away or torn
    property color plateText: "#66ff99"
    property color plateBack: "#000000"
    property string fontFamily: "Antonio"
    property int labelSize: 22
    property string registry
    property string statusText: "SESSION LOCKED"

    readonly property int lane: Math.round(barH * 0.19)
    readonly property int large: Math.round(barH * 0.40)
    readonly property int small: barH - 2 * lane - large - 3
    readonly property int reach: barH + Math.min(24, outerR - 12)      // where the straight runs take over from a bend
    readonly property var ducts: [{ "offset": lane + 1, "size": large }, { "offset": 2 * lane + large + 3, "size": small }]

    function noise(n) {
        const v = Math.sin(n * 12.9898 + 4.1) * 43758.5453;
        return v - Math.floor(v);
    }

    // The small duct's sections along a run of `len` px: [{ start, length, openStart, openEnd }].
    // A run's last section always reaches its end, where the neighbouring run takes over.
    function cuts(len, seed) {
        const out = [];
        let at = 0, n = 0;
        while (at < len - 30) {
            n++;
            let length = 150 + 300 * noise(seed * 97 + 17 + n);
            const last = at + length > len - 60;
            if (last) {
                length = len - at;
            }
            out.push({ "start": at, "length": length, "openStart": at > 0, "openEnd": !last });
            at += length + 20 + 50 * noise(seed * 97 + 29 + n);
        }
        if (out.length > 0 && out[out.length - 1].openEnd) {
            const tail = out[out.length - 1];
            tail.length = len - tail.start;
            tail.openEnd = false;
        }
        return out;
    }

    // How each cut end of a section is finished, as { end, kind, turn, fitted, outline, lip }. By
    // kind: a square flange; a flange knocked crooked; a bare end sawn off at a slant; a ragged
    // tear; or a split, sliced open along its length. A cut end's outline is the region cut away
    // and lip the bright raw edge, as points in the section's own frame.
    function endsOf(part, n, seed) {
        const out = [];
        [part.openStart, part.openEnd].forEach((open, end) => {
            if (!open) {
                return;
            }
            const key = seed * 61 + n * 11 + end * 5;
            const pick = noise(key + 601), turn = (noise(key + 607) - 0.5) * 2;      // turn: -1..1
            const kind = pick < 0.18 ? "flange" : pick < 0.32 ? "crooked" : pick < 0.54 ? "sawn" : pick < 0.76 ? "torn" : "split";
            const fitted = kind === "flange" || kind === "crooked";
            const high = turn > 0;                                                    // which side a slant or split favours
            const at = (back, across) => Qt.point(end === 0 ? back : 3 - back, (high ? across : 1 - across) * (small + 4));
            const edge = fitted ? [] : kind === "sawn" ? [[7, 0], [3.5, 0.5], [0, 1]]
                       : kind === "torn" ? [[6, 0], [1, 0.22], [5, 0.42], [0, 0.6], [4, 0.8], [1, 1]]
                       : [[16 + 10 * pick, 0], [9, 0.3], [0, 0.62]];
            out.push({ "end": end, "kind": kind, "turn": turn, "fitted": fitted,
                       "outline": fitted ? [] : edge.map(p => at(p[0], p[1])).concat([at(-2, kind === "split" ? 0.62 : 1.1), at(-2, -0.1), at(edge[0][0], -0.1)]),
                       "lip": fitted ? [] : edge.map(p => at(p[0], Math.max(0.2, Math.min(0.8, p[1])))) });
        });
        return out;
    }

    // Dirt on the large duct: { at, length, kind, across, weight } where kind is "soot" (a dark band
    // round the duct), "rust" (a brown patch on one side), "scratch" (a short bright scrape), or
    // "streak" (a long faint stain), and across is 0..1 over the duct's width.
    function stains(len, seed) {
        const out = [];
        for (let at = 30 * noise(seed * 97 + 301), n = 0; at < len - 8; n++) {
            const pick = noise(seed * 97 + 311 + n);
            const kind = pick < 0.34 ? "soot" : pick < 0.6 ? "rust" : pick < 0.82 ? "scratch" : "streak";
            const length = kind === "scratch" ? 7 + 16 * noise(seed * 97 + 331 + n) : kind === "streak" ? 60 + 90 * noise(seed * 97 + 331 + n) : 14 + 40 * noise(seed * 97 + 331 + n);
            out.push({ "at": at, "length": Math.min(length, len - at), "kind": kind, "across": noise(seed * 97 + 347 + n), "weight": 0.5 + 0.5 * noise(seed * 97 + 353 + n) });
            at += length * 0.6 + 120 + 260 * noise(seed * 97 + 367 + n);
        }
        return out;
    }

    // A section's one soot or rust smudge, clear of its ends and relative to its start, or null.
    function smudgeOf(part, n, seed) {
        if (part.length < 40 || noise(seed * 97 + 401 + n) < 0.3) {
            return null;
        }
        const length = Math.min(part.length - 16, 10 + 30 * noise(seed * 97 + 409 + n));
        return { "at": 8 + (part.length - 16 - length) * noise(seed * 97 + 419 + n), "length": length,
                 "rust": noise(seed * 97 + 421 + n) < 0.45, "weight": 0.5 + 0.5 * noise(seed * 97 + 431 + n) };
    }

    // Where a strap ties the small duct to the large one: spaced along the run, only where a
    // section is there to hold, and not within a `holes` span [from, to].
    function straps(len, parts, seed, holes) {
        const out = [];
        for (let at = 18 + 50 * noise(seed * 97 + 151); at < len - 12; at += 70 + 80 * noise(seed * 97 + 157 + out.length)) {
            if (parts.some(part => at > part.start + 9 && at < part.start + part.length - 9) && !holes.some(h => at > h[0] && at < h[1])) {
                out.push(at);
            }
        }
        return out;
    }

    // The straps as one SVG path of outlines, and their bolts as another of small circles.
    function strapPath(list) {
        const span = large + lane + small + 6;
        return list.map(at => "M " + (reach + at - 1.5) + " " + (lane - 0.5) + " h 4 v " + (span - 1) + " h -4 z").join(" ");
    }

    function boltPath(list) {
        const span = large + lane + small + 6;
        const bolt = (x, y) => "M " + (x - 1.5) + " " + y + " a 1.5 1.5 0 1 0 3 0 a 1.5 1.5 0 1 0 -3 0 z";
        return list.map(at => bolt(reach + at + 0.5, lane + 1.5) + " " + bolt(reach + at + 0.5, lane + span - 3.5)).join(" ");
    }

    // Everything of the frame that never moves, drawn once into a texture, so that a frame of the
    // hoses' and the glows' motion costs the same however much wear the ducts carry.
    Item {
        anchors.fill: parent
        layer.enabled: true

        // One quadrant, drawn for the top-left corner and flipped into the other three: both bends,
        // and each duct's run to the middle of the top and left edges.
        Repeater {
            model: 4

            Item {
                id: quadrant

                required property int index

                anchors.fill: parent
                transform: Scale {
                    origin.x: root.width / 2
                    origin.y: root.height / 2
                    xScale: quadrant.index % 2 ? -1 : 1
                    yScale: quadrant.index >= 2 ? -1 : 1
                }

                Repeater {
                    model: root.ducts

                    Item {
                        id: duct

                        required property var modelData
                        required property int index
                        readonly property real offset: modelData.offset
                        readonly property real size: modelData.size
                        readonly property real turn: root.reach - offset

                        Rectangle {      // along the top (the small duct's runs are laid in sections below)
                            visible: duct.index === 0
                            x: root.reach
                            y: duct.offset
                            width: root.width / 2 - x + 1
                            height: duct.size
                            gradient: Gradient {
                                GradientStop { position: 0; color: Qt.darker(root.metal, 2.0) }
                                GradientStop { position: 0.28; color: Qt.lighter(root.metal, 1.6) }
                                GradientStop { position: 0.55; color: duct.index === 0 ? root.metal : Qt.lighter(root.metal, 1.16) }
                                GradientStop { position: 1; color: Qt.darker(root.metal, 2.8) }
                            }
                        }

                        Rectangle {      // down the side
                            visible: duct.index === 0
                            x: duct.offset
                            y: root.reach
                            width: duct.size
                            height: root.height / 2 - y + 1
                            gradient: Gradient {
                                orientation: Gradient.Horizontal

                                GradientStop { position: 0; color: Qt.darker(root.metal, 2.0) }
                                GradientStop { position: 0.28; color: Qt.lighter(root.metal, 1.6) }
                                GradientStop { position: 0.55; color: duct.index === 0 ? root.metal : Qt.lighter(root.metal, 1.16) }
                                GradientStop { position: 1; color: Qt.darker(root.metal, 2.8) }
                            }
                        }

                        Shape {          // the bend: dark body, mid tone, highlight
                            x: duct.offset
                            y: duct.offset
                            preferredRendererType: Shape.CurveRenderer

                            ShapePath {
                                fillColor: "transparent"
                                strokeColor: Qt.darker(root.metal, 2.4)
                                strokeWidth: duct.size
                                capStyle: ShapePath.FlatCap
                                startX: duct.size / 2
                                startY: duct.turn

                                PathArc { x: duct.turn; y: duct.size / 2; radiusX: duct.turn - duct.size / 2; radiusY: duct.turn - duct.size / 2 }
                            }

                            ShapePath {
                                fillColor: "transparent"
                                strokeColor: root.metal
                                strokeWidth: duct.size * 0.6
                                capStyle: ShapePath.FlatCap
                                startX: duct.size * 0.4
                                startY: duct.turn

                                PathArc { x: duct.turn; y: duct.size * 0.4; radiusX: duct.turn - duct.size * 0.4; radiusY: duct.turn - duct.size * 0.4 }
                            }

                            ShapePath {
                                fillColor: "transparent"
                                strokeColor: Qt.lighter(root.metal, 1.6)
                                strokeWidth: Math.max(1.5, duct.size * 0.2)
                                capStyle: ShapePath.FlatCap
                                startX: duct.size * 0.3
                                startY: duct.turn

                                PathArc { x: duct.turn; y: duct.size * 0.3; radiusX: duct.turn - duct.size * 0.3; radiusY: duct.turn - duct.size * 0.3 }
                            }
                        }

                        // Grime in the turn: a soft dark smear on the bend, and a rust bloom beside it.
                        DuctGlow {
                            x: duct.offset + duct.turn * 0.3
                            y: duct.offset + duct.turn * 0.3
                            steady: true
                            running: false
                            radius: duct.size * 1.1
                            tone: "#000000"
                            strength: 0.55
                        }

                        DuctGlow {
                            visible: duct.size > 8
                            x: duct.offset + duct.turn * 0.62
                            y: duct.offset + duct.size * 0.5
                            steady: true
                            running: false
                            radius: duct.size * 0.7
                            tone: root.rust
                            strength: 0.5
                        }

                        Repeater {       // a flange at each end of the bend
                            model: 2

                            Rectangle {
                                required property int index

                                x: index === 0 ? root.reach - 3 : duct.offset - 2
                                y: index === 0 ? duct.offset - 2 : root.reach - 3
                                width: index === 0 ? 6 : duct.size + 4
                                height: index === 0 ? duct.size + 4 : 6
                                color: Qt.lighter(root.metal, 1.5)
                                border.width: 1
                                border.color: Qt.darker(root.metal, 2.2)
                            }
                        }
                    }
                }

                // Wear on the straight runs, worked out for a run along the top and turned into the side
                // run by swapping x and y: stains, the small duct in sections, and the straps.
                Repeater {
                    model: 2

                    Item {
                        id: run

                        required property int index
                        readonly property bool vertical: index === 1
                        readonly property real len: (vertical ? root.height : root.width) / 2 - root.reach + 1
                        readonly property int seed: quadrant.index * 2 + index
                        readonly property var parts: root.cuts(len, seed)
                        readonly property var holes: quadrant.index === 2 && !vertical ? [[28, 110]] : []    // the torn place
                        readonly property var posts: root.straps(len, parts, seed, holes)

                        transform: Matrix4x4 {
                            matrix: run.vertical ? Qt.matrix4x4(0, 1, 0, 0, 1, 0, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1) : Qt.matrix4x4()
                        }

                        Repeater {       // dirt on the large duct, fading in and out along it
                            model: root.stains(run.len, run.seed)

                            Rectangle {
                                id: stain

                                required property var modelData
                                readonly property bool band: modelData.kind === "soot" || modelData.kind === "streak"
                                readonly property real cover: band ? root.large : modelData.kind === "rust" ? root.large * 0.55 : 1.5
                                readonly property color tone: modelData.kind === "rust" ? Qt.alpha(root.rust, 0.55 * modelData.weight)
                                                            : modelData.kind === "scratch" ? Qt.alpha(Qt.lighter(root.metal, 2.2), 0.55 * modelData.weight)
                                                            : modelData.kind === "streak" ? Qt.rgba(0, 0, 0, 0.28 * modelData.weight)
                                                            : Qt.rgba(0, 0, 0, 0.6 * modelData.weight)

                                x: root.reach + modelData.at
                                y: root.lane + 1 + (band ? 0 : (root.large - cover) * modelData.across)
                                width: modelData.length
                                height: cover
                                gradient: Gradient {
                                    orientation: Gradient.Horizontal

                                    GradientStop { position: 0; color: Qt.alpha(stain.tone, 0) }
                                    GradientStop { position: 0.3; color: stain.tone }
                                    GradientStop { position: 0.65; color: stain.tone }
                                    GradientStop { position: 1; color: Qt.alpha(stain.tone, 0) }
                                }
                            }
                        }

                        Repeater {       // the small duct, in sections; some with a cut end sag out of line
                            model: run.parts

                            Rectangle {
                                id: section

                                required property var modelData
                                required property int index
                                readonly property var ends: root.endsOf(modelData, index, run.seed)
                                readonly property var smear: root.smudgeOf(modelData, index, run.seed)
                                readonly property bool free: modelData.openStart || modelData.openEnd
                                readonly property real knock: free && root.noise(run.seed * 61 + index * 7 + 503) < 0.55
                                    ? (root.noise(run.seed * 61 + index * 7 + 509) < 0.5 ? -1 : 1) * Math.min(2.4, 0.7 + 1.7 * root.noise(run.seed * 61 + index * 7 + 521),
                                                                                                               Math.atan(5 / Math.max(20, modelData.length)) * 180 / Math.PI)
                                    : 0

                                x: root.reach + modelData.start
                                y: 2 * root.lane + root.large + 3
                                width: modelData.length
                                height: root.small
                                rotation: knock
                                transformOrigin: modelData.openStart && modelData.openEnd ? Item.Center : modelData.openEnd ? Item.Left : Item.Right
                                antialiasing: true
                                gradient: Gradient {
                                    GradientStop { position: 0; color: Qt.darker(root.metal, 2.0) }
                                    GradientStop { position: 0.3; color: Qt.lighter(root.metal, 1.6) }
                                    GradientStop { position: 1; color: Qt.darker(root.metal, 2.8) }
                                }

                                Repeater {       // a soot or rust smudge
                                    model: section.smear ? [section.smear] : []

                                    Rectangle {
                                        id: smudge

                                        required property var modelData
                                        readonly property color tone: modelData.rust ? Qt.alpha(root.rust, 0.6 * modelData.weight) : Qt.rgba(0, 0, 0, 0.6 * modelData.weight)

                                        x: modelData.at
                                        width: modelData.length
                                        height: parent.height
                                        gradient: Gradient {
                                            orientation: Gradient.Horizontal

                                            GradientStop { position: 0; color: Qt.alpha(smudge.tone, 0) }
                                            GradientStop { position: 0.5; color: smudge.tone }
                                            GradientStop { position: 1; color: Qt.alpha(smudge.tone, 0) }
                                        }
                                    }
                                }

                                Repeater {       // fitted ends: a flange, square or knocked crooked
                                    model: section.ends.filter(e => e.fitted)

                                    Rectangle {
                                        required property var modelData

                                        x: modelData.end === 0 ? 0 : section.width - 3
                                        y: -2 + (modelData.kind === "crooked" ? modelData.turn * 1.5 : 0)
                                        width: 3
                                        height: root.small + 4
                                        rotation: modelData.kind === "crooked" ? modelData.turn * 14 : 0
                                        antialiasing: true
                                        color: Qt.lighter(root.metal, 1.3 + 0.3 * root.noise(run.seed * 61 + section.index * 11 + modelData.end * 5 + 601))
                                        border.width: 1
                                        border.color: Qt.darker(root.metal, 2.2)
                                    }
                                }

                                Repeater {       // cut ends: part of the duct cut away, the raw edge bright
                                    model: section.ends.filter(e => !e.fitted)

                                    Shape {
                                        id: cutEnd

                                        required property var modelData

                                        x: modelData.end === 0 ? 0 : section.width - 3
                                        y: -2
                                        preferredRendererType: Shape.CurveRenderer

                                        ShapePath {
                                            strokeWidth: -1
                                            fillColor: root.ground

                                            PathPolyline { path: cutEnd.modelData.outline }
                                        }

                                        ShapePath {
                                            fillColor: "transparent"
                                            strokeColor: Qt.alpha(Qt.lighter(root.metal, 2.0), 0.85)
                                            strokeWidth: 1

                                            PathPolyline { path: cutEnd.modelData.lip }
                                        }
                                    }
                                }
                            }
                        }

                        Shape {          // straps across both ducts, a bolt at each end
                            preferredRendererType: Shape.CurveRenderer

                            ShapePath {
                                fillColor: Qt.darker(root.metal, 1.3)
                                strokeColor: Qt.lighter(root.metal, 1.7)
                                strokeWidth: 1

                                PathSvg { path: root.strapPath(run.posts) }
                            }

                            ShapePath {
                                fillColor: Qt.lighter(root.metal, 2.2)
                                strokeWidth: -1

                                PathSvg { path: root.boltPath(run.posts) }
                            }
                        }
                    }
                }

                // The large duct torn through at the bottom left, just past the bend: a gap with ragged
                // ends, the far length wrenched about a collar that still holds it, and light in the gap.
                Repeater {
                    model: quadrant.index === 2 ? 1 : 0

                    Item {
                        id: breach

                        readonly property int gap: 15
                        readonly property int wrenched: 52      // px of duct past the gap that sit askew

                        x: root.reach + 34
                        y: root.lane + 1

                        Shape {          // clear the duct from the near end's edge to the collar
                            preferredRendererType: Shape.CurveRenderer

                            ShapePath {
                                strokeWidth: -1
                                fillColor: root.ground
                                startX: 3
                                startY: -3

                                PathLine { x: 0; y: root.large * 0.18 }
                                PathLine { x: 5; y: root.large * 0.36 }
                                PathLine { x: 1; y: root.large * 0.55 }
                                PathLine { x: 6; y: root.large * 0.74 }
                                PathLine { x: 2; y: root.large + 3 }
                                PathLine { x: breach.gap + breach.wrenched; y: root.large + 3 }
                                PathLine { x: breach.gap + breach.wrenched; y: -3 }
                                PathLine { x: 3; y: -3 }
                            }

                            ShapePath {      // the near end's torn lip
                                fillColor: "transparent"
                                strokeColor: Qt.lighter(root.metal, 2.0)
                                strokeWidth: 1
                                startX: 3
                                startY: 0

                                PathLine { x: 0; y: root.large * 0.18 }
                                PathLine { x: 5; y: root.large * 0.36 }
                                PathLine { x: 1; y: root.large * 0.55 }
                                PathLine { x: 6; y: root.large * 0.74 }
                                PathLine { x: 2; y: root.large }
                            }
                        }

                        Item {           // the far length, wrenched about the collar
                            x: breach.gap
                            width: breach.wrenched
                            height: root.large
                            rotation: 5     // the quadrant is flipped: this reads as 5 degrees the other way on screen, downward
                            transformOrigin: Item.Right
                            antialiasing: true

                            Rectangle {
                                anchors.fill: parent
                                antialiasing: true
                                gradient: Gradient {
                                    GradientStop { position: 0; color: Qt.darker(root.metal, 2.0) }
                                    GradientStop { position: 0.3; color: Qt.lighter(root.metal, 1.6) }
                                    GradientStop { position: 1; color: Qt.darker(root.metal, 2.8) }
                                }
                            }

                            Shape {      // its end, cut to the same profile as the near one
                                preferredRendererType: Shape.CurveRenderer

                                ShapePath {
                                    strokeWidth: -1
                                    fillColor: root.ground
                                    startX: -3
                                    startY: -3

                                    PathLine { x: 3; y: -3 }
                                    PathLine { x: 3; y: 0 }
                                    PathLine { x: 0; y: root.large * 0.18 }
                                    PathLine { x: 5; y: root.large * 0.36 }
                                    PathLine { x: 1; y: root.large * 0.55 }
                                    PathLine { x: 6; y: root.large * 0.74 }
                                    PathLine { x: 2; y: root.large }
                                    PathLine { x: 2; y: root.large + 3 }
                                    PathLine { x: -3; y: root.large + 3 }
                                    PathLine { x: -3; y: -3 }
                                }

                                ShapePath {
                                    fillColor: "transparent"
                                    strokeColor: Qt.lighter(root.metal, 2.0)
                                    strokeWidth: 1
                                    startX: 3
                                    startY: 0

                                    PathLine { x: 0; y: root.large * 0.18 }
                                    PathLine { x: 5; y: root.large * 0.36 }
                                    PathLine { x: 1; y: root.large * 0.55 }
                                    PathLine { x: 6; y: root.large * 0.74 }
                                    PathLine { x: 2; y: root.large }
                                }
                            }
                        }

                        Rectangle {      // the collar the wrenched length hangs from
                            x: breach.gap + breach.wrenched - 3
                            y: -2
                            width: 6
                            height: root.large + 4
                            color: Qt.lighter(root.metal, 1.5)
                            border.width: 1
                            border.color: Qt.darker(root.metal, 2.2)
                        }

                        DuctGlow {       // light spilling out of both torn ends
                            x: breach.gap / 2 + 2
                            y: root.large * 0.5
                            steady: true
                            running: false
                            radius: 15
                            tone: root.light
                            strength: 0.4
                        }
                    }
                }
            }
        }
    }

    // The joints, whose leaking light breathes: quadrant by quadrant, as the ducts above.
    Repeater {
        model: 4

        Item {
            id: lit

            required property int index

            anchors.fill: parent
            transform: Scale {
                origin.x: root.width / 2
                origin.y: root.height / 2
                xScale: lit.index % 2 ? -1 : 1
                yScale: lit.index >= 2 ? -1 : 1
            }

            // Flanged joints along the large duct's top run, some leaking light inward.
            Repeater {
                model: Math.max(0, Math.floor((root.width / 2 - root.reach - 60) / 190))

                Item {
                    required property int index
                    readonly property real pick: root.noise(lit.index * 17 + index * 3 + 1)

                    x: root.reach + 90 + index * 190 + 60 * root.noise(lit.index * 7 + index)
                    y: root.lane - 1

                    Rectangle {
                        width: 6
                        height: root.large + 4
                        color: Qt.lighter(root.metal, 1.5)
                        border.width: 1
                        border.color: Qt.darker(root.metal, 2.2)
                    }

                    DuctGlow {
                        visible: parent.pick < 0.36 || parent.pick > 0.64
                        running: root.running
                        x: 3
                        y: root.large + 4
                        radius: root.lane + 12
                        tone: root.light
                        strength: 0.5
                        phase: parent.pick
                    }
                }
            }

            // And down the side run.
            Repeater {
                model: Math.max(0, Math.floor((root.height / 2 - root.reach - 40) / 190))

                Item {
                    required property int index
                    readonly property real pick: root.noise(lit.index * 23 + index * 5 + 2)

                    x: root.lane - 1
                    y: root.reach + 70 + index * 190 + 50 * root.noise(lit.index * 11 + index)

                    Rectangle {
                        width: root.large + 4
                        height: 6
                        color: Qt.lighter(root.metal, 1.5)
                        border.width: 1
                        border.color: Qt.darker(root.metal, 2.2)
                    }

                    DuctGlow {
                        visible: parent.pick < 0.36 || parent.pick > 0.64
                        running: root.running
                        x: root.large + 4
                        y: 3
                        radius: root.lane + 12
                        tone: root.light
                        strength: 0.5
                        phase: parent.pick
                    }
                }
            }
        }
    }

    // Loose hoses hanging from the top run, each its own length, tip lit and swinging.
    Repeater {
        model: Math.max(2, Math.floor(root.width / 700))

        Item {
            id: hose

            required property int index
            readonly property real seed: root.noise(index * 9 + 5)
            readonly property real startX: root.width * (index + 0.35 + 0.4 * seed) / Math.max(2, Math.floor(root.width / 700))
            readonly property real startY: root.barH - root.lane / 2
            readonly property real drop: 30 + 90 * root.noise(index * 13 + 7)
            readonly property int bore: 8 + Math.round(4 * seed)
            property real tipX: startX + 26

            SequentialAnimation on tipX {
                running: hose.visible && root.running
                loops: Animation.Infinite

                NumberAnimation { to: hose.startX + 36; duration: 2600 + 2000 * hose.seed; easing.type: Easing.InOutSine }
                NumberAnimation { to: hose.startX + 16; duration: 2600 + 2000 * hose.seed; easing.type: Easing.InOutSine }
            }

            Shape {
                preferredRendererType: Shape.CurveRenderer

                ShapePath {
                    fillColor: "transparent"
                    strokeColor: Qt.darker(root.metal, 2.2)
                    strokeWidth: hose.bore
                    capStyle: ShapePath.FlatCap
                    startX: hose.startX
                    startY: hose.startY

                    PathCubic { control1X: hose.startX + 30; control1Y: hose.startY; control2X: hose.tipX; control2Y: hose.startY + hose.drop * 0.35; x: hose.tipX; y: hose.startY + hose.drop }
                }

                ShapePath {
                    fillColor: "transparent"
                    strokeColor: Qt.lighter(root.metal, 1.5)
                    strokeWidth: hose.bore * 0.45
                    capStyle: ShapePath.FlatCap
                    startX: hose.startX
                    startY: hose.startY

                    PathCubic { control1X: hose.startX + 30; control1Y: hose.startY; control2X: hose.tipX; control2Y: hose.startY + hose.drop * 0.35; x: hose.tipX; y: hose.startY + hose.drop }
                }

                ShapePath {
                    fillColor: "transparent"
                    strokeColor: Qt.rgba(0, 0, 0, 0.55)
                    strokeWidth: hose.bore
                    strokeStyle: ShapePath.DashLine
                    dashPattern: [2 / hose.bore, 2.4 / hose.bore]
                    capStyle: ShapePath.FlatCap
                    startX: hose.startX
                    startY: hose.startY

                    PathCubic { control1X: hose.startX + 30; control1Y: hose.startY; control2X: hose.tipX; control2Y: hose.startY + hose.drop * 0.35; x: hose.tipX; y: hose.startY + hose.drop }
                }
            }

            Rectangle {
                x: hose.tipX - hose.bore / 2
                y: hose.startY + hose.drop - 1
                width: hose.bore
                height: Math.max(2, hose.bore * 0.3)
                radius: height / 2
                color: Qt.lighter(root.light, 1.15)
            }

            DuctGlow {
                x: hose.tipX
                y: hose.startY + hose.drop + 2
                radius: hose.bore * 1.9
                tone: root.light
                strength: 0.75
                phase: hose.seed
                running: root.running
            }
        }
    }

    // Plates: the registry, knocked a little askew, and the status.
    Repeater {
        model: [{ "text": root.registry, "left": true, "knock": -3.2 }, { "text": root.statusText, "left": false, "knock": 0 }]

        Rectangle {
            required property var modelData

            x: modelData.left ? root.reach + 40 : root.width - root.reach - 40 - width
            y: 1
            width: plate.implicitWidth + 16
            height: root.barH - 2
            rotation: modelData.knock
            antialiasing: true
            visible: modelData.text.length > 0
            color: root.plateBack
            border.width: 1
            border.color: root.plateText

            Text {
                id: plate

                anchors.centerIn: parent
                text: parent.modelData.text
                color: Qt.lighter(root.plateText, 1.3)
                font.family: root.fontFamily
                font.pixelSize: Math.min(root.labelSize, Math.round(root.barH * 0.62))
                font.capitalization: Font.AllUppercase
            }
        }
    }
}
