import QtQuick

// Thin pill meter. fraction is clamped to 0..1.
Rectangle {
    id: root

    property real fraction: 0
    property color fill: Theme.color("orange")
    readonly property int inset: Theme.geometry("border")

    implicitHeight: Theme.geometry("g") + 2 * inset
    implicitWidth: 120
    radius: height / 2
    color: Theme.color("black")
    border.width: inset
    border.color: Theme.role("inactive")

    Rectangle {
        x: root.inset
        y: root.inset
        width: Math.max(height, (root.width - 2 * root.inset) * Math.max(0, Math.min(1, root.fraction)))
        height: root.height - 2 * root.inset
        radius: height / 2
        color: root.fill
        visible: root.fraction > 0
    }
}
