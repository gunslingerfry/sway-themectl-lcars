import QtQuick
import Quickshell
import Quickshell.Wayland
import ".."
import "../Popups"
import "Answer.js" as Answer

// The card of one request: the theme's popup card on the overlay layer of the focused screen
// (no screen is named, so the compositor puts it there), holding the keyboard while it is up.
// It shows the title, the program that asks, the description, the error, and a passphrase field
// with its prompt (and a second one for a repeat), or for a confirmation only the buttons. Every
// text from the request is drawn as plain text. Enter accepts (in the first of two fields it moves
// to the second), Escape cancels, and Tab moves between the fields and the buttons. It emits
// answered() with the line to send once, and up() once it is on screen.
PanelWindow {
    id: root

    required property var request
    readonly property bool asksPin: request.kind === "pin"
    readonly property bool hasRepeat: asksPin && request.repeat !== ""
    readonly property int grout: Theme.geometry("g")
    readonly property int cardWidth: 600
    property bool done: false
    property bool mismatch: false

    signal answered(string line)
    signal up()

    // The theme's word for a part the request left without a text.
    function word(name) {
        return Theme.relabel(({
            "ok": "OK",
            "cancel": "CANCEL",
            "pin": "PASSPHRASE",
            "confirm": "CONFIRM",
            "message": "MESSAGE",
            "mismatch": "DOES NOT MATCH"
        })[name] || name.toUpperCase());
    }

    function finish(line) {
        if (done) {
            return;
        }
        done = true;
        answered(line);
        first.clear();
        second.clear();
    }

    function press(role) {
        if (role !== "ok" || !asksPin) {
            finish(Answer.roleLine(role));
            return;
        }
        const line = Answer.accept(request, first.text, second.text);
        if (line === "") {
            second.clear();
            mismatch = true;
            second.wrong = true;
            second.take();
            return;
        }
        finish(line);
    }

    function focusFirst() {
        const target = Answer.firstFocus(request);
        if (target === "field") {
            first.take();
            return;
        }
        for (let i = 0; i < buttonRow.children.length; i++) {
            const button = buttonRow.children[i];
            if (button.role === target) {
                button.forceActiveFocus();
            }
        }
    }

    visible: !done
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    implicitWidth: frame.width
    implicitHeight: frame.height
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "lcars-pinentry"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

    onBackingWindowVisibleChanged: {
        if (backingWindowVisible) {
            focusFirst();
            up();
        }
    }

    // The card's drawing, in a window the size of its extent. Its pin has no use here, so the part
    // that stands on the card's `tab`, as every theme's card places it, is hidden.
    Item {
        id: frame

        width: Math.ceil(card.extent.width)
        height: Math.ceil(card.extent.height)
        clip: true
        focus: true
        Keys.onEscapePressed: root.finish(Answer.roleLine("cancel"))

        PopupCard {
            id: card

            x: -extent.x
            y: -extent.y
            width: root.cardWidth
            height: body.implicitHeight + 4 * root.grout
            calm: true
            bracketColor: root.mismatch || root.request.error !== "" ? Theme.role("urgent") : Theme.color("orange")

            Component.onCompleted: {
                for (let i = 0; i < card.children.length; i++) {
                    const part = card.children[i];
                    const tab = card.tab;
                    if (part.x === tab.x && part.y === tab.y && part.width === tab.width && part.height === tab.height) {
                        part.visible = false;
                    }
                }
            }

            Column {
                id: body

                width: parent.width
                spacing: root.grout * 2

                Row {
                    width: parent.width
                    spacing: root.grout * 2

                    TitlePill {
                        id: heading

                        text: root.word(root.request.kind)
                    }

                    PopupText {
                        anchors.verticalCenter: heading.verticalCenter
                        width: parent.width - heading.width - parent.spacing
                        elide: Text.ElideRight
                        textFormat: Text.PlainText
                        text: root.request.title
                    }
                }

                Text {
                    visible: text !== ""
                    width: parent.width
                    elide: Text.ElideRight
                    textFormat: Text.PlainText
                    text: root.request.owner
                    color: Theme.role("text_dim")
                    font.family: Theme.font("body")
                    font.pixelSize: Theme.font("size_body")
                }

                Text {
                    visible: text !== ""
                    width: parent.width
                    wrapMode: Text.Wrap
                    maximumLineCount: 12
                    elide: Text.ElideRight
                    textFormat: Text.PlainText
                    text: root.request.description
                    color: Theme.role("text_body")
                    font.family: Theme.font("body")
                    font.hintingPreference: Font.PreferFullHinting
                    font.pixelSize: Theme.font("size_body") + 2
                }

                Text {
                    visible: text !== ""
                    width: parent.width
                    wrapMode: Text.Wrap
                    maximumLineCount: 4
                    elide: Text.ElideRight
                    textFormat: Text.PlainText
                    text: root.mismatch ? (root.request.repeatError || root.word("mismatch")) : root.request.error
                    color: Theme.role("urgent")
                    font.family: Theme.font("body")
                    font.hintingPreference: Font.PreferFullHinting
                    font.pixelSize: Theme.font("size_body") + 2
                }

                PopupText {
                    visible: root.asksPin
                    width: parent.width
                    elide: Text.ElideRight
                    textFormat: Text.PlainText
                    text: root.request.prompt
                }

                PinField {
                    id: first

                    visible: root.asksPin
                    width: parent.width
                    onAccepted: {
                        if (Answer.enter(false, root.hasRepeat, second.length === 0) === "next") {
                            second.take();
                        } else {
                            root.press("ok");
                        }
                    }
                }

                PopupText {
                    visible: root.hasRepeat
                    width: parent.width
                    elide: Text.ElideRight
                    textFormat: Text.PlainText
                    text: root.request.repeat
                }

                PinField {
                    id: second

                    visible: root.hasRepeat
                    width: parent.width
                    onAccepted: root.press("ok")
                }

                Row {
                    id: buttonRow

                    anchors.right: parent.right
                    spacing: root.grout * 2

                    Repeater {
                        model: Answer.buttons(root.request, root.word)

                        PinButton {
                            required property var modelData
                            readonly property string role: modelData.role

                            label: modelData.text
                            onPressed: root.press(role)
                        }
                    }
                }
            }
        }
    }
}
