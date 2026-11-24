import QtQuick
import Quickshell
import Quickshell.Widgets
import Quickshell.Services.SystemTray
import "../Modules/TrayIcons.js" as TrayIcons
import ".."

// One status-notifier icon. Left activates, middle secondary-activates, right opens the item's menu.
// The icon's block stays clickable under an open menu, so a right click on another icon closes
// that menu and opens the other's, and any other click on the block closes it.
// A matching rule shows an LCARS badge, or the application's own icon; without one the icon is
// redrawn in `ink` (shaders/ink.frag), in the urgent colour while the item needs attention.
MouseArea {
    id: root

    required property var modelData
    property bool mirrored: false
    property Item host                  // the block this icon sits in, which its menu opens beside
    property var rules: []              // the user's own rules, tried before the built-in ones
    property color ink: Theme.blockInk
    readonly property int size: 24
    readonly property var rule: TrayIcons.ruleFor(modelData, rules)
    readonly property url badge: TrayIcons.badgeUrl(rule)
    readonly property bool tinted: rule === null
    readonly property int dotSize: 10

    function openMenu() {
        if (!modelData.hasMenu) {
            return;
        }
        if (menu.visible) {
            menu.visible = false;
            return;
        }
        if (host) {
            host.menuOpening(root);
            const at = host.mapToItem(null, 0, 0);
            menu.cutout = Qt.rect(at.x, at.y, host.width, host.height);
        }
        menu.visible = true;
    }

    Connections {
        target: root.host

        function onMenuOpening(icon) {
            if (icon !== root) {
                menu.visible = false;
            }
        }
    }

    implicitWidth: size
    implicitHeight: size
    acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
    onClicked: event => {
        if (event.button === Qt.RightButton || modelData.onlyMenu && event.button !== Qt.MiddleButton) {
            openMenu();
            return;
        }
        if (host) {
            host.menuOpening(null);
        }
        if (event.button === Qt.MiddleButton) {
            modelData.secondaryActivate();
        } else {
            modelData.activate();
        }
    }
    onWheel: event => modelData.scroll(event.angleDelta.y / 120, false)

    // The application's own icon. Tinted, it is cached in a layer of its own, so the shader runs
    // only when the icon or the ink changes, never once per frame.
    Item {
        anchors.fill: parent
        visible: root.badge == ""
        layer.enabled: root.tinted

        IconImage {
            anchors.fill: parent
            source: root.modelData.icon
            layer.enabled: root.tinted
            layer.effect: ShaderEffect {
                property color ink: root.modelData.status === Status.NeedsAttention ? Theme.role("urgent") : root.ink
                property real fade: 0.35

                fragmentShader: Qt.resolvedUrl("../shaders/ink.frag.qsb")
            }
        }
    }

    // The revision makes a new source after a theme switch, which the same path would not.
    Image {
        anchors.fill: parent
        visible: root.badge != ""
        source: root.badge != "" ? root.badge + "?" + Theme.revision : ""
        sourceSize: Qt.size(root.size, root.size)
    }

    IconImage {
        anchors {
            right: parent.right
            bottom: parent.bottom
        }
        implicitSize: root.dotSize
        visible: root.badge != "" && root.modelData.status === Status.NeedsAttention
        source: root.modelData.icon
    }

    TrayMenu {
        id: menu

        screen: root.QsWindow.window?.screen ?? null
        anchorItem: root
        hostItem: root.host
        handle: root.modelData.menu
        mirrored: root.mirrored
    }
}
