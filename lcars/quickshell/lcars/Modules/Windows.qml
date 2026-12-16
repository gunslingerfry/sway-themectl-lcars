import QtQuick
import Quickshell
import "../Frame"
import "../Popups"
import ".."
import "Windows.js" as Windows

// The open windows (WindowList). Each is shown by a WindowIcon: its workspace's icon where the
// workspace has one, else its application's glyph, else the application's own icon, else a mark
// with its first letter.
// As "windows", one icon per window, wrapped onto as many lines as they need, the windows of each
// workspace together with a wider gap after them; the active window's icon is underlined, and a
// click on an icon goes to its window. As "windows:list", only the active window, its icon and its
// title, and a click opens the card (Popups/WindowsPopup) that lists them all.
// The label names the active window's application, or, while the pointer is over an icon, that
// window's title, cut to the width.
// `windows.scope` "screen" shows only the windows on this block's screen: on sway those of the
// workspaces on it, elsewhere those showing on it. `windows.group` true gives the windows of one
// application on one workspace one icon, with their count, and a click goes to each in turn. The
// rules are Windows.js's. Shown only while there is a window to show. On a strip, as "windows", its
// first line of icons (`lineItem`).
Block {
    id: root

    property string mode: ""             // the layout's argument: "list" for the active window and a card
    readonly property bool listed: mode === "list"
    readonly property var screen: QsWindow.window?.screen ?? null
    readonly property string scope: Windows.scope(Theme.lookup("windows", "scope", "all"))
    readonly property bool grouped: Theme.lookup("windows", "group", false) === true
    readonly property var windows: WindowList.windows
    readonly property var icons: Windows.arrange(windows, scope, screen?.name ?? "", grouped)
    // The icons by their keys: the strip's model is the keys, so that an icon that stays keeps its
    // item when the list is told anew (on every change of focus or of a title).
    readonly property var iconByKey: {
        const map = {};
        icons.forEach(icon => map[icon.key] = icon);
        return map;
    }
    readonly property var active: icons.reduce((found, icon) => found ?? icon.members.map(p => windows[p]).find(w => w?.focused) ?? null, null)
    property Item hovered: null          // the icon under the pointer
    readonly property Item lineItem: listed ? null : flow
    readonly property string caption: Windows.caption(
        hovered ? { "title": hovered.target?.title ?? "", "name": WindowList.appName(hovered.entry?.appId ?? "") } : null,
        active ? WindowList.appName(active.appId) : "",
        "Windows")
    readonly property int iconSize: 24
    readonly property int markHeight: 3
    readonly property int spacing: Math.round(padding / 2)
    readonly property int workspaceGap: 2 * spacing      // added after the last icon of a workspace
    readonly property color ink: Theme.blockInk

    label: captionMetrics.elidedText
    available: icons.length > 0
    quiet: !available
    hoverable: listed
    implicitHeight: (listed ? iconSize : flow.implicitHeight) + labelHeight + 2 * padding
    onClicked: {
        if (listed) {
            PopupState.toggle("windows");
        }
    }
    Component.onCompleted: {
        if (listed) {
            PopupState.register("windows", root);
        }
    }

    // The caption cut to the room the label has, measured at `labelSize` in the display face, the
    // most a label is drawn at. Not in the label's own font: a theme may choose that by whether the
    // label fits, which would make the two depend on each other.
    TextMetrics {
        id: captionMetrics

        font.family: Theme.displayFamily
        font.pixelSize: root.labelSize
        font.hintingPreference: Font.PreferFullHinting
        text: Theme.relabel(root.caption).toUpperCase()
        elide: Qt.ElideRight
        elideWidth: Math.max(0, area.width - 2 * root.padding)
    }

    // The content's own rectangle: the block less a stripe or a conduit's spine.
    Item {
        id: area

        anchors.fill: parent

        Flow {
            id: flow

            visible: !root.listed
            x: root.padding
            y: root.padding
            width: parent.width - 2 * root.padding
            spacing: root.spacing

            Repeater {
                model: ScriptModel {
                    values: root.listed ? [] : root.icons.map(icon => icon.key)
                }

                delegate: MouseArea {
                    id: icon

                    required property string modelData       // the icon's key
                    readonly property var entry: root.iconByKey[modelData] ?? null
                    readonly property var members: (entry?.members ?? []).map(p => root.windows[p]).filter(w => w)
                    readonly property bool active: members.some(w => w.focused)
                    readonly property var target: members[Windows.pick(members.map(w => w.focused))] ?? null

                    width: root.iconSize + (entry?.gapAfter ? root.workspaceGap : 0)
                    height: root.iconSize + root.markHeight + root.spacing
                    hoverEnabled: true
                    onContainsMouseChanged: {
                        if (containsMouse) {
                            root.hovered = icon;
                        } else if (root.hovered === icon) {
                            root.hovered = null;
                        }
                    }
                    onClicked: WindowList.goTo(target)

                    WindowIcon {
                        win: icon.members[0] ?? null
                        ink: root.ink
                        size: root.iconSize
                    }

                    // How many windows share the icon.
                    Rectangle {
                        readonly property int count: icon.members.length

                        visible: count > 1
                        x: root.iconSize - width + 3
                        y: root.iconSize - height + 3
                        width: Math.max(height, countText.implicitWidth + 4)
                        height: 13
                        radius: height / 2
                        color: root.ink

                        Text {
                            id: countText

                            anchors.centerIn: parent
                            text: parent.count
                            color: Theme.panels ? Theme.role("bg") : root.fill
                            font.family: Theme.displayFamily
                            font.hintingPreference: Font.PreferFullHinting
                            font.pixelSize: 11
                        }
                    }

                    // The active window's mark; faint under the pointer.
                    Rectangle {
                        visible: icon.active || icon.containsMouse
                        opacity: icon.active ? 1 : 0.4
                        y: root.iconSize + root.spacing
                        width: root.iconSize
                        height: root.markHeight
                        color: root.ink
                    }
                }
            }
        }

        // List mode: the active window's icon at the label's end of the line, its title beside it.
        Item {
            visible: root.listed
            x: root.padding
            y: root.padding
            width: parent.width - 2 * root.padding
            height: root.iconSize

            WindowIcon {
                id: current

                x: root.mirrored ? 0 : parent.width - width
                win: root.listed ? root.active : null
                ink: root.ink
                size: root.iconSize
            }

            Text {
                x: root.mirrored ? current.width + root.padding : 0
                width: parent.width - current.width - root.padding
                height: parent.height
                horizontalAlignment: root.mirrored ? Text.AlignLeft : Text.AlignRight
                verticalAlignment: Text.AlignVCenter
                // With no active window among those shown, how many are open.
                text: root.active ? root.active.title : root.icons.reduce((sum, icon) => sum + icon.members.length, 0) + " open"
                opacity: root.active ? 1 : 0.6
                textFormat: Text.PlainText
                color: root.ink
                elide: Text.ElideRight
                maximumLineCount: 1
                font.family: Theme.displayFamily
                font.hintingPreference: Font.PreferFullHinting
                font.pixelSize: 18
                font.capitalization: Font.AllUppercase
            }
        }
    }
}
