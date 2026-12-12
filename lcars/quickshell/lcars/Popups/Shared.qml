import QtQuick

// One piece of what a card shows that is its own, such as the month in view or how far its list
// is scrolled, kept the same on every screen a moved card lies on (PopupState.views). Bind `value`
// to the piece: a change made while the card is shown here is shared, and taken() hands this copy
// a change made on another screen, or what is shared when the card comes onto this screen, for the
// owner to apply. The screen the card was first moved on gives the first value. Nothing is shared
// while the card has not been moved.
// It declares no functions: its handlers may run while its card is torn down, when calling one warns.
QtObject {
    id: root

    required property string kind
    required property string name
    required property var value
    required property bool shown        // the card is drawn on this screen
    required property var window        // the overlay that draws this copy, read only when the card is first moved
    readonly property var spot: PopupState.spot(kind)
    readonly property var shared: PopupState.view(kind, name)
    property bool taking: false

    signal taken(var value)

    onValueChanged: {
        if (!taking && spot !== null && shown && JSON.stringify(value) !== JSON.stringify(shared)) {
            PopupState.share(kind, name, value);
        }
    }
    onSharedChanged: {
        if (spot !== null && shared !== undefined && JSON.stringify(value) !== JSON.stringify(shared)) {
            taking = true;
            taken(shared);
            taking = false;
        }
    }
    onShownChanged: {
        if (shown && spot !== null && shared !== undefined && JSON.stringify(value) !== JSON.stringify(shared)) {
            taking = true;
            taken(shared);
            taking = false;
        }
    }
    onSpotChanged: {
        if (spot !== null && shown && shared === undefined && spot.screen === window.screen?.name) {
            PopupState.share(kind, name, value);
        }
    }
}
