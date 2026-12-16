import QtQuick
import ".."

// Pulls a block with the pointer (Frame/Pull.qml): a press of the left button on its parent that
// moves more than 8 px takes over from the mouse areas inside it, which then see no click. A press
// that moves less is theirs, as before. The right button, pressed during a pull, ends it with
// nothing changed. Off while `at` is null.
DragHandler {
    id: grip

    required property string layout   // the layout the block stands in
    property var at: null              // where it stands there: { entry, member } (Frame/Rows.js locate())
    property var member: null          // its parsed member
    property Item block: null          // the block as loaded
    property Item source: parent       // the item dimmed in its old place
    property color tint
    property var screen: null          // the screen of the window it is in

    target: null
    dragThreshold: 8
    acceptedButtons: Qt.LeftButton
    enabled: at !== null && member !== null
    onActiveChanged: {
        if (active) {
            Pull.begin(grip, screen, centroid.scenePosition.x, centroid.scenePosition.y);
        } else if (Pull.source === source) {
            Pull.letGo();
        }
    }
    // Another button pressed during the pull ends it: the grab is given up on a press.
    onGrabChanged: (transition, point) => {
        if (Pull.source === source && point.state === EventPoint.Pressed
                && (transition === PointerDevice.UngrabPassive || transition === PointerDevice.UngrabExclusive
                    || transition === PointerDevice.CancelGrabPassive || transition === PointerDevice.CancelGrabExclusive)) {
            Pull.cancel();
        }
    }
    onCanceled: {
        if (Pull.source === source) {
            Pull.cancel();
        }
    }
    onCentroidChanged: {
        if (!active || Pull.source !== source) {
            return;
        }
        Pull.follow(screen, centroid.scenePosition.x, centroid.scenePosition.y);
    }
}
