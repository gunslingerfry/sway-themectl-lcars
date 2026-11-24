import QtQuick
import Quickshell
import QtQuick.Shapes
import ".."

// Flat LCARS colour block with an uppercase label in its bottom corner.
// In a conduit theme the block is drawn differently by size: one as tall as a bar becomes a run
// of pipes with its label on a plate; a taller one becomes a bare screen, a dark outlined panel
// hung beside the conduit on the frame's outer edge and joined to it by ribbed flex ducts.
// capLeft/capRight round that end into a half-pill; every other corner stays square.
// Blocks inside a mirrored Chrome flip their label to the bottom-left on their own.
Rectangle {
    id: root

    property color fill: Theme.role("frame_primary")
    property string label
    property int labelSize: Math.min(21, Math.round(Theme.geometry("h") * 0.75))   // fits the bar it may sit in
    property bool capLeft: false
    property bool capRight: false
    property bool mirrored: inheritedMirrored()
    property bool hoverable: false
    property bool centerLabel: false   // vertically centred label for short blocks (buttons)
    // False while the block cannot show anything, such as without a program it needs: it is then
    // hidden, and a sidebar gives its place to the blocks after it.
    property bool available: true
    readonly property alias containsMouse: mouse.containsMouse
    readonly property real labelHeight: labelText.implicitHeight
    readonly property Item labelItem: labelText   // for content that lines up with the label
    readonly property int padding: Theme.geometry("g")
    readonly property bool pipeRun: Theme.conduit && height <= Theme.geometry("h") + 1
    readonly property bool bareScreen: Theme.conduit && !pipeRun
    readonly property int spine: bareScreen ? Theme.geometry("h") : 0
    property real tilt: 0            // degrees a bare screen sits askew, as if knocked
    property bool cracked: false     // a bare screen that is always cracked, whatever its luck
    // Where this block sits on screen, as one number: what its cracks are drawn from, so two
    // blocks of the same size on different sides differ.
    property real where: 0
    property real place: 0           // where it lies round the sweep's loop
    // 0..1 while the sweep's light is passing: the screen or plate brightens with it.
    readonly property real lit: Theme.conduit ? Surge.near(place) : 0

    function locate() {
        const at = mapToItem(null, 0, 0);
        where = at.x * 0.731 + at.y;
        const mid = mapToItem(null, width / 2, height / 2);
        place = Surge.place(mid.x + (QsWindow.window?.screen?.x ?? 0), mid.y);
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

    onHeightChanged: Qt.callLater(locate)
    Component.onCompleted: Qt.callLater(locate)

    readonly property int hang: 20   // gap between the spine and a bare screen, bridged by its flex ducts
    readonly property color tone: hoverable && mouse.containsMouse ? Theme.role("hover") : fill

    default property alias content: contentItem.data

    signal clicked()
    signal rightClicked()
    signal middleClicked()
    signal wheel(int delta)

    function inheritedMirrored() {
        for (let item = parent; item; item = item.parent) {
            if (item.frameMirrored !== undefined) {
                return item.frameMirrored;
            }
        }
        return false;
    }

    implicitWidth: labelText.implicitWidth + 2 * padding + (capLeft || capRight ? height / 2 : 0)
    implicitHeight: labelText.implicitHeight + padding
    visible: available
    color: Theme.conduit ? "transparent" : tone
    topLeftRadius: capLeft ? height / 2 : 0
    bottomLeftRadius: capLeft ? height / 2 : 0
    topRightRadius: capRight ? height / 2 : 0
    bottomRightRadius: capRight ? height / 2 : 0

    Conduit {
        visible: root.pipeRun
        anchors.fill: parent
        tone: root.tone
        flip: root.parent?.conduitFlip === true
    }

    // The spine runs one grout past the block so neighbouring screens' spines join up.
    Conduit {
        visible: root.bareScreen && root.height > 2
        x: root.mirrored ? parent.width - width : 0
        width: root.spine
        height: parent.height + Theme.geometry("g")
        vertical: true
        flip: root.mirrored
        tone: Theme.role("frame_primary")
    }

    Rectangle {
        id: panel

        rotation: root.tilt
        // A tilted item is drawn to a texture and rotated as one smooth piece, edges included.
        antialiasing: true
        layer.enabled: root.tilt !== 0
        layer.smooth: true
        layer.sourceRect: Qt.rect(-2, -2, width + 4, height + 4)   // a clear rim, so the edge itself is filtered
        visible: root.bareScreen && root.height > 2 && width > 8
        x: root.mirrored ? 0 : root.spine + root.hang
        width: parent.width - root.spine - root.hang
        height: parent.height
        readonly property real glow: 0.1 + 0.15 * root.lit + 0.6 * root.flare
        // A browned-out screen is nearly dark, outline and all.
        opacity: root.brownedOut ? 0.22 + 0.78 * root.picture : 1
        color: Qt.rgba(root.tone.r * glow, root.tone.g * glow, root.tone.b * glow, 1)
        border.width: Theme.geometry("border")
        border.color: Qt.lighter(root.tone, 1 + 0.6 * root.lit)
        clip: true

        // Scanlines, painted once per size, and a faint band rolling down the tube.
        Canvas {
            anchors.fill: parent
            anchors.margins: parent.border.width
            onPaint: {
                const ctx = getContext("2d");
                ctx.clearRect(0, 0, width, height);
                ctx.fillStyle = Qt.rgba(0, 0, 0, 0.28);
                for (let y = 0; y < height; y += 3) {
                    ctx.fillRect(0, y, width, 1);
                }
            }
        }

        Rectangle {
            id: sweep

            readonly property real seed: (root.y * 0.37 + root.height * 0.011) % 1

            // It rolls down the tube at a fixed speed, read off the shared clock: about 5 px a
            // step. After leaving the bottom it stays away for a stretch.
            readonly property real speed: 46 + 8 * seed            // px per second
            readonly property real lap: panel.height + height + 260 + 400 * seed

            width: parent.width
            height: 34
            y: -height + (Surge.beat * speed + seed * 900) % lap
            visible: y < panel.height
            gradient: Gradient {
                GradientStop { position: 0; color: Qt.alpha(root.tone, 0) }
                // It flares when the outer sweep's light is on this screen at the same moment.
                GradientStop { position: 0.8; color: Qt.alpha(root.tone, 0.09 + 0.14 * root.lit) }
                GradientStop { position: 1; color: Qt.alpha(root.tone, 0) }
            }
        }
    }

    // Flex ducts from the spine's large duct to the screen. Every screen has one sound duct; a
    // screen tall enough for a second may get a sound one, none, or a failed one: a stub left on
    // the spine and the torn length hanging from the screen, both open and lit.
    Repeater {
        // One duct for a small screen, then one more for roughly every 100 px of height.
        model: panel.visible && root.height > 34 ? Math.min(7, 1 + Math.floor(root.height / 100)) : 0

        Item {
            id: link

            required property int index
            readonly property real seed: (root.y * 0.37 + root.height * 0.011 + index * 0.61) % 1
            readonly property int count: Math.min(7, 1 + Math.floor(root.height / 100))
            readonly property real from: Math.round(root.spine * 0.6)      // the large duct's inner edge
            readonly property int bore: 9 + Math.round(4 * seed)
            // The first duct is always sound; the second is sound, torn, or absent.
            readonly property string state: index === 0 || seed < 0.35 ? "sound" : seed < 0.8 ? "torn" : "absent"

            // A torn duct hangs from the screen, leaving its stub on the spine, or the other way round.
            readonly property bool fromSpine: state === "torn" && (seed * 13.7 + root.y * 0.071) % 1 < 0.5

            // Laid out with the spine on the left and the hose hanging from the screen; a mirrored
            // block flips the span, and so does a hose that hangs from the spine.
            // A tilted screen's edge is nearer the spine at one end and farther at the other, so
            // each duct is as long as the gap is at its own height.
            readonly property real lean: (root.mirrored ? 1 : -1) * (y + bore / 2 - root.height / 2) * Math.sin(root.tilt * Math.PI / 180)

            x: root.mirrored ? panel.width - lean : from
            // Spread down the screen, each nudged off its even spacing.
            y: Math.round(root.height * (index + 0.25 + 0.4 * ((seed * 5.3 + index * 0.37) % 1)) / link.count)
            width: root.spine - from + root.hang + lean
            height: bore
            transform: Scale {
                origin.x: link.width / 2
                xScale: root.mirrored !== link.fromSpine ? -1 : 1
            }

            FlexDuct {
                visible: link.state === "sound"
                anchors.fill: parent
                tone: root.tone
                phase: link.seed
            }

            FlexDuct {       // what is left on the spine
                visible: link.state === "torn"
                width: Math.round(parent.width * 0.3)
                height: parent.height
                openEnd: true
                tone: Surge.light
                phase: link.seed
            }

            // The torn length: it leaves the screen level, then sags under its own weight and
            // hangs, its open tip swinging a little.
            Item {
                id: torn

                readonly property real vary: (link.seed * 7.31 + root.y * 0.113) % 1   // independent of the torn/sound pick
                readonly property real drop: 14 + 62 * vary
                readonly property real startX: link.width
                readonly property real startY: link.bore / 2
                readonly property real tipX: link.width * (0.22 + 0.3 * vary + 0.04 * Surge.swing(7 + 5 * link.seed, link.seed))
                readonly property real tipY: startY + drop

                visible: link.state === "torn"

                Shape {
                    preferredRendererType: Shape.CurveRenderer

                    // Body, lit side, then the ribs as a dashed stroke over both.
                    ShapePath {
                        fillColor: "transparent"
                        strokeColor: Qt.darker(Theme.metal, 2.2)
                        strokeWidth: link.bore * 1
                        strokeStyle: ShapePath.SolidLine
                        dashPattern: [2 / link.bore, 2.4 / link.bore]
                        capStyle: ShapePath.FlatCap
                        startX: torn.startX
                        startY: torn.startY

                        PathCubic {
                            control1X: torn.startX - link.width * 0.75
                            control1Y: torn.startY
                            control2X: torn.tipX
                            control2Y: torn.startY + torn.drop * 0.35
                            x: torn.tipX
                            y: torn.tipY
                        }
                    }

                    ShapePath {
                        fillColor: "transparent"
                        strokeColor: Qt.lighter(Theme.metal, 1.5)
                        strokeWidth: link.bore * 0.45
                        strokeStyle: ShapePath.SolidLine
                        dashPattern: [2 / link.bore, 2.4 / link.bore]
                        capStyle: ShapePath.FlatCap
                        startX: torn.startX
                        startY: torn.startY

                        PathCubic {
                            control1X: torn.startX - link.width * 0.75
                            control1Y: torn.startY
                            control2X: torn.tipX
                            control2Y: torn.startY + torn.drop * 0.35
                            x: torn.tipX
                            y: torn.tipY
                        }
                    }

                    ShapePath {
                        fillColor: "transparent"
                        strokeColor: Qt.rgba(0, 0, 0, 0.55)
                        strokeWidth: link.bore * 1
                        strokeStyle: ShapePath.DashLine
                        dashPattern: [2 / link.bore, 2.4 / link.bore]
                        capStyle: ShapePath.FlatCap
                        startX: torn.startX
                        startY: torn.startY

                        PathCubic {
                            control1X: torn.startX - link.width * 0.75
                            control1Y: torn.startY
                            control2X: torn.tipX
                            control2Y: torn.startY + torn.drop * 0.35
                            x: torn.tipX
                            y: torn.tipY
                        }
                    }
                }

                Rectangle {      // the fitting still on the screen
                    x: torn.startX - 3
                    y: -2
                    width: 3
                    height: link.bore + 4
                    color: Qt.lighter(Theme.metal, 1.5)
                    border.width: 1
                    border.color: Qt.darker(Theme.metal, 2.2)
                }

                ConduitMouth {
                    x: torn.tipX
                    y: torn.tipY + 1
                    bore: link.bore
                    vertical: true
                    tone: Surge.light
                    phase: 1 - link.seed
                }
            }
        }
    }

    // Picard-style stripe on the outer edge of a plain block taller than a bar; off when the token is 0.
    Rectangle {
        id: stripeEdge

        readonly property int stripe: Theme.geometry("stripe")

        visible: stripe > 0 && !root.capLeft && !root.capRight && root.height > Theme.geometry("h")
        x: root.mirrored ? parent.width - width : 0
        width: stripe + Theme.geometry("border")
        height: parent.height
        color: Theme.role("bg")

        Rectangle {
            x: root.mirrored ? parent.width - width : 0
            width: parent.stripe
            height: parent.height
            color: Qt.darker(root.color, 1.5)
        }
    }

    MouseArea {
        id: mouse

        anchors.fill: parent
        hoverEnabled: root.hoverable
        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
        onClicked: event => {
            if (event.button === Qt.RightButton) {
                root.rightClicked();
            } else if (event.button === Qt.MiddleButton) {
                root.middleClicked();
            } else if (!root.brownsOut) {
                root.clicked();
            } else if (root.brownedOut) {
                return;                         // dead until it comes back
            } else if (!root.spared && Math.random() < root.brownoutOdds) {
                brownout.start();               // it tried, and the power sagged
            } else {
                root.spared = false;
                root.clicked();
            }
        }
        onWheel: event => root.wheel(event.angleDelta.y)
    }

    Rectangle {
        visible: root.pipeRun && root.label.length > 0
        x: labelText.x - root.padding
        y: 1
        width: labelText.width + 2 * root.padding
        height: parent.height - 2
        color: Qt.rgba(root.tone.r * 0.22 * root.lit, root.tone.g * 0.22 * root.lit, root.tone.b * 0.22 * root.lit, 1)
        border.width: 1
        border.color: Qt.lighter(root.tone, 1 + 0.8 * root.lit)
    }

    Text {
        id: labelText

        anchors {
            left: root.mirrored ? parent.left : undefined
            right: root.mirrored ? undefined : parent.right
            bottom: root.centerLabel ? undefined : parent.bottom
            verticalCenter: root.centerLabel ? parent.verticalCenter : undefined
            leftMargin: root.padding + (root.capLeft ? root.height / 2 : 0)
            rightMargin: root.padding + (root.capRight ? root.height / 2 : 0)
        }
        text: Theme.relabel(root.label)
        opacity: root.picture
        // A knocked screen's title turns with it, about the screen's centre. Like the screen it is
        // drawn to a texture first: hinted glyphs rotated one by one come out uneven.
        antialiasing: true
        layer.enabled: root.tilt !== 0
        layer.smooth: true
        layer.sourceRect: Qt.rect(-2, -2, width + 4, height + 4)
        transform: Rotation {
            origin.x: panel.x + panel.width / 2 - labelText.x
            origin.y: panel.y + panel.height / 2 - labelText.y
            angle: root.tilt
        }
        color: Theme.conduit ? Qt.lighter(root.tone, 1.3 + 0.7 * root.lit) : Theme.role("text_on_color")
        font.family: Theme.displayFamily
        font.pixelSize: root.labelSize
        font.capitalization: Font.AllUppercase
        // Crisp labels: hinted native glyphs (distance-field text is soft at this size), and a
        // whole-pixel height so bottom anchoring never lands on a half pixel.
        renderType: Text.NativeRendering
        font.hintingPreference: Font.PreferFullHinting
        height: Math.ceil(implicitHeight)
    }

    // About one bare screen in four is cracked: a fracture runs in from one corner, with a small
    // dead patch in the corner itself, drawn over whatever the screen shows.
    Shape {
        id: crack

        readonly property real mix: Math.sin(root.where * 12.9898 + root.height * 4.1414) * 43758.5453
        readonly property real pick: mix - Math.floor(mix)
        readonly property bool fromRight: pick * 10 % 1 < 0.5        // which top corner it starts from
        readonly property real pw: panel.width
        readonly property real ph: panel.height
        readonly property real reach: Math.min(pw * 0.55, 30 + 70 * (pick * 37 % 1))
        readonly property real fall: Math.min(ph * 0.8, 18 + 60 * (pick * 53 % 1))
        // Mirror x for a crack from the right corner.
        function px(d) { return fromRight ? pw - d : d; }

        visible: panel.visible && root.height > 44 && (pick < 0.3 || root.cracked)
        x: panel.x
        y: panel.y
        width: pw
        height: ph
        rotation: root.tilt
        z: 4
        preferredRendererType: Shape.CurveRenderer

        ShapePath {      // the dead corner, border included: unlit, its edge only faintly there
            strokeWidth: 1
            strokeColor: Qt.alpha(root.tone, 0.2)
            fillColor: Qt.rgba(0.01, 0.02, 0.01, 1)
            startX: crack.px(0)
            startY: 0

            PathLine { x: crack.px(crack.reach * 0.5); y: 0 }
            PathLine { x: crack.px(crack.reach * 0.32); y: crack.fall * 0.2 }
            PathLine { x: crack.px(crack.reach * 0.18); y: crack.fall * 0.16 }
            PathLine { x: crack.px(0); y: crack.fall * 0.42 }
            PathLine { x: crack.px(0); y: 0 }
        }

        ShapePath {      // the main fracture, corner patch to the far end
            fillColor: "transparent"
            strokeColor: Qt.alpha(Qt.lighter(root.tone, 1.4), 0.75)
            strokeWidth: 1
            startX: crack.px(crack.reach * 0.5)
            startY: 0

            PathLine { x: crack.px(crack.reach * 0.32); y: crack.fall * 0.2 }
            PathLine { x: crack.px(crack.reach * 0.52); y: crack.fall * 0.38 }
            PathLine { x: crack.px(crack.reach * 0.44); y: crack.fall * 0.6 }
            PathLine { x: crack.px(crack.reach * 0.78); y: crack.fall * 0.8 }
            PathLine { x: crack.px(crack.reach); y: crack.fall }
            PathMove { x: crack.px(crack.reach * 0.32); y: crack.fall * 0.2 }
            PathLine { x: crack.px(crack.reach * 0.18); y: crack.fall * 0.16 }
            PathLine { x: crack.px(0); y: crack.fall * 0.42 }
        }

        ShapePath {      // finer branches
            fillColor: "transparent"
            strokeColor: Qt.alpha(Qt.lighter(root.tone, 1.2), 0.4)
            strokeWidth: 1
            startX: crack.px(crack.reach * 0.52)
            startY: crack.fall * 0.38

            PathLine { x: crack.px(crack.reach * 0.82); y: crack.fall * 0.3 }
            PathLine { x: crack.px(crack.reach * 0.96); y: crack.fall * 0.42 }
            PathMove { x: crack.px(crack.reach * 0.44); y: crack.fall * 0.6 }
            PathLine { x: crack.px(crack.reach * 0.2); y: crack.fall * 0.74 }
        }
    }

    // Any bare screen may stutter: every several seconds each one rolls, and now and then its
    // picture drops and recovers. About one in seven is failing and stutters often; the rest do it
    // rarely. Stress raises everyone's odds. Whatever is drawn over a screen from outside (the
    // readout lists) follows `picture` to stutter with it.
    property real picture: 1
    property bool flickers: bareScreen       // a plate that is really a small screen can opt in
    readonly property real fault: (root.y * 0.2917 + root.height * 0.0173) % 1
    readonly property bool failing: fault < 0.15
    readonly property real odds: (failing ? 0.4 : 0.03) + 0.35 * Surge.stress

    Timer {
        interval: 7000 + 5000 * root.fault
        running: root.flickers && root.visible && root.height > 2 && Fx.drift
        repeat: true
        onTriggered: {
            if (!stutter.running && !root.brownedOut && Math.random() < root.odds) {
                stutter.start();
            }
        }
    }

    // A click on a bare screen that does something will, about one time in fifteen, brown it out
    // instead: a flash, then nothing for a few seconds, then it struggles back. The click is
    // swallowed; the next one after it recovers always goes through.
    readonly property bool brownsOut: bareScreen && hoverable
    readonly property real brownoutOdds: 1 / 15
    property bool brownedOut: false
    property bool spared: false
    property real flare: 0

    SequentialAnimation {
        id: brownout

        ScriptAction { script: { stutter.stop(); root.brownedOut = true; } }
        NumberAnimation { target: root; property: "flare"; to: 1; duration: 60 }
        ParallelAnimation {
            NumberAnimation { target: root; property: "flare"; to: 0; duration: 140 }
            NumberAnimation { target: root; property: "picture"; to: 0; duration: 140 }
        }
        PauseAnimation { duration: 3200 }
        NumberAnimation { target: root; property: "picture"; to: 0.5; duration: 60 }
        NumberAnimation { target: root; property: "picture"; to: 0.08; duration: 50 }
        PauseAnimation { duration: 260 }
        NumberAnimation { target: root; property: "picture"; to: 0.7; duration: 80 }
        NumberAnimation { target: root; property: "picture"; to: 0.3; duration: 60 }
        NumberAnimation { target: root; property: "picture"; to: 1; duration: 220 }
        ScriptAction { script: { root.brownedOut = false; root.spared = true; } }
    }

    SequentialAnimation {
        id: stutter

        NumberAnimation { target: root; property: "picture"; to: 0.25; duration: 40 }
        NumberAnimation { target: root; property: "picture"; to: 0.9; duration: 60 }
        PauseAnimation { duration: 90 }
        NumberAnimation { target: root; property: "picture"; to: 0.1; duration: 30 }
        PauseAnimation { duration: 70 }
        NumberAnimation { target: root; property: "picture"; to: 0.7; duration: 50 }
        NumberAnimation { target: root; property: "picture"; to: 0.35; duration: 40 }
        NumberAnimation { target: root; property: "picture"; to: 1; duration: 120 }
    }

    Item {
        id: contentItem

        rotation: root.tilt
        // A tilted item is drawn to a texture and rotated as one smooth piece, edges included.
        antialiasing: true
        layer.enabled: root.tilt !== 0
        layer.smooth: true
        layer.sourceRect: Qt.rect(-2, -2, width + 4, height + 4)   // a clear rim, so the edge itself is filtered
        opacity: root.picture

        readonly property int inset: root.bareScreen ? root.spine + root.hang : stripeEdge.visible ? stripeEdge.width : 0

        anchors {
            fill: parent
            leftMargin: root.mirrored ? 0 : inset
            rightMargin: root.mirrored ? inset : 0
        }
    }
}
