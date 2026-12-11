import QtQuick
import Quickshell
import Quickshell.Widgets
import "../Frame"
import ".."
import "Windows.js" as Windows

// The open windows (WindowList), one icon each, wrapped onto as many lines as they need; a click
// on an icon goes to its window. The icon is the application's own, from its desktop entry, redrawn
// in the block's ink as the tray's are; an application without one gets a mark with its first
// letter. The active window's icon is underlined. The label names the active window's application,
// or, while the pointer is over an icon, that window's title, cut to the width.
// `windows.scope` "screen" shows only the windows showing on this block's screen: sway counts a
// window on a workspace that is not showing as on no screen, so it is left out. `windows.group` true
// gives the windows of one application one icon, with their count, and a click goes to each in
// turn. The rules are Windows.js's. Shown only while there is a window to show.
Block {
    id: root

    readonly property string scope: Windows.scope(Theme.lookup("windows", "scope", "all"))
    readonly property bool grouped: Theme.lookup("windows", "group", false) === true
    readonly property string screenName: QsWindow.window?.screen?.name ?? ""
    readonly property var toplevels: WindowList.toplevels
    readonly property var icons: Windows.arrange(toplevels.map(t => ({
        "appId": t.appId,
        "screens": Array.prototype.map.call(t.screens, s => s.name)
    })), scope, screenName, grouped)
    readonly property var active: icons.reduce((found, icon) => found ?? icon.members.map(p => toplevels[p]).find(t => t?.activated) ?? null, null)
    property Item hovered: null          // the icon under the pointer
    readonly property string caption: Windows.caption(
        hovered ? { "title": hovered.target?.title ?? "", "name": appName(hovered.modelData.appId) } : null,
        active ? appName(active.appId) : "",
        "Windows")
    readonly property int iconSize: 24
    readonly property int markHeight: 3
    readonly property int spacing: Math.round(padding / 2)
    readonly property color ink: Theme.blockInk
    property int entriesRevision: 0     // counts changes to the desktop entries, which lookups follow

    // The desktop entry of an app id, as the launcher would find it, or null.
    function entryFor(appId) {
        return entriesRevision >= 0 && appId !== "" ? DesktopEntries.heuristicLookup(appId) : null;
    }

    function appName(appId) {
        return Windows.appName(appId, entryFor(appId)?.name ?? "");
    }

    // An icon name or an absolute path as an IconImage source; "" when the theme has no such icon.
    function iconSource(name) {
        if (name.startsWith("/")) {
            return "file://" + name;
        }
        return name !== "" ? Quickshell.iconPath(name, true) : "";
    }

    label: captionMetrics.elidedText
    available: icons.length > 0
    quiet: !available
    implicitHeight: flow.implicitHeight + labelHeight + 2 * padding

    Connections {
        target: DesktopEntries.applications

        function onValuesChanged() {
            root.entriesRevision++;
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

            x: root.padding
            y: root.padding
            width: parent.width - 2 * root.padding
            spacing: root.spacing

            Repeater {
                model: root.icons

                delegate: MouseArea {
                    id: icon

                    required property var modelData
                    readonly property var windows: modelData.members.map(p => root.toplevels[p]).filter(t => t)
                    readonly property bool active: windows.some(t => t.activated)
                    readonly property var target: windows[Windows.pick(windows.map(t => t.activated))] ?? null
                    readonly property string source: {
                        const entry = root.entryFor(modelData.appId);
                        return root.iconSource(entry?.icon ?? "") || root.iconSource(modelData.appId);
                    }

                    width: root.iconSize
                    height: root.iconSize + root.markHeight + root.spacing
                    hoverEnabled: true
                    onContainsMouseChanged: {
                        if (containsMouse) {
                            root.hovered = icon;
                        } else if (root.hovered === icon) {
                            root.hovered = null;
                        }
                    }
                    onClicked: target?.activate()

                    // Tinted, the icon is cached in a layer of its own, so the shader runs only
                    // when the icon or the ink changes.
                    Item {
                        width: root.iconSize
                        height: root.iconSize
                        visible: icon.source !== ""
                        layer.enabled: true

                        IconImage {
                            anchors.fill: parent
                            source: icon.source
                            layer.enabled: true
                            layer.effect: ShaderEffect {
                                property color ink: root.ink
                                property real fade: 0.35

                                fragmentShader: Qt.resolvedUrl("../shaders/ink.frag.qsb")
                            }
                        }
                    }

                    Rectangle {
                        visible: icon.source === ""
                        width: root.iconSize
                        height: root.iconSize
                        radius: 4
                        color: "transparent"
                        border.width: 2
                        border.color: root.ink

                        Text {
                            anchors.centerIn: parent
                            text: Windows.initial(root.appName(icon.modelData.appId))
                            textFormat: Text.PlainText
                            color: root.ink
                            font.family: Theme.displayFamily
                            font.hintingPreference: Font.PreferFullHinting
                            font.pixelSize: 16
                        }
                    }

                    // How many windows share the icon.
                    Rectangle {
                        readonly property int count: icon.windows.length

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
    }
}
