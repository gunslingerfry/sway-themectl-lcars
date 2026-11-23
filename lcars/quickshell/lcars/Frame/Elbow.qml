import QtQuick
import Quickshell
import QtQuick.Shapes
import ".."

// Corner piece joining a header or footer bar to a sidebar column.
// Built for the topLeft corner and flipped for the others. The piece is
// (W + arm) wide and (h + drop) tall; the label sits in the bar arm.
// With the `chamfer` geometry token set, both corners are straight 45-degree cuts of the same
// reach as the radii (the Cardassian look) instead of arcs.
Item {
    id: root

    property string corner: "topLeft"
    property color fill: Theme.role("frame_primary")
    property int arm: 0
    property int drop: Theme.geometry("R")
    property string label
    property int labelSize: Math.min(20, Math.round(Theme.geometry("h") * 0.72))
    // For a label that counts: the mono face, whose digits are all one width, so neither they
    // nor the plate shift as it ticks. It is squeezed a little sideways, to sit closer to the tall,
    // narrow display face on the plates beside it, with more room at each end.
    property bool labelMono: false
    readonly property real labelSqueeze: labelMono ? 0.84 : 1
    // Shown dimmed before the label, such as a leading zero on a counter.
    property string labelLead: ""
    readonly property int labelPad: Theme.geometry("g") * (labelMono ? 3 : 1)

    readonly property bool flipX: corner.endsWith("Right")
    readonly property bool flipY: corner.startsWith("bottom")
    readonly property int sideW: Theme.geometry("W")
    readonly property int barH: Theme.geometry("h")
    readonly property int outerR: Theme.geometry("R")
    readonly property int innerR: Theme.geometry("r")
    readonly property bool chamfer: Theme.geometry("chamfer") > 0
    readonly property int lane: Math.round(barH * 0.19)
    readonly property int large: Math.round(barH * 0.40)
    readonly property int small: barH - 2 * lane - large - 3
    readonly property int reach: barH + Math.min(24, drop - 12)   // where the straight runs take over from the bend
    // Where this corner lies round the sweep's loop, and how lit it is as the light passes.
    property real place: 0
    readonly property real lit: Theme.conduit ? Surge.boost(place) : 0
    // The lettered plate answers over the short stretch screens use, from its own spot.
    property real platePlace: 0
    readonly property real plateLit: Theme.conduit ? Surge.near(platePlace) : 0

    function locate() {
        const at = mapToItem(null, flipX ? width : 0, flipY ? height : 0);
        place = Surge.place(at.x + (QsWindow.window?.screen?.x ?? 0), at.y);
        const mid = labelPlate.mapToItem(null, labelPlate.width / 2, labelPlate.height / 2);
        platePlace = Surge.place(mid.x + (QsWindow.window?.screen?.x ?? 0), mid.y);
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

    Component.onCompleted: Qt.callLater(locate)
    onWidthChanged: Qt.callLater(locate)

    // The painted L, as two rectangles: clicks land there, and the window's input mask follows them,
    // so the content corner inside the curve stays with the windows below.
    readonly property Item barHit: barHitArea
    readonly property Item sideHit: sideHitArea

    signal clicked()

    implicitWidth: sideW + arm
    implicitHeight: barH + drop

    Shape {
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer
        transform: Scale {
            origin.x: root.width / 2
            origin.y: root.height / 2
            xScale: root.flipX ? -1 : 1
            yScale: root.flipY ? -1 : 1
        }

        ShapePath {
            fillColor: root.chamfer && !Theme.conduit ? root.fill : "transparent"
            strokeWidth: -1

            PathPolyline {
                path: [
                    Qt.point(0, root.outerR), Qt.point(root.outerR, 0), Qt.point(root.width, 0),
                    Qt.point(root.width, root.barH), Qt.point(root.sideW + root.innerR, root.barH),
                    Qt.point(root.sideW, root.barH + root.innerR), Qt.point(root.sideW, root.height),
                    Qt.point(0, root.height), Qt.point(0, root.outerR)
                ]
            }
        }

        ShapePath {
            fillColor: root.chamfer || Theme.conduit ? "transparent" : root.fill
            strokeWidth: -1
            startX: 0
            startY: root.outerR

            PathArc {
                x: root.outerR
                y: 0
                radiusX: root.outerR
                radiusY: root.outerR
                direction: PathArc.Clockwise
            }
            PathLine { x: root.width; y: 0 }
            PathLine { x: root.width; y: root.barH }
            PathLine { x: root.sideW + root.innerR; y: root.barH }
            PathArc {
                x: root.sideW
                y: root.barH + root.innerR
                radiusX: root.innerR
                radiusY: root.innerR
                direction: PathArc.Counterclockwise
            }
            PathLine { x: root.sideW; y: root.height }
            PathLine { x: 0; y: root.height }
            PathLine { x: 0; y: root.outerR }
        }

    }

    // Conduit themes: the bar's large and small ducts turn down into the sidebar's spine. Lane
    // sizes match Conduit's: flex lane, large duct, flex lane, small duct, from the outer edge.
    Repeater {
        model: Theme.conduit ? [{ "offset": root.lane + 1, "size": root.large }, { "offset": 2 * root.lane + root.large + 3, "size": root.small }] : []

        Item {
            id: bend

            required property var modelData
            readonly property real offset: modelData.offset
            readonly property real size: modelData.size
            readonly property real turn: root.reach - offset     // box in which this duct makes its quarter turn

            anchors.fill: parent
            transform: Scale {
                origin.x: root.width / 2
                origin.y: root.height / 2
                xScale: root.flipX ? -1 : 1
                yScale: root.flipY ? -1 : 1
            }

            Rectangle {      // along the bar
                x: root.reach
                y: bend.offset
                width: root.width - x + Theme.geometry("g")   // across the grout to the bar's first piece
                height: bend.size
                gradient: Gradient {
                    GradientStop { position: 0; color: Qt.darker(Theme.metal, 2.0) }
                    GradientStop { position: 0.3; color: Qt.lighter(Theme.metal, 1.6) }
                    GradientStop { position: 1; color: Qt.darker(Theme.metal, 2.8) }
                }
            }

            Rectangle {      // down the spine
                x: bend.offset
                y: root.reach
                width: bend.size
                height: root.height - y + Theme.geometry("g")   // across the grout to the spine's first piece
                gradient: Gradient {
                    orientation: Gradient.Horizontal

                    GradientStop { position: 0; color: Qt.darker(Theme.metal, 2.0) }
                    GradientStop { position: 0.3; color: Qt.lighter(Theme.metal, 1.6) }
                    GradientStop { position: 1; color: Qt.darker(Theme.metal, 2.8) }
                }
            }

            // The quarter turn joining them: three concentric strokes stand in for the straight
            // runs' shading, dark body, mid tone, and a highlight a third of the way in.
            Shape {
                x: bend.offset
                y: bend.offset
                width: bend.turn
                height: bend.turn
                preferredRendererType: Shape.CurveRenderer

                ShapePath {
                    fillColor: "transparent"
                    strokeColor: Qt.darker(Theme.metal, 2.4)
                    strokeWidth: bend.size
                    capStyle: ShapePath.FlatCap
                    startX: bend.size / 2
                    startY: bend.turn

                    PathArc {
                        x: bend.turn
                        y: bend.size / 2
                        radiusX: bend.turn - bend.size / 2
                        radiusY: bend.turn - bend.size / 2
                        direction: PathArc.Clockwise
                    }
                }

                ShapePath {
                    fillColor: "transparent"
                    strokeColor: Theme.metal
                    strokeWidth: bend.size * 0.6
                    capStyle: ShapePath.FlatCap
                    startX: bend.size * 0.4
                    startY: bend.turn

                    PathArc {
                        x: bend.turn
                        y: bend.size * 0.4
                        radiusX: bend.turn - bend.size * 0.4
                        radiusY: bend.turn - bend.size * 0.4
                        direction: PathArc.Clockwise
                    }
                }

                ShapePath {
                    fillColor: "transparent"
                    strokeColor: Qt.lighter(Theme.metal, 1.6)
                    strokeWidth: Math.max(1.5, bend.size * 0.2)
                    capStyle: ShapePath.FlatCap
                    startX: bend.size * 0.3
                    startY: bend.turn

                    PathArc {
                        x: bend.turn
                        y: bend.size * 0.3
                        radiusX: bend.turn - bend.size * 0.3
                        radiusY: bend.turn - bend.size * 0.3
                        direction: PathArc.Clockwise
                    }
                }
            }

            // Grime in the turn, where it gathers: a soft dark smear on the bend, and on the large
            // duct a rust bloom beside it. One radial fill each; they never change.
            ConduitBloom {
                x: bend.offset + bend.turn * 0.3
                y: bend.offset + bend.turn * 0.3
                radius: bend.size * 1.1
                tone: "#000000"
                strength: 0.55
            }

            ConduitBloom {
                visible: bend.size > 8
                x: bend.offset + bend.turn * 0.62
                y: bend.offset + bend.size * 0.5
                radius: bend.size * 0.7
                tone: "#73401a"
                strength: 0.5
            }

            // The sweep's light on the large duct: the same tint the straight runs carry, laid over
            // the bar, the bend, and the spine of this corner together.
            // In the torn corner the bar is in two lengths: the stub before the tear lights with
            // the corner as the lap begins, and everything past the tear is the loop's far end.
            Rectangle {
                visible: bend.size === root.large && root.lit > 0
                x: root.reach
                y: bend.offset
                width: (breach.visible ? breach.x : root.width + Theme.geometry("g")) - x
                height: bend.size
                color: Qt.alpha(Surge.wash, 0.55 * root.lit)
            }

            Rectangle {
                visible: bend.size === root.large && breach.visible
                x: breach.x + breach.gap + breach.wrenched
                y: bend.offset
                width: root.width + Theme.geometry("g") - x
                height: bend.size
                color: Qt.alpha(Surge.wash, 0.55 * Surge.boost(1))
            }

            Rectangle {
                visible: bend.size === root.large && root.lit > 0
                x: bend.offset
                y: root.reach
                width: bend.size
                height: root.height - y + Theme.geometry("g")
                color: Qt.alpha(Surge.wash, 0.55 * root.lit)
            }

            Shape {
                visible: bend.size === root.large && root.lit > 0
                x: bend.offset
                y: bend.offset
                preferredRendererType: Shape.CurveRenderer

                ShapePath {
                    fillColor: "transparent"
                    strokeColor: Qt.alpha(Surge.wash, 0.55 * root.lit)
                    strokeWidth: bend.size
                    capStyle: ShapePath.FlatCap
                    startX: bend.size / 2
                    startY: bend.turn

                    PathArc {
                        x: bend.turn
                        y: bend.size / 2
                        radiusX: bend.turn - bend.size / 2
                        radiusY: bend.turn - bend.size / 2
                        direction: PathArc.Clockwise
                    }
                }
            }

            Repeater {       // a flange at each end of the turn
                model: 2

                Rectangle {
                    required property int index

                    x: index === 0 ? root.reach - 3 : bend.offset - 2
                    y: index === 0 ? bend.offset - 2 : root.reach - 3
                    width: index === 0 ? 6 : bend.size + 4
                    height: index === 0 ? bend.size + 4 : 6
                    color: Qt.lighter(Theme.metal, 1.5)
                    border.width: 1
                    border.color: Qt.darker(Theme.metal, 2.2)
                }
            }
        }
    }

    // The bottom-left corner's large duct is torn through just past the bend: a gap with ragged
    // ends and a dull glow in it, and a thin puff of smoke each time the sweep's light completes its lap and
    // arrives back here. All of it runs on the shared conduit clock.
    Item {
        id: breach

        readonly property real ductTop: root.height - root.lane - 1 - root.large    // the large duct's upper edge here
        readonly property real puff: 7                                               // seconds a puff lasts

        visible: Theme.conduit && root.corner === "bottomLeft"
        x: root.reach + 34
        y: ductTop

        // The break: the large duct has been torn through and sheared. Both ends carry the same
        // ragged profile, so they would fit back together, and the far length has been wrenched
        // downward a few degrees, hinging where a collar still holds it. The thin duct is untouched.
        readonly property int gap: 15
        readonly property int wrenched: 52          // px of duct past the gap that sit askew

        Shape {              // clear the duct from the near end's edge to the collar
            preferredRendererType: Shape.CurveRenderer

            ShapePath {
                strokeWidth: -1
                fillColor: Theme.role("bg")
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
                strokeColor: Qt.lighter(Theme.metal, 2.0)
                strokeWidth: 1
                startX: 3
                startY: 0

                PathLine { x: 0; y: root.large * 0.18 }
                PathLine { x: 5; y: root.large * 0.36 }
                PathLine { x: 1; y: root.large * 0.55 }
                PathLine { x: 6; y: root.large * 0.74 }
                PathLine { x: 2; y: root.large * 1 }
            }
        }

        Item {               // the far length, wrenched downward about the collar
            x: breach.gap
            width: breach.wrenched
            height: root.large
            rotation: -5
            transformOrigin: Item.Right
            antialiasing: true

            Rectangle {      // shaded as the rest of this run is, lit along its lower side
                anchors.fill: parent
                antialiasing: true
                gradient: Gradient {
                    GradientStop { position: 0; color: Qt.darker(Theme.metal, 2.8) }
                    GradientStop { position: 0.7; color: Qt.lighter(Theme.metal, 1.6) }
                    GradientStop { position: 1; color: Qt.darker(Theme.metal, 2.0) }
                }
            }

            // This length is the very end of the sweep's loop, so it takes the light as the
            // lap finishes, not with the corner beside it, which is the loop's beginning.
            Rectangle {
                anchors.fill: parent
                antialiasing: true
                color: Qt.alpha(Surge.wash, 0.55 * (Theme.conduit ? Surge.boost(1) : 0))
            }

            Shape {          // its end, cut to the same profile as the near one
                preferredRendererType: Shape.CurveRenderer

                ShapePath {
                    strokeWidth: -1
                    fillColor: Theme.role("bg")
                    startX: -3
                    startY: -3

                    PathLine { x: 3; y: -3 }
                    PathLine { x: 3; y: 0 }
                    PathLine { x: 0; y: root.large * 0.18 }
                    PathLine { x: 5; y: root.large * 0.36 }
                    PathLine { x: 1; y: root.large * 0.55 }
                    PathLine { x: 6; y: root.large * 0.74 }
                    PathLine { x: 2; y: root.large * 1 }
                    PathLine { x: 2; y: root.large + 3 }
                    PathLine { x: -3; y: root.large + 3 }
                    PathLine { x: -3; y: -3 }
                }

                ShapePath {
                    fillColor: "transparent"
                    strokeColor: Qt.lighter(Theme.metal, 2.0)
                    strokeWidth: 1
                    startX: 3
                    startY: 0

                    PathLine { x: 0; y: root.large * 0.18 }
                    PathLine { x: 5; y: root.large * 0.36 }
                    PathLine { x: 1; y: root.large * 0.55 }
                    PathLine { x: 6; y: root.large * 0.74 }
                    PathLine { x: 2; y: root.large * 1 }
                }
            }
        }

        Rectangle {          // the collar the wrenched length still hangs from
            x: breach.gap + breach.wrenched - 3
            y: -2
            width: 6
            height: root.large + 4
            color: Qt.lighter(Theme.metal, 1.5)
            border.width: 1
            border.color: Qt.darker(Theme.metal, 2.2)
        }

        ConduitBloom {       // light spilling out of both torn ends
            x: breach.gap / 2 + 2
            y: root.large * 0.5
            // It builds to about double as the sweep's light comes home, peaking as the smoke starts.
            readonly property real surge: Theme.conduit ? Surge.boost(1) : 0

            radius: 15 + 7 * surge
            tone: Surge.light
            strength: Math.min(1, (0.4 + 0.15 * Surge.swing(5.3, 0.2)) * (1 + surge))
        }

        Repeater {           // the puff: a few soft wisps, each a beat behind the last
            model: 5

            ConduitBloom {
                required property int index
                // 0..1 through this wisp's life, or past 1 while it waits for the next puff.
                // The puff is set off by the sweep's light arriving back at the tear.
                readonly property real life: (Surge.sinceArrival - index * 0.55) / breach.puff
                readonly property bool out: life >= 0 && life < 1

                visible: out
                x: 12 + (index - 2) * 2.5 + (10 + 4 * index) * life * Math.sin(life * 2.4 + index * 1.7)
                y: root.large * 0.2 - (34 + 9 * index) * life
                radius: 6 + (15 + 2 * index) * life
                tone: Qt.rgba(0.62, 0.68, 0.63, 1)
                strength: out ? 0.3 * Math.sin(Math.PI * Math.min(1, life)) * (1 - 0.5 * life) : 0
            }
        }
    }

    // The top-left plate has been knocked: it and its lettering turn together about its centre.
    readonly property real knock: Theme.conduit && corner === "topLeft" ? -3.2 : 0

    Rectangle {
        id: labelPlate

        antialiasing: true
        transform: Rotation { origin.x: labelPlate.width / 2; origin.y: labelPlate.height / 2; angle: root.knock }
        visible: Theme.conduit && root.label.length > 0
        x: labelItem.x + (root.flipX ? 0 : labelItem.width - width)
        y: labelItem.y + 1
        width: Math.min(labelItem.width, Math.ceil(labelItem.contentWidth * root.labelSqueeze) + 2 * root.labelPad)
        height: root.barH - 2
        color: Qt.rgba(root.fill.r * 0.22 * root.plateLit, root.fill.g * 0.22 * root.plateLit, root.fill.b * 0.22 * root.plateLit, 1)
        border.width: 1
        border.color: Qt.lighter(root.fill, 1 + 0.8 * root.plateLit)
    }

    Text {
        id: labelItem

        transform: [
            Scale {         // about the edge the text is aligned to, so that edge stays put
                origin.x: root.flipX ? 0 : labelItem.width
                xScale: root.labelSqueeze
            },
            Rotation {
                origin.x: labelPlate.x + labelPlate.width / 2 - labelItem.x
                origin.y: labelPlate.y + labelPlate.height / 2 - labelItem.y
                angle: root.knock
            }
        ]

        x: root.flipX ? 0 : root.sideW
        y: root.flipY ? root.drop : 0
        width: root.arm
        height: root.barH
        horizontalAlignment: root.flipX ? Text.AlignLeft : Text.AlignRight
        verticalAlignment: root.labelMono ? Text.AlignVCenter : Text.AlignBottom
        leftPadding: root.labelPad / root.labelSqueeze
        rightPadding: root.labelPad / root.labelSqueeze
        textFormat: root.labelLead ? Text.StyledText : Text.PlainText
        text: root.labelLead ? "<font color=\"" + Qt.darker(root.fill, Theme.conduit ? 2.2 : 1.5) + "\">" + root.labelLead + "</font>" + root.label
                             : root.label
        color: Theme.conduit ? Qt.lighter(root.fill, 1.3 + 0.7 * root.plateLit) : Theme.role("text_on_color")
        font.family: root.labelMono ? Theme.font("mono") : Theme.displayFamily
        font.hintingPreference: Font.PreferFullHinting
        font.pixelSize: root.labelSize
        font.weight: root.labelMono ? Font.Medium : Font.Normal      // the squeeze thins the strokes
        font.capitalization: Font.AllUppercase
        elide: Text.ElideRight
    }

    MouseArea {
        id: barHitArea

        x: 0
        y: root.flipY ? root.height - root.barH : 0
        width: root.width
        height: root.barH
        onClicked: root.clicked()
    }

    MouseArea {
        id: sideHitArea

        x: root.flipX ? root.width - root.sideW : 0
        y: 0
        width: root.sideW
        height: root.height
        onClicked: root.clicked()
    }
}
