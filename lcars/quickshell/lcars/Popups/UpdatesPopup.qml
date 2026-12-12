import QtQuick
import Quickshell
import "../Frame"
import ".."
import "../Modules/Updates.js" as UpdatesLib

// The updates block's card: the security fixes first, each with its severity, then the other
// updates, a line each with its name and its old and new version (AUR marks one from the AUR);
// when the helper last looked, and why the last look failed; CHECK NOW, which has it look now,
// and UPGRADE, which opens a terminal running the upgrade command (Modules/Updates.upgrade). A
// list taller than half the screen scrolls, and past `limit` lines the last counts the rest.
// Everything comes from the anchored Updates block. The lines are UpdatesLib.cardLines'.
CardOverlay {
    id: root

    kind: "updates"
    readonly property var block: anchorItem
    readonly property var told: block?.told ?? null
    readonly property var shown: UpdatesLib.summary(told)
    readonly property int limit: 200
    readonly property var lines: UpdatesLib.cardLines(told, limit)
    // The lines by their keys: the list's model is the keys, so that a line that stays keeps its item.
    readonly property var lineByKey: {
        const map = {};
        lines.forEach(line => map[line.key] = line);
        return map;
    }
    property real now: Date.now()
    readonly property int lineHeight: 26
    readonly property int headingHeight: 26
    readonly property int statusHeight: 24
    readonly property int listY: pillHeight + grout + statusHeight
    readonly property int maxListHeight: Math.round((anchorItem?.screen?.height ?? screen?.height ?? 1080) / 2)     // its block's screen, wherever a moved card lies
    readonly property int listHeight: Math.max(lineHeight, Math.min(column.implicitHeight, maxListHeight))
    readonly property int buttonsY: listY + listHeight + grout
    readonly property color alert: Theme.role("urgent")

    anchorItem: PopupState.cardAnchor(kind, home)
    visible: PopupState.isOpen(kind) && anchorItem !== null
    placement: anchorItem?.mirrored ? "left" : "beside"
    cardWidth: 460
    cardHeight: 4 * grout + buttonsY + pillHeight
    displaySeconds: 30
    onDismissed: PopupState.hide(kind)
    onVisibleChanged: {
        if (visible) {
            if (spot === null) {        // a moved card coming onto this screen keeps the place it shares
                list.contentY = 0;
            }
            now = Date.now();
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

    Timer {
        interval: 30000
        repeat: true
        running: root.visible
        onTriggered: root.now = Date.now()
    }

    TitlePill {
        text: Theme.relabel("Updates") + "  " + (root.shown.known ? root.shown.count : "--")
        fill: root.shown.security > 0 ? root.alert : Theme.role("focus")
    }

    PopupText {
        anchors.right: parent.right
        height: root.pillHeight
        verticalAlignment: Text.AlignVCenter
        visible: text !== ""
        text: root.shown.security > 0 ? root.shown.security + " " + Theme.relabel("SECURITY") : root.shown.stale ? Theme.relabel("STALE") : ""
        color: root.shown.security > 0 ? root.alert : Theme.role("warning")
    }

    // When the helper last looked, and why the last look failed.
    Text {
        y: root.pillHeight + root.grout
        width: parent.width
        height: root.statusHeight
        verticalAlignment: Text.AlignVCenter
        text: (root.block?.looking ? "Checking now" : "Checked " + UpdatesLib.ago(root.shown.checked, root.now).toLowerCase())
            + (root.shown.stale && root.told?.error ? "  ·  " + root.told.error : "")
        textFormat: Text.PlainText          // the error is what a program printed
        color: root.shown.stale ? Theme.role("warning") : Theme.role("text_dim")
        elide: Text.ElideRight
        maximumLineCount: 1
        font.family: Theme.font("body")
        font.hintingPreference: Font.PreferFullHinting
        font.pixelSize: 14
    }

    PopupText {
        y: root.listY
        width: parent.width
        height: root.lineHeight
        visible: root.lines.length === 0
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
        text: root.shown.known ? "Nothing waits" : "Not checked yet"
        color: Theme.role("text_dim")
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

            Repeater {
                model: ScriptModel {
                    values: root.lines.map(line => line.key)
                }

                Item {
                    id: line

                    required property string modelData       // the line's key
                    readonly property var entry: root.lineByKey[modelData] ?? null
                    readonly property bool heading: entry?.heading !== undefined
                    readonly property var update: entry?.update ?? null
                    readonly property bool security: update !== null && String(update.severity ?? "") !== ""
                    readonly property color headingInk: entry?.heading === "security" ? root.alert : Theme.color("lilac")

                    width: column.width
                    height: heading ? root.headingHeight : root.lineHeight

                    // A group's heading: its name and count, over a rule.
                    PopupText {
                        visible: line.heading
                        anchors {
                            left: parent.left
                            bottom: rule.top
                            bottomMargin: 2
                        }
                        text: (line.entry?.heading === "security" ? Theme.relabel("SECURITY") : Theme.relabel("UPDATES")) + "  " + (line.entry?.count ?? "")
                        color: line.headingInk
                        font.pixelSize: 16
                    }

                    Rectangle {
                        id: rule

                        visible: line.heading
                        anchors {
                            left: parent.left
                            right: parent.right
                            bottom: parent.bottom
                            bottomMargin: root.grout / 2
                        }
                        height: 1
                        color: line.headingInk
                        opacity: 0.5
                    }

                    // A security fix's severity, in the alert colour.
                    PopupText {
                        id: severity

                        visible: line.security
                        x: root.grout
                        width: line.security ? 62 : 0
                        anchors.verticalCenter: parent.verticalCenter
                        text: line.update?.severity ?? ""
                        textFormat: Text.PlainText
                        color: root.alert
                        elide: Text.ElideRight
                        font.pixelSize: 15
                    }

                    Text {
                        id: name

                        readonly property real room: versions.x - x - root.grout - (aur.visible ? aur.implicitWidth + root.grout : 0)

                        visible: line.update !== null
                        x: line.security ? severity.x + severity.width + root.grout : root.grout
                        anchors.verticalCenter: parent.verticalCenter
                        width: Math.max(0, Math.min(implicitWidth, room))
                        text: line.update?.name ?? ""
                        textFormat: Text.PlainText      // a package's name, as its source gives it
                        color: line.security ? Qt.lighter(root.alert, 1.15) : Theme.role("text_label")
                        elide: Text.ElideRight
                        maximumLineCount: 1
                        font.family: Theme.font("body")
                        font.hintingPreference: Font.PreferFullHinting
                        font.pixelSize: 15
                    }

                    // AUR, after the name of one from the AUR.
                    PopupText {
                        id: aur

                        visible: line.update?.source === "aur"
                        x: name.x + name.width + root.grout
                        anchors.verticalCenter: parent.verticalCenter
                        text: "AUR"
                        color: Theme.color("lilac")
                        font.pixelSize: 13
                    }

                    // The old and the new version; the new one stays in sight when they are long.
                    Text {
                        id: versions

                        visible: line.update !== null
                        anchors {
                            right: parent.right
                            rightMargin: root.grout
                            verticalCenter: parent.verticalCenter
                        }
                        width: Math.min(implicitWidth, parent.width * 0.55)
                        horizontalAlignment: Text.AlignRight
                        text: line.update === null ? "" : (line.update.old ? line.update.old + " → " : "") + (line.update.new ?? "")
                        textFormat: Text.PlainText
                        color: Theme.role("text_dim")
                        elide: Text.ElideLeft
                        maximumLineCount: 1
                        font.family: Theme.font("mono")
                        font.hintingPreference: Font.PreferFullHinting
                        font.pixelSize: 13
                    }

                    PopupText {
                        visible: line.entry?.more !== undefined
                        anchors {
                            left: parent.left
                            leftMargin: root.grout
                            verticalCenter: parent.verticalCenter
                        }
                        text: "+" + (line.entry?.more ?? 0) + " more"
                        color: Theme.role("text_dim")
                        font.pixelSize: 15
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

    // The controls: look now, and upgrade in a terminal.
    Row {
        y: root.buttonsY
        anchors.right: parent.right
        spacing: root.grout

        TitlePill {
            text: root.block?.looking ? "Checking" : "Check now"
            fill: root.block?.looking ? Theme.role("inactive") : Theme.role("focus")

            MouseArea {
                anchors.fill: parent
                enabled: root.block !== null && !root.block.looking
                onClicked: {
                    root.block.refresh(true);
                    root.keepOpen();
                }
            }
        }

        TitlePill {
            visible: (root.block?.upgradeCommand ?? "") !== ""
            text: "Upgrade"
            fill: root.shown.security > 0 ? root.alert : Theme.role("focus")

            MouseArea {
                anchors.fill: parent
                onClicked: {
                    root.block.upgrade();
                    if (!root.pinned) {
                        PopupState.hide(root.kind);
                    }
                }
            }
        }
    }
}
