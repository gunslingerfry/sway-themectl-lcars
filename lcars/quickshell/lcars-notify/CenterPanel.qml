import Quickshell
import QtQuick

// The notification centre: header with DND and CLEAR ALL, then every tracked notification grouped by app.
Rectangle {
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
    color: Theme.color("black")
    radius: faceRadius
    border.width: Theme.geometry("border")
    border.color: Theme.color("orange")
    focus: true
    Keys.onEscapePressed: root.closeRequested()

    Rectangle {
        id: bracket

        anchors {
            left: parent.left
            top: parent.top
            bottom: parent.bottom
            margins: root.border.width
        }
        width: root.bracketWidth
        color: Theme.color("orange")
        topLeftRadius: root.faceRadius - root.border.width
        bottomLeftRadius: topLeftRadius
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

        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: "Notifications " + root.server.entries.length
            color: Theme.color("almond")
            font.family: Theme.displayFamily
            font.hintingPreference: Font.PreferFullHinting
            font.pixelSize: root.titleSize
            font.capitalization: Font.AllUppercase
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
                onClicked: root.server.toggleDnd()
            }

            Pill {
                text: "Clear all"
                fill: Theme.color("lilac")
                onClicked: root.server.dismissAll()
            }
        }
    }

    Text {
        id: allClear

        anchors {
            horizontalCenter: list.horizontalCenter
            top: header.bottom
            topMargin: root.margin
        }
        visible: root.server.entries.length === 0
        text: "All clear"
        color: Theme.role("text_label")
        font.family: Theme.displayFamily
        font.hintingPreference: Font.PreferFullHinting
        font.pixelSize: root.titleSize
        font.capitalization: Font.AllUppercase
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
