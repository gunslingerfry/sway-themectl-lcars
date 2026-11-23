import QtQuick
import ".."

// Blends the `fill` of one frame item toward the urgent colour by Alert.mix while engaged.
// `base` is the fill to blend from, captured by the owner before engaging;
// the item's own fill binding comes back when disengaged or destroyed.
Binding {
    id: root

    required property Item item
    required property color base
    property bool engaged: false
    readonly property color urgent: Theme.role("urgent")

    target: item
    property: "fill"
    when: engaged
    restoreMode: Binding.RestoreBindingOrValue
    value: Qt.tint(base, Qt.rgba(urgent.r, urgent.g, urgent.b, Alert.mix))
}
