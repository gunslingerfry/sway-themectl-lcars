import Quickshell
import QtQuick
import "Hair"

// Hairline theme: the notification centre as a panel: the ground colour at 92% with an outline
// and corner brackets, a ticked rail down the left where the base draws its bracket, a header of
// the title in the label face with the count in the display face over a hairline ruled from a
// bright mark, the DND and CLEAR ALL boxes (DND solid while it is on), and every tracked
// notification grouped by app under a label and a CLEAR box.
// Keeps the members of lcars-notify/CenterPanel.qml (a Rectangle, as the base's root is), its
// implicit height, its keys, and the layout's margins; `faceRadius` is kept and the corners stay
// square.
Panel {
    id: root

    required property var server
    readonly property int bracketWidth: 18
    readonly property int margin: 2 * Theme.geometry("g")
    readonly property int faceRadius: 2 * Theme.geometry("radius")
    readonly property int titleSize: 28
    readonly property var apps: appNames(server.entries)

    signal closeRequested()

    function appNames(entries) {
        const seen = [];
        entries.forEach(e => {
            if (!seen.includes(e.appName)) {
                seen.push(e.appName);
            }
        });
        return seen;
    }

    // Empty state shows the "All clear" label in place of the list, so size to whichever is showing.
    implicitHeight: header.height + (allClear.visible ? allClear.implicitHeight : list.contentHeight) + 3 * margin
    tone: Theme.color("orange")
    focus: true
    Keys.onEscapePressed: root.closeRequested()

    Rail {
        id: bracket

        anchors {
            left: parent.left
            top: parent.top
            bottom: parent.bottom
            margins: root.border.width
        }
        width: root.bracketWidth
        tone: root.tone
    }

    Item {
        id: header

        anchors {
            left: bracket.right
            right: parent.right
            top: parent.top
            margins: root.margin
        }
        height: Theme.geometry("pill_h") - Theme.geometry("g")

        Row {
            anchors {
                left: parent.left
                verticalCenter: parent.verticalCenter
            }
            spacing: Theme.geometry("g") * 2

            Label {
                anchors.baseline: count.baseline
                text: "Notifications"
                color: Theme.role("text_body")
                font.pixelSize: Theme.lookup("hairline", "label_size", 10) + 4
                font.letterSpacing: 2.5
            }

            Text {
                id: count

                text: root.server.entries.length
                color: root.tone
                font.family: Theme.displayFamily
                font.hintingPreference: Font.PreferFullHinting
                font.pixelSize: root.titleSize
            }
        }

        Row {
            anchors {
                right: parent.right
                verticalCenter: parent.verticalCenter
            }
            spacing: Theme.geometry("g")

            Pill {
                text: "DND"
                fill: root.server.dnd ? Theme.role("warning") : Theme.color("violet")
                lit: root.server.dnd
                onClicked: root.server.toggleDnd()
            }

            Pill {
                text: "Clear all"
                fill: Theme.color("lilac")
                onClicked: root.server.dismissAll()
            }
        }

        // The rule under the header, from a bright mark at its left end.
        Rectangle {
            y: parent.height + Math.round(root.margin / 2)
            width: parent.width
            height: 1
            color: Qt.alpha(root.tone, Theme.lookup("hairline", "outline", 0.6))

            Rectangle {
                y: -1
                width: Theme.lookup("hairline", "bracket", 12)
                height: 2
                color: root.tone
            }
        }
    }

    Label {
        id: allClear

        anchors {
            horizontalCenter: list.horizontalCenter
            top: header.bottom
            topMargin: root.margin
        }
        visible: root.server.entries.length === 0
        text: "All clear"
        color: Theme.role("text_dim")
        font.pixelSize: Theme.lookup("hairline", "label_size", 10) + 4
        font.letterSpacing: 2.5
    }

    Flickable {
        id: list

        anchors {
            left: bracket.right
            right: parent.right
            top: header.bottom
            bottom: parent.bottom
            leftMargin: root.margin
            rightMargin: root.margin
            topMargin: root.margin
            bottomMargin: root.margin
        }
        clip: true
        contentWidth: width
        contentHeight: groups.implicitHeight
        boundsBehavior: Flickable.StopAtBounds

        Column {
            id: groups

            width: list.width
            spacing: root.margin

            Repeater {
                model: ScriptModel {
                    values: root.apps
                }

                Column {
                    id: group

                    required property string modelData
                    readonly property var items: root.server.entries.filter(e => e.appName === modelData)

                    width: groups.width
                    spacing: Theme.geometry("g")

                    Item {
                        width: parent.width
                        height: Theme.geometry("h")

                        Pill {
                            anchors.verticalCenter: parent.verticalCenter
                            text: (group.modelData || "Other") + " " + group.items.length
                            fill: Theme.role("text_label")
                            interactive: false
                        }

                        Pill {
                            anchors {
                                right: parent.right
                                verticalCenter: parent.verticalCenter
                            }
                            text: "Clear"
                            fill: Theme.color("violet")
                            onClicked: root.server.dismissApp(group.modelData)
                        }
                    }

                    Repeater {
                        model: ScriptModel {
                            values: group.items
                        }

                        Card {
                            required property var modelData

                            width: group.width
                            entry: modelData
                            inCenter: true
                        }
                    }
                }
            }
        }
    }
}
