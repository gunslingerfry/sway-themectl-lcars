import QtQuick
import "../Frame"
import "../Launcher"
import ".."

// The to-do list's window, beside the Todo block: every open item, the oldest first, and a line to
// add one. A click on an item checks it off, which takes it out of the list; UNDO, shown once
// something has been checked off, puts the last one back. The tag at a row's end marks that item
// as the one the block shows, and a second click on it clears the mark. A list taller than half the screen
// scrolls, with a fade at the edge that hides rows. Enter adds what was typed, at the end, and
// Escape closes the card. While it is open the card has the keyboard, so typing needs no click.
CardOverlay {
    id: root

    kind: "todo"
    readonly property int rowHeight: pillHeight + grout
    readonly property int entryHeight: 40
    readonly property int tagWidth: 56
    readonly property int maxListHeight: Math.round((anchorItem?.screen?.height ?? screen?.height ?? 1080) / 2)     // its block's screen, wherever a moved card lies
    readonly property int listHeight: Math.max(rowHeight, Math.min(list.contentHeight, maxListHeight))
    readonly property int listY: pillHeight + grout
    readonly property int entryY: listY + listHeight + grout

    // Brings the rows into line with the list by its smallest change, the run of rows between
    // what the two share at each end. Rows that stay are left alone, so a scrolled list holds
    // its place when one item is checked off or put back.
    function sync() {
        const next = TodoList.items;
        let head = 0;
        while (head < next.length && head < rows.count && rows.get(head).words === next[head]) {
            head++;
        }
        let oldEnd = rows.count;
        let newEnd = next.length;
        while (oldEnd > head && newEnd > head && rows.get(oldEnd - 1).words === next[newEnd - 1]) {
            oldEnd--;
            newEnd--;
        }
        if (oldEnd > head) {
            rows.remove(head, oldEnd - head);
        }
        for (let i = head; i < newEnd; i++) {
            rows.insert(i, {
                "words": next[i]
            });
        }
    }

    function addTyped() {
        if (TodoList.add(entry.text)) {
            entry.text = "";
            list.positionViewAtEnd();
        }
        keepOpen();
    }

    anchorItem: PopupState.cardAnchor(kind, home)
    visible: PopupState.isOpen(kind) && anchorItem !== null
    placement: anchorItem?.mirrored ? "left" : "beside"
    cardWidth: 460
    cardHeight: 4 * grout + entryY + entryHeight
    displaySeconds: 60
    takesKeys: true
    onDismissed: PopupState.hide(kind)
    onVisibleChanged: {
        if (visible) {
            if (spot === null) {        // a moved card coming onto this screen keeps the place it shares
                list.positionViewAtBeginning();
            }
            Qt.callLater(entry.focusInput);
        } else if (spot === null) {     // a moved card's copy that leaves this screen must not empty the entry they share
            entry.text = "";
        }
    }
    Component.onCompleted: sync()

    Shared {
        kind: root.kind
        name: "scroll"
        value: list.contentY
        shown: root.visible
        window: root
        onTaken: v => list.contentY = v
    }

    Shared {
        kind: root.kind
        name: "entry"
        value: entry.text
        shown: root.visible
        window: root
        onTaken: v => entry.text = v
    }

    Connections {
        target: TodoList

        function onItemsChanged() {
            root.sync();
        }
    }

    ListModel {
        id: rows
    }

    TitlePill {
        text: Theme.relabel("Tasks") + "  " + TodoList.items.length
    }

    Pill {
        anchors.right: parent.right
        visible: TodoList.removed.length > 0
        text: "UNDO"
        button: true
        fill: Theme.color("lilac")
        onClicked: {
            TodoList.undo();
            root.keepOpen();
        }
    }

    PopupText {
        y: root.listY
        width: parent.width
        height: root.rowHeight
        visible: TodoList.items.length === 0
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
        text: "Nothing open"
        color: Theme.role("text_dim")
    }

    ListView {
        id: list

        y: root.listY
        width: parent.width
        height: root.listHeight
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        model: rows

        delegate: Rectangle {
            id: row

            required property string words
            required property int index
            readonly property bool hot: mouse.containsMouse || tag.containsMouse

            width: list.width
            height: Math.max(root.rowHeight, wordsText.implicitHeight + root.grout)
            color: hot ? Theme.role("hover") : "transparent"

            Rectangle {
                id: box

                x: root.grout
                y: (root.rowHeight - height) / 2
                width: 14
                height: 14
                color: "transparent"
                border.width: 2
                border.color: row.hot ? Theme.role("text_on_color") : Theme.role("focus")
            }

            PopupText {
                id: wordsText

                anchors {
                    left: box.right
                    leftMargin: 2 * root.grout
                    right: parent.right
                    rightMargin: root.tagWidth + root.grout
                    verticalCenter: parent.verticalCenter
                }
                wrapMode: Text.Wrap
                textFormat: Text.PlainText      // an item is shown as it was typed, markup and all
                text: row.words
                color: row.hot ? Theme.role("text_on_color") : Theme.role("text_label")
            }

            MouseArea {
                id: mouse

                anchors.fill: parent
                hoverEnabled: true
                onClicked: {
                    TodoList.done(row.index);
                    root.keepOpen();
                }
            }

            // Over the row's own click area, so a click here marks the item and does not check it off.
            MouseArea {
                id: tag

                readonly property bool on: row.index === TodoList.marked

                anchors {
                    top: parent.top
                    bottom: parent.bottom
                    right: parent.right
                }
                width: root.tagWidth
                hoverEnabled: true
                onClicked: {
                    TodoList.mark(row.index);
                    root.keepOpen();
                }

                // A small button: outlined while the row is lit or the item is marked, and black
                // under the pointer, which stands out on the lit row in every theme.
                Rectangle {
                    anchors.centerIn: parent
                    width: parent.width - root.grout
                    height: 20
                    visible: tag.on || row.hot
                    radius: Theme.plates ? 2 : height / 2
                    color: tag.containsMouse ? Theme.color("black") : "transparent"
                    border.width: 1
                    border.color: tag.containsMouse || !row.hot ? Theme.role("focus") : Theme.role("text_on_color")

                    PopupText {
                        anchors.centerIn: parent
                        text: tag.on ? "Shown" : "Show"
                        color: tag.containsMouse || !row.hot ? Theme.role("focus") : Theme.role("text_on_color")
                        font.pixelSize: 13
                    }
                }
            }
        }
    }

    ScrollFade {
        flickable: list
        atBottom: false
        shade: root.cardColor
    }

    ScrollFade {
        flickable: list
        shade: root.cardColor
    }

    SearchPill {
        id: entry

        y: root.entryY
        width: parent.width
        height: root.entryHeight
        prompt: "Add"
        active: root.visible
        onTextChanged: root.keepOpen()
        onAccepted: root.addTyped()
        onCancelled: {
            if (!root.pinned) {
                root.dismissed();       // Escape closes the card, but never a pinned one
            }
        }
    }
}
