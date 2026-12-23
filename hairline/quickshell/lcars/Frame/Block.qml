import QtQuick
import Quickshell
import ".."

// Hairline theme: a frame block drawn in lines on the ground colour; `fill` is the colour of its
// lines and label. A block taller than a bar is a panel: a 1 px outline at `hairline.outline`
// opacity with a bright 2 px bracket at each corner. One no taller than a bar is a bar piece: dim hairlines along its top
// and bottom and a bright tick at each end; capLeft/capRight close that end with a full-height
// stroke. Hover brightens the outline and washes the panel; an urgent block is hatched. A `raised`
// bar piece, which opens into something as a strip's closed block does, is a chip: a wash of its
// colour, bright strokes all round, and a heavier, larger label, so that it is not taken for a
// piece of the frame.
// Keeps every member of lcars/Frame/Block.qml. The conduit members (pipeRun, bareScreen, spine,
// hang, tilt, cracked, where, place, lit, picture, flickers, fault, failing, odds, brownsOut,
// brownoutOdds, brownedOut, spared, flare) are inert here, with the base's defaults. Children land
// in the same content item with the same insets, and the label stays in the bottom outer corner.
Rectangle {
    id: root

    property color fill: Theme.role("frame_primary")
    property string label
    property int labelSize: Math.min(21, Math.round(Theme.geometry("h") * 0.75))   // the most it is drawn at; see `hair.labelPx`
    property bool capLeft: false
    property bool capRight: false
    property bool mirrored: inheritedMirrored()
    property bool hoverable: false
    property bool centerLabel: false   // vertically centred label for short blocks (buttons)
    // False while the block cannot show anything, such as without a program it needs: it is then
    // hidden, and a sidebar gives its place to the blocks after it.
    property bool available: true
    // True while the block has nothing worth showing now, such as no notifications waiting: an
    // entry marked "~" in a sidebar's layout then hides it. The block sets it; the base never does.
    property bool quiet: false
    property bool raised: false
    readonly property alias containsMouse: mouse.containsMouse
    readonly property real labelHeight: labelText.implicitHeight + hair.labelLift
    readonly property Item labelItem: labelText   // for content that lines up with the label
    readonly property int padding: Theme.geometry("g")
    readonly property bool pipeRun: Theme.conduit && height <= Theme.geometry("h") + 1
    readonly property bool bareScreen: Theme.conduit && !pipeRun
    readonly property int spine: bareScreen ? Theme.geometry("h") : 0
    property real tilt: 0
    property bool cracked: false
    property real where: 0
    property real place: 0
    readonly property real lit: Theme.conduit ? Surge.near(place) : 0

    function locate() {
        const at = mapToItem(null, 0, 0);
        where = at.x * 0.731 + at.y;
        const mid = mapToItem(null, width / 2, height / 2);
        place = Surge.place(mid.x + (QsWindow.window?.screen?.x ?? 0), mid.y);
    }

    readonly property int hang: 20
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

    property real picture: 1
    property bool flickers: bareScreen
    readonly property real fault: (root.y * 0.2917 + root.height * 0.0173) % 1
    readonly property bool failing: fault < 0.15
    readonly property real odds: (failing ? 0.4 : 0.03) + 0.35 * Surge.stress
    readonly property bool brownsOut: bareScreen && hoverable
    readonly property real brownoutOdds: 1 / 15
    property bool brownedOut: false
    property bool spared: false
    property real flare: 0

    QtObject {
        id: hair

        readonly property int line: Theme.lookup("hairline", "line", 1)
        readonly property int bracket: Theme.lookup("hairline", "bracket", 12)
        readonly property real outline: Theme.lookup("hairline", "outline", 0.6)
        readonly property bool chip: root.raised && !panel
        readonly property int labelPx: Math.min(root.labelSize, Theme.lookup("hairline", "label_size", 10) + (chip ? 2 : 0))
        readonly property string labelFont: Theme.lookup("hairline", "label_font", Theme.displayFamily)
        // A label too wide for its piece in the label face takes the narrower display face, and
        // on a bar piece is centred on it, padding or not.
        readonly property real room: root.width - 2 * root.padding - (root.capLeft ? root.height / 2 : 0) - (root.capRight ? root.height / 2 : 0)
        readonly property bool fits: root.label.length === 0 || labelProbe.implicitWidth <= room + 0.5
        readonly property bool centred: !fits && !panel
        readonly property bool panel: root.height > Theme.geometry("h") + 1
        readonly property bool hovered: root.hoverable && mouse.containsMouse
        readonly property bool alarm: Qt.colorEqual(root.fill, Theme.role("urgent"))
        readonly property int arm: Math.max(2, Math.min(bracket, Math.floor(root.width / 2), Math.floor(root.height / 2)))
        readonly property int tick: Math.max(2, Math.round(Theme.geometry("h") * 0.38))
        readonly property int labelLift: root.centerLabel ? 0 : Math.round(root.padding / 2)
        readonly property int stripe: Theme.geometry("stripe")
        readonly property bool striped: stripe > 0 && !root.capLeft && !root.capRight && root.height > Theme.geometry("h")
        // A label wider than its piece runs past these ends.
        readonly property bool overLeft: root.label.length > 0 && labelText.x < 2
        readonly property bool overRight: root.label.length > 0 && labelText.x + labelText.width > root.width - 2
    }

    implicitWidth: labelProbe.implicitWidth + 2 * padding + (capLeft || capRight ? height / 2 : 0)
    implicitHeight: labelHeight + padding
    visible: available
    color: hair.chip ? Qt.alpha(fill, hair.hovered ? 0.3 : 0.16) : hair.panel && hair.hovered ? Qt.alpha(fill, 0.08) : "transparent"
    border.width: hair.panel ? hair.line : 0
    border.color: Qt.alpha(tone, hair.hovered ? 1 : hair.outline)

    Hatch {
        visible: hair.alarm && root.width > 2 && root.height > 2
        anchors.fill: parent
        anchors.margins: hair.line
        tone: root.fill
    }

    // A bar piece: hairlines along its top and bottom edges, a tick or a cap at each end.
    Rectangle {
        visible: !hair.panel
        width: parent.width
        height: hair.line
        color: Qt.alpha(root.tone, hair.hovered || hair.chip ? 0.8 : 0.3)
    }

    Rectangle {
        visible: !hair.panel
        y: parent.height - height
        width: parent.width
        height: hair.line
        color: Qt.alpha(root.tone, hair.hovered || hair.chip ? 0.8 : 0.3)
    }

    Repeater {
        model: hair.panel ? 0 : 2

        Rectangle {
            required property int index
            readonly property bool capped: hair.chip || (index === 0 ? root.capLeft : root.capRight)

            visible: capped || !(index === 0 ? hair.overLeft : hair.overRight)     // no tick through the label
            x: index === 0 ? 0 : root.width - width
            y: capped ? 0 : Math.round((root.height - height) / 2)
            width: 2
            height: capped ? root.height : hair.tick
            color: root.tone
        }
    }

    // A panel: a bright bracket at each corner, over the dim outline.
    Repeater {
        model: hair.panel ? 4 : 0

        Item {
            required property int index
            readonly property bool atRight: index % 2 === 1
            readonly property bool atBottom: index > 1

            Rectangle {
                x: parent.atRight ? root.width - width : 0
                y: parent.atBottom ? root.height - height : 0
                width: hair.arm
                height: 2
                color: root.tone
            }

            Rectangle {
                x: parent.atRight ? root.width - width : 0
                y: parent.atBottom ? root.height - height : 0
                width: 2
                height: hair.arm
                color: root.tone
            }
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
            } else {
                root.clicked();
            }
        }
        onWheel: event => root.wheel(event.angleDelta.y)
    }

    // The label as the label face draws it, measured to tell whether it fits.
    Text {
        id: labelProbe

        visible: false
        text: labelText.text
        textFormat: Text.PlainText
        font.family: hair.labelFont
        font.pixelSize: hair.labelPx
        font.bold: hair.chip
        font.letterSpacing: 1.5
        font.capitalization: Font.AllUppercase
    }

    // Ground behind a label that still runs past its piece, so the neighbour's tick does not cross it.
    Rectangle {
        visible: hair.overLeft || hair.overRight
        x: labelText.x - 3
        y: labelText.y
        width: labelText.width + 6
        height: labelText.height
        color: Theme.role("bg")
    }

    Text {
        id: labelText

        // Placed by x rather than by anchors, which cannot switch between sides and centre cleanly.
        x: hair.centred ? Math.round((root.width - width) / 2)
            : root.mirrored ? root.padding + (root.capLeft ? root.height / 2 : 0)
            : Math.round(root.width - width - root.padding - (root.capRight ? root.height / 2 : 0))
        anchors {
            bottom: root.centerLabel ? undefined : parent.bottom
            verticalCenter: root.centerLabel ? parent.verticalCenter : undefined
            bottomMargin: hair.labelLift
        }
        text: Theme.relabel(root.label)
        textFormat: Text.PlainText      // a label may hold what a command printed: never markup
        opacity: root.picture
        color: root.tone
        font.family: hair.fits ? hair.labelFont : Theme.displayFamily
        font.pixelSize: hair.labelPx
        font.bold: hair.chip
        font.letterSpacing: hair.fits ? 1.5 : 0
        font.capitalization: Font.AllUppercase
        // Crisp labels: hinted native glyphs, and a whole-pixel height so bottom anchoring never
        // lands on a half pixel.
        renderType: Text.NativeRendering
        font.hintingPreference: Font.PreferFullHinting
        height: Math.ceil(implicitHeight)
    }

    Item {
        id: contentItem

        opacity: root.picture

        readonly property int inset: root.bareScreen ? root.spine + root.hang : hair.striped ? hair.stripe + Theme.geometry("border") : 0

        anchors {
            fill: parent
            leftMargin: root.mirrored ? 0 : inset
            rightMargin: root.mirrored ? inset : 0
        }
    }
}
