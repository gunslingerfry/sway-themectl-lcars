.pragma library

// For Qt.callLater(Later.locate, item): has the item find its place again once the event loop is
// idle, unless it was destroyed while the call waited. A delayed call of the item's own function
// warns in that case.
function locate(item) {
    if (item && !item.gone) {
        item.locate();
    }
}
