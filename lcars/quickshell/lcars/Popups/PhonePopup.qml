import QtQuick
import Quickshell
import "../Frame"
import "../Sidebar"
import ".."
import "../Modules/Phone.js" as PhoneLib

// The phone block's card: every phone KDE Connect reaches, each with its name, its battery as a
// meter and a per cent (the charging mark after it), its mobile network's kind and strength where
// it reports them, and a pill for each control it offers: RING (find my phone), PING, and
// CLIPBOARD (send it this machine's clipboard). A control acts only on its own click, through the
// anchored block's act(); the outcome shows under the phone for a few seconds. Everything comes
// from the anchored Modules/Phone block.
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
    readonly property int lineHeight: 26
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
        }]

    anchorItem: PopupState.cardAnchor(kind, home)
    visible: PopupState.isOpen(kind) && anchorItem !== null
    placement: anchorItem?.mirrored ? "left" : "beside"
    cardWidth: 420
    cardHeight: 4 * grout + column.implicitHeight
    displaySeconds: 30
    onDismissed: PopupState.hide(kind)
    onVisibleChanged: {
        if (visible) {
            block?.refresh();
        }
    }

    Column {
        id: column

        width: parent.width
        spacing: root.grout

        TitlePill {
            text: Theme.relabel("Phone") + "  " + root.phones.length
        }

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

                width: column.width
                topPadding: root.grout
                spacing: root.grout / 2

                // The name, and the charge at the far end.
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
                        text: entry.phone?.name || Theme.label("phone", "PHONE")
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

                // The network on the left, the controls on the right.
                Item {
                    width: parent.width
                    height: root.pillHeight

                    Row {
                        anchors.verticalCenter: parent.verticalCenter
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
                        anchors.right: parent.right
                        spacing: root.grout

                        Repeater {
                            model: root.controls

                            TitlePill {
                                id: control

                                required property var modelData

                                visible: PhoneLib.can(entry.phone, modelData.action)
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

                // What the last control did to this phone, for a few seconds.
                PopupText {
                    visible: entry.outcome !== null
                    width: parent.width
                    height: visible ? root.lineHeight : 0
                    verticalAlignment: Text.AlignVCenter
                    horizontalAlignment: Text.AlignRight
                    elide: Text.ElideRight
                    text: entry.outcome === null ? "" : entry.outcome.done
                        ? Theme.relabel((root.controls.find(c => c.action === entry.outcome.action) ?? { "done": "Done" }).done)
                        : String(entry.outcome.error || "failed")
                    textFormat: Text.PlainText      // an error may quote kdeconnect-cli
                    color: entry.outcome?.done ? Theme.lookup("role", "ok", "#7ec97e") : Theme.role("warning")
                    font.pixelSize: 16
                }
            }
        }
    }
}
