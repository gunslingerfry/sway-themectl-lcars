import QtQuick
import Quickshell
import "Hair"

// Hairline theme: one notification as a panel, as the frame draws a sidebar block: the ground
// colour at 92% with an outline and corner brackets in the urgency's colour, the sender's name as a
// label in the label face, the summary in the display face, the body in the body face, any
// progress as a tick bar, and the actions as small outlined boxes. Down the left, where the base
// draws its bracket, runs a ticked rail (left out in the centre, which has its own); a critical
// notification hatches that strip in the urgent colour, pulsing as the base's bracket does. Hover
// brightens the outline and washes the panel.
// Keeps the members of lcars-notify/Card.qml and its layout: the same margins, icon, columns, and
// clicks (left activates, right dismisses); `faceRadius` is kept and the corners stay square.
Item {
    id: root

    required property var entry
    property bool inCenter: false
    readonly property alias hovered: hover.hovered
    // Three tiers from the spec's urgency: critical in the urgent colour, normal, and low.
    readonly property color accent: entry.critical ? Theme.role("urgent") : entry.low ? Theme.color("lilac") : Theme.color("orange")
    readonly property int bracketWidth: 18
    readonly property int iconSize: 48
    readonly property int margin: 2 * Theme.geometry("g")
    readonly property int faceRadius: 2 * Theme.geometry("radius")
    readonly property int summarySize: Theme.font("size_label")
    readonly property int bodySize: 16
    // The card's picture: the notification's own image, else its sender's icon.
    readonly property string iconSource: installed(entry.image) || appIconSource()
    readonly property var visibleActions: entry.actions.filter(a => a.identifier !== "default")

    implicitHeight: face.implicitHeight

    // `source`, or "" when it names an icon that no installed icon theme has. Quickshell hands
    // an image given by icon name over as image://icon/<name> without looking, and draws a
    // magenta stand-in for one that is not there.
    function installed(source) {
        const themed = "image://icon/";
        return source.startsWith(themed) ? Quickshell.iconPath(source.slice(themed.length), true) : source;
    }

    function appIconSource() {
        if (!entry.appIcon) {
            return "";
        }
        return entry.appIcon.startsWith("/") ? entry.appIcon : Quickshell.iconPath(entry.appIcon, true);
    }

    // Enter animation: slide in from the right edge while fading up.
    property real enter: 0

    NumberAnimation on enter {
        from: 1
        to: 0
        duration: 150
        easing.type: Easing.OutCubic
    }

    Panel {
        id: face

        width: parent.width
        implicitHeight: Math.max(column.implicitHeight, root.iconSize) + 2 * root.margin
        x: root.enter * root.margin * 2
        opacity: 1 - root.enter
        tone: root.accent
        lit: hover.hovered

        Item {
            id: strip

            anchors {
                left: parent.left
                top: parent.top
                bottom: parent.bottom
                margins: face.border.width
            }
            width: root.bracketWidth

            Rail {
                visible: !root.entry.critical && !root.inCenter    // the centre's own rail serves its cards
                anchors.fill: parent
                tone: root.accent
            }

            Hatch {
                visible: root.entry.critical
                anchors.fill: parent
                tone: root.accent
                strength: 0.6

                SequentialAnimation on opacity {
                    running: root.entry.critical && root.visible
                    loops: Animation.Infinite
                    NumberAnimation {
                        to: 0.3
                        duration: 500
                        easing.type: Easing.InOutSine
                    }
                    NumberAnimation {
                        to: 1
                        duration: 500
                        easing.type: Easing.InOutSine
                    }
                }
            }

            // The strip's inner edge: a hairline that closes the hatching off from the text.
            Rectangle {
                visible: root.entry.critical
                x: parent.width - width
                width: 1
                height: parent.height
                color: Qt.alpha(root.accent, Theme.lookup("hairline", "outline", 0.6))
            }
        }

        HoverHandler {
            id: hover
        }

        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            onClicked: event => {
                if (event.button === Qt.RightButton) {
                    root.entry.dismiss();
                } else {
                    root.entry.activate();
                }
            }
        }

        Image {
            id: icon

            anchors {
                top: parent.top
                right: parent.right
                margins: root.margin
            }
            width: root.iconSize
            height: root.iconSize
            visible: root.iconSource !== ""
            source: root.iconSource
            sourceSize: Qt.size(2 * root.iconSize, 2 * root.iconSize)
            fillMode: Image.PreserveAspectFit
            asynchronous: true
        }

        Column {
            id: column

            anchors {
                left: strip.right
                right: icon.visible ? icon.left : parent.right
                top: parent.top
                margins: root.margin
            }
            spacing: Theme.geometry("g")

            Label {
                width: parent.width
                visible: text !== "" && !root.inCenter
                text: root.entry.appName
                color: root.accent
                elide: Text.ElideRight
            }

            Text {
                width: parent.width
                visible: text !== ""
                text: root.entry.summary
                textFormat: Text.PlainText      // the sender's words, shown as written
                color: Theme.color("almond")
                font.family: Theme.displayFamily
                font.hintingPreference: Font.PreferFullHinting
                font.pixelSize: root.summarySize
                font.capitalization: Font.AllUppercase
                wrapMode: Text.WordWrap
                maximumLineCount: 2
                elide: Text.ElideRight
            }

            Text {
                width: parent.width
                visible: text !== ""
                text: root.entry.body
                textFormat: Text.StyledText
                color: Theme.role("text_body")
                linkColor: Theme.role("link")
                font.family: Theme.font("body")
                font.hintingPreference: Font.PreferFullHinting
                font.pixelSize: root.bodySize
                wrapMode: Text.WordWrap
                maximumLineCount: 4
                elide: Text.ElideRight
                // A sender chooses the address: only web links are opened.
                onLinkActivated: link => {
                    if (/^https?:\/\//i.test(link)) {
                        Qt.openUrlExternally(link);
                    }
                }
            }

            Meter {
                width: parent.width
                visible: root.entry.progress >= 0
                fraction: root.entry.progress / 100
                fill: root.accent
            }

            ReplyField {
                width: parent.width
                visible: root.inCenter && root.entry.hasInlineReply
                placeholder: root.entry.replyPlaceholder
                onSubmitted: text => {
                    if (root.entry.source && text !== "") {
                        root.entry.source.sendInlineReply(text);
                    }
                }
            }

            Flow {
                width: parent.width
                spacing: Theme.geometry("g")
                visible: root.visibleActions.length > 0 || root.inCenter

                Repeater {
                    model: root.visibleActions

                    Pill {
                        required property var modelData

                        text: modelData.text
                        fill: Theme.color("lilac")
                        onClicked: root.entry.invoke(modelData.identifier)
                    }
                }

                Pill {
                    visible: root.inCenter
                    text: "Clear"
                    fill: Theme.color("violet")
                    onClicked: root.entry.dismiss()
                }
            }
        }
    }
}
