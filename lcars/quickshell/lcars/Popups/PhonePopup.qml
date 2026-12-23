import QtQuick
import Quickshell
import "../Frame"
import "../Sidebar"
import ".."
import "../Modules/Phone.js" as PhoneLib

// The phone block's card, headed by the name of the phone, or of each phone, in reach: every
// phone KDE Connect reaches, each with its name where there are several, its battery as a
// meter and a per cent (the charging mark after it), its mobile network's kind and strength where
// it reports them, and a pill for each control it offers: RING (find my phone), PING, CLIPBOARD
// (send it this machine's clipboard), LOCK, and FILES (mount its storage and open it). While the
// phone reports a player: the track, the player, and PREVIOUS, PLAY or PAUSE, and NEXT. While
// notifications wait: their count, and in the "list" mode of `phone.notifications` the newest
// (`phone.rows`), each with its application, its words, and DISMISS where the phone allows it, and
// how many more wait. A control acts only on its own click, through the anchored block's act(); the
// outcome shows under the phone for a few seconds. A list taller than half the screen scrolls.
// Everything comes from the anchored Modules/Phone block.
CardOverlay {
    id: root

    kind: "phone"
    readonly property var block: anchorItem
    readonly property var phones: block?.phones ?? []
    // The phones by id: the list's model is the ids, so that a phone that stays keeps its item.
    readonly property var phoneById: {
        const map = {};
        phones.forEach(phone => map[phone.id] = phone);
        return map;
    }
    // The name each phone is shown by, by its id: two of one name are told apart by a number
    // (PhoneLib.names()).
    readonly property var names: PhoneLib.names(phones, Theme.label("phone", "PHONE"))
    readonly property var nameById: {
        const map = {};
        phones.forEach((phone, at) => map[phone.id] = names[at]);
        return map;
    }
    readonly property int lineHeight: 26
    readonly property int listY: pillHeight + grout
    readonly property int maxListHeight: Math.round((anchorItem?.screen?.height ?? screen?.height ?? 1080) / 2)     // its block's screen, wherever a moved card lies
    readonly property int listHeight: Math.min(column.implicitHeight, maxListHeight)
    readonly property var controls: [{
            "action": "ring",
            "name": "Ring",
            "done": "Ringing"
        }, {
            "action": "ping",
            "name": "Ping",
            "done": "Pinged"
        }, {
            "action": "clip",
            "name": "Clipboard",
            "done": "Clipboard sent"
        }, {
            "action": "lock",
            "name": "Lock",
            "done": "Lock asked"
        }, {
            "action": "mount",
            "name": "Files",
            "done": "Files opened"
        }]
    // The player's controls, and what the others say when they have gone.
    readonly property var playerControls: [{
            "action": "previous",
            "name": "Previous"
        }, {
            "action": "play",
            "name": "Play"
        }, {
            "action": "next",
            "name": "Next"
        }]
    readonly property var doneWords: ({
            "previous": "Sent",
            "play": "Sent",
            "next": "Sent",
            "dismiss": "Dismissed"
        })

    anchorItem: PopupState.cardAnchor(kind, home)
    visible: PopupState.isOpen(kind) && anchorItem !== null
    placement: anchorItem?.mirrored ? "left" : "beside"
    cardWidth: 420
    cardHeight: 4 * grout + listY + listHeight
    displaySeconds: 30
    onDismissed: PopupState.hide(kind)
    onVisibleChanged: {
        if (visible) {
            if (spot === null) {        // a moved card coming onto this screen keeps the place it shares
                list.contentY = 0;
            }
            block?.refresh();
        }
    }

    Shared {
        kind: root.kind
        name: "scroll"
        value: list.contentY
        shown: root.visible
        window: root
        onTaken: v => list.contentY = v
    }

    TitlePill {
        text: root.names.length > 0 ? root.names.join("  \u00b7  ") : Theme.relabel("Phone")
    }

    Flickable {
        id: list

        y: root.listY
        width: parent.width
        height: root.listHeight
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        contentHeight: column.implicitHeight

        Column {
            id: column

            width: list.width
            spacing: root.grout

            PopupText {
                visible: root.phones.length === 0
                width: parent.width
                height: root.lineHeight
                verticalAlignment: Text.AlignVCenter
                text: root.block?.told?.running === false && root.block?.told?.kdeconnect === true
                    ? Theme.label("phone_no_daemon", "KDE Connect is not running")
                    : root.block?.told?.running === null && root.block?.told?.kdeconnect === true
                        ? Theme.label("phone_no_answer", "KDE Connect does not answer") : Theme.label("phone_none", "No phone reachable")
                color: Theme.role("text_dim")
            }

            Repeater {
                model: ScriptModel {
                    values: root.phones.map(phone => phone.id)
                }

                Column {
                    id: entry

                    required property string modelData       // the phone's id
                    readonly property var phone: root.phoneById[modelData] ?? null
                    readonly property real charge: PhoneLib.level(phone)
                    readonly property bool alarmed: PhoneLib.alarmed(phone)
                    readonly property color tone: alarmed && charge < 10 ? Theme.role("urgent") : alarmed && charge < 20 ? Theme.role("warning") : Theme.role("focus")
                    readonly property int bars: PhoneLib.strength(phone)
                    readonly property var outcome: root.block?.last?.id === modelData ? root.block.last : null
                    readonly property var media: PhoneLib.playing(phone)
                    readonly property var notes: PhoneLib.notes(phone)
                    // The listed notifications by id: their list's model is the ids, so that one that stays keeps its item.
                    readonly property var noteById: {
                        const map = {};
                        (notes?.list ?? []).forEach(note => map[note.id] = note);
                        return map;
                    }

                    width: column.width
                    topPadding: root.grout
                    spacing: root.grout / 2

                    // The name, where the card's title names more than this phone, and the charge at
                    // the far end.
                    Item {
                        width: parent.width
                        height: root.lineHeight

                        Text {
                            anchors {
                                left: parent.left
                                right: percent.left
                                rightMargin: root.grout
                                verticalCenter: parent.verticalCenter
                            }
                            visible: root.phones.length > 1
                            text: root.nameById[entry.modelData] ?? ""
                            textFormat: Text.PlainText      // a phone's name is whatever its owner called it
                            color: Theme.role("text_label")
                            elide: Text.ElideRight
                            maximumLineCount: 1
                            font.family: Theme.displayFamily
                            font.hintingPreference: Font.PreferFullHinting
                            font.pixelSize: 18
                            font.capitalization: Font.AllUppercase
                        }

                        PopupText {
                            id: percent

                            anchors {
                                right: parent.right
                                verticalCenter: parent.verticalCenter
                            }
                            text: PhoneLib.reading(entry.phone, root.block?.mark ?? "+")
                            color: entry.alarmed && entry.charge < 20 ? entry.tone : Theme.role("text_body")
                        }
                    }

                    // The charge as a meter.
                    Item {
                        visible: isFinite(entry.charge)
                        width: parent.width
                        height: 10

                        SegmentMeter {
                            visible: Theme.plates
                            anchors.fill: parent
                            fraction: entry.charge / 100
                            rising: false
                            warnAt: entry.alarmed ? 0.2 : NaN
                            critAt: entry.alarmed ? 0.1 : NaN
                        }

                        Rectangle {
                            visible: !Theme.plates
                            anchors.fill: parent
                            radius: height / 2
                            color: Qt.alpha(entry.tone, 0.25)

                            Rectangle {
                                width: Math.max(parent.height, parent.width * entry.charge / 100)
                                height: parent.height
                                radius: height / 2
                                color: entry.tone
                            }
                        }
                    }

                    // The network on the left, the controls on the right, or under it where they do not
                    // fit beside it.
                    Item {
                        readonly property bool under: networkRow.width + root.grout + controls.width > width

                        width: parent.width
                        height: under ? 2 * root.pillHeight + root.grout / 2 : root.pillHeight

                        Row {
                            id: networkRow

                            y: (root.pillHeight - height) / 2
                            spacing: root.grout

                            // Four bars of rising height, as many lit as the strength.
                            Row {
                                visible: entry.bars >= 0
                                anchors.bottom: network.baseline
                                spacing: 2

                                Repeater {
                                    model: 4

                                    Rectangle {
                                        required property int index

                                        anchors.bottom: parent.bottom
                                        width: 4
                                        height: 4 + 3 * index
                                        radius: Theme.plates ? 0 : 1
                                        color: index < entry.bars ? Theme.role("focus") : Theme.role("inactive")
                                    }
                                }
                            }

                            PopupText {
                                id: network

                                text: entry.bars >= 0 ? (entry.phone?.network || Theme.label("phone_mobile", "Mobile")) : ""
                                textFormat: Text.PlainText      // as the phone reports it
                                color: Theme.role("text_dim")
                                font.pixelSize: 16
                            }
                        }

                        Row {
                            id: controls

                            anchors.right: parent.right
                            anchors.bottom: parent.bottom
                            spacing: root.grout

                            Repeater {
                                model: root.controls

                                TitlePill {
                                    id: control

                                    required property var modelData

                                    visible: PhoneLib.allows(entry.phone, modelData.action)
                                    text: Theme.relabel(modelData.name)
                                    fill: root.block?.busy ? Theme.role("inactive") : tap.containsMouse ? Theme.role("hover") : Theme.role("frame_tertiary")

                                    MouseArea {
                                        id: tap

                                        anchors.fill: parent
                                        hoverEnabled: true
                                        onClicked: {
                                            root.block?.act(control.modelData.action, entry.modelData);
                                            root.keepOpen();
                                        }
                                    }
                                }
                            }
                        }
                    }

                    // What it plays: the title and the artist, then the player with its controls.
                    Text {
                        visible: entry.media !== null
                        width: parent.width
                        height: root.lineHeight
                        verticalAlignment: Text.AlignVCenter
                        text: [entry.media?.title ?? "", entry.media?.artist ?? ""].filter(part => part !== "").join("  \u2014  ")
                        textFormat: Text.PlainText      // as the phone's player reports it
                        color: Theme.role("text_body")
                        elide: Text.ElideRight
                        maximumLineCount: 1
                        font.family: Theme.font("body")
                        font.hintingPreference: Font.PreferFullHinting
                        font.pixelSize: 15
                    }

                    Item {
                        visible: entry.media !== null
                        width: parent.width
                        height: root.pillHeight

                        PopupText {
                            anchors {
                                left: parent.left
                                right: player.left
                                rightMargin: root.grout
                                verticalCenter: parent.verticalCenter
                            }
                            text: (entry.media?.player ?? "") + "  " + Theme.relabel(entry.media?.playing ? "Playing" : "Paused")
                            textFormat: Text.PlainText      // the player's name, as the phone reports it
                            color: Theme.role("text_dim")
                            elide: Text.ElideRight
                            font.pixelSize: 16
                        }

                        Row {
                            id: player

                            anchors.right: parent.right
                            spacing: root.grout

                            Repeater {
                                model: root.playerControls

                                TitlePill {
                                    id: playerControl

                                    required property var modelData

                                    text: Theme.relabel(modelData.action === "play" && entry.media?.playing ? "Pause" : modelData.name)
                                    fill: root.block?.busy ? Theme.role("inactive") : playerTap.containsMouse ? Theme.role("hover") : Theme.role("frame_tertiary")

                                    MouseArea {
                                        id: playerTap

                                        anchors.fill: parent
                                        hoverEnabled: true
                                        onClicked: {
                                            root.block?.act(playerControl.modelData.action, entry.modelData);
                                            root.keepOpen();
                                        }
                                    }
                                }
                            }
                        }
                    }

                    // How many notifications wait, over a rule.
                    Item {
                        visible: (entry.notes?.count ?? 0) > 0
                        width: parent.width
                        height: root.lineHeight

                        PopupText {
                            anchors {
                                left: parent.left
                                bottom: rule.top
                                bottomMargin: 2
                            }
                            text: Theme.relabel("Notifications") + "  " + (entry.notes?.count ?? 0)
                            color: Theme.role("text_dim")
                            font.pixelSize: 16
                        }

                        Rectangle {
                            id: rule

                            anchors {
                                left: parent.left
                                right: parent.right
                                bottom: parent.bottom
                            }
                            height: 1
                            color: Theme.role("text_dim")
                            opacity: 0.5
                        }
                    }

                    // The newest notifications: the application, the words, and DISMISS where it may.
                    Repeater {
                        model: ScriptModel {
                            values: (entry.notes?.list ?? []).map(note => note.id)
                        }

                        Item {
                            id: noteLine

                            required property string modelData       // the notification's id
                            readonly property var note: entry.noteById[modelData] ?? null

                            width: entry.width
                            height: root.pillHeight

                            Text {
                                id: app

                                x: root.grout
                                anchors.verticalCenter: parent.verticalCenter
                                width: Math.min(implicitWidth, parent.width * 0.3)
                                text: noteLine.note?.app ?? ""
                                textFormat: Text.PlainText      // as the phone names it
                                color: Theme.role("text_label")
                                elide: Text.ElideRight
                                maximumLineCount: 1
                                font.family: Theme.font("body")
                                font.hintingPreference: Font.PreferFullHinting
                                font.pixelSize: 15
                            }

                            Text {
                                anchors {
                                    left: app.right
                                    leftMargin: root.grout
                                    right: dismiss.visible ? dismiss.left : parent.right
                                    rightMargin: root.grout
                                    verticalCenter: parent.verticalCenter
                                }
                                text: PhoneLib.noteText(noteLine.note)
                                textFormat: Text.PlainText      // whatever the phone shows
                                color: Theme.role("text_body")
                                elide: Text.ElideRight
                                maximumLineCount: 1
                                font.family: Theme.font("body")
                                font.hintingPreference: Font.PreferFullHinting
                                font.pixelSize: 15
                            }

                            TitlePill {
                                id: dismiss

                                visible: noteLine.note?.dismissable === true
                                anchors.right: parent.right
                                text: Theme.relabel("Dismiss")
                                fill: root.block?.busy ? Theme.role("inactive") : dismissTap.containsMouse ? Theme.role("hover") : Theme.role("frame_tertiary")

                                MouseArea {
                                    id: dismissTap

                                    anchors.fill: parent
                                    hoverEnabled: true
                                    onClicked: {
                                        root.block?.act("dismiss", entry.modelData, noteLine.modelData);
                                        root.keepOpen();
                                    }
                                }
                            }
                        }
                    }

                    // How many more wait than the list shows.
                    PopupText {
                        readonly property int more: PhoneLib.rest(entry.phone)

                        visible: more > 0
                        x: root.grout
                        height: root.lineHeight
                        verticalAlignment: Text.AlignVCenter
                        text: "+" + more + " " + Theme.relabel("more")
                        color: Theme.role("text_dim")
                        font.pixelSize: 15
                    }

                    // What the last control did to this phone, for a few seconds.
                    PopupText {
                        visible: entry.outcome !== null
                        width: parent.width
                        height: visible ? root.lineHeight : 0
                        verticalAlignment: Text.AlignVCenter
                        horizontalAlignment: Text.AlignRight
                        elide: Text.ElideRight
                        text: entry.outcome === null ? "" : entry.outcome.done
                            ? Theme.relabel((root.controls.find(c => c.action === entry.outcome.action) ?? { "done": root.doneWords[entry.outcome.action] ?? "Done" }).done)
                            : String(entry.outcome.error || "failed")
                        textFormat: Text.PlainText      // an error may quote kdeconnect-cli
                        color: entry.outcome?.done ? Theme.lookup("role", "ok", "#7ec97e") : Theme.role("warning")
                        font.pixelSize: 16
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
}
