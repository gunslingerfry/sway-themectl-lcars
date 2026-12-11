import QtQuick
import ".."

// Red alert presentation for one screen: mars vignette along the edges of the content area and the
// frame's elbows, header and footer blocks pulsing toward mars. A press anywhere on the frame acknowledges.
// Tinting works by binding the `fill` of the chrome's items, so Chrome and Block need no knowledge of it.
Item {
    id: root

    required property Item chrome

    readonly property real vignetteAlpha: 0.2
    readonly property int vignetteDepth: Theme.geometry("R")
    readonly property color urgent: Theme.role("urgent")
    readonly property color edge: Qt.rgba(urgent.r, urgent.g, urgent.b, 0)
    readonly property color core: Qt.rgba(urgent.r, urgent.g, urgent.b, vignetteAlpha)
    readonly property bool mirrored: chrome.frameMirrored
    property var tinted: []
    property bool engaged: false

    // Items whose fill follows the alert, each with the fill it blends from.
    // Workspaces lists carry a `fill` for their pills but no colour of their own, so they stay out.
    function collect() {
        const bars = Array.from(chrome.headItem.children)
            .concat(Array.from(chrome.footItem.children))
            .filter(item => item.fill !== undefined && item.color !== undefined);
        return [chrome.topElbowItem, chrome.bottomElbowItem, ...bars].filter(item => item !== null).map(item => ({
            "item": item,
            "base": item.fill
        }));
    }

    component Strip: Rectangle {
        property alias orientation: fade.orientation
        property color startColor: root.core
        property color endColor: root.edge

        gradient: Gradient {
            id: fade

            GradientStop { position: 0; color: startColor }
            GradientStop { position: 1; color: endColor }
        }
    }

    Connections {
        target: Alert

        function onActiveChanged() {
            if (Alert.active) {
                root.tinted = root.collect();
            }
            root.engaged = Alert.active;
        }
    }

    Instantiator {
        model: root.tinted

        delegate: AlertTint {
            engaged: root.engaged
        }
    }

    Item {
        anchors.fill: parent
        visible: Alert.active
        opacity: Alert.mix

        Strip {
            x: 0
            y: chrome.barH
            width: parent.width
            height: root.vignetteDepth
        }

        Strip {
            x: 0
            y: parent.height - chrome.barH - root.vignetteDepth
            width: parent.width
            height: root.vignetteDepth
            startColor: root.edge
            endColor: root.core
        }

        Strip {
            x: root.mirrored ? 0 : chrome.sideW
            y: 0
            width: root.vignetteDepth
            height: parent.height
            orientation: Gradient.Horizontal
        }

        Strip {
            x: root.mirrored ? parent.width - chrome.sideW - root.vignetteDepth : parent.width - root.vignetteDepth
            y: 0
            width: root.vignetteDepth
            height: parent.height
            orientation: Gradient.Horizontal
            startColor: root.edge
            endColor: root.core
        }
    }

    MouseArea {
        anchors.fill: parent
        enabled: Alert.active
        onPressed: Alert.acknowledge()
    }
}
