import QtQuick

// Fixed-capacity history of one metric, oldest first.
// values is mutated in place; observers watch revision, which increments once per push.
QtObject {
    id: root

    property int capacity: 300
    property var values: []
    property int revision: 0

    function push(value) {
        values.push(value);
        if (values.length > capacity) {
            values.shift();
        }
        revision++;
    }
}
