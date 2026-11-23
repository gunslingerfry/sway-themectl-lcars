import QtQuick

// Names of a Qt model whose delegate role is `name` (userModel, sessionModel, screenModel).
// Contract: `names` is rebuilt whenever rows are added or removed.
Item {
    id: root

    property alias model: repeater.model
    property var names: []
    readonly property int count: names.length

    function collect() {
        const result = [];
        for (let i = 0; i < repeater.count; i++) {
            const item = repeater.itemAt(i);
            result.push(item ? item.name : "");
        }
        names = result;
    }

    visible: false

    Repeater {
        id: repeater

        delegate: Item {
            required property string name
        }
        onItemAdded: root.collect()
        onItemRemoved: root.collect()
    }
}
