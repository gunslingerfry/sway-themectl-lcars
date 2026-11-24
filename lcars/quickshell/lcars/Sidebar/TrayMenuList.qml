import QtQuick
import QtQuick.Layouts
import Quickshell
import ".."

// Entries of one status-notifier menu level. A submenu starts closed: its row, marked with an
// arrow, opens it inline one step in, and closes it again. Raising `folds` closes them all.
// Emits activated() after an entry has been triggered so the owner can close the menu.
ColumnLayout {
    id: root

    property var menu
    property int depth: 0
    property int folds: 0
    readonly property int rowHeight: Theme.geometry("h") - Theme.geometry("g")
    readonly property int indent: Theme.geometry("g") * 2

    signal activated()

    spacing: 0

    QsMenuOpener {
        id: opener

        menu: root.menu
    }

    Repeater {
        model: opener.children

        ColumnLayout {
            id: entry

            required property var modelData
            readonly property bool branch: entry.modelData.hasChildren
            property bool open: false

            spacing: 0
            Layout.fillWidth: true

            Connections {
                target: root

                function onFoldsChanged() {
                    entry.open = false;
                }
            }

            Rectangle {
                readonly property bool live: !entry.modelData.isSeparator && entry.modelData.enabled
                readonly property bool checked: entry.modelData.buttonType !== QsMenuButtonType.None && entry.modelData.checkState === Qt.Checked

                color: live && mouse.containsMouse ? Theme.role("hover") : Theme.color("black")
                implicitWidth: label.implicitWidth + 2 * Theme.geometry("g") + root.depth * root.indent
                implicitHeight: entry.modelData.isSeparator ? Theme.geometry("g") : root.rowHeight
                Layout.fillWidth: true

                Text {
                    id: label

                    visible: !entry.modelData.isSeparator
                    anchors {
                        left: parent.left
                        leftMargin: Theme.geometry("g") + root.depth * root.indent
                        verticalCenter: parent.verticalCenter
                    }
                    text: (entry.branch ? (entry.open ? "▾ " : "▸ ") : parent.checked ? "● " : "") + entry.modelData.text
                    color: parent.live && mouse.containsMouse ? Theme.role("text_on_color") : !parent.live ? Theme.role("text_dim") : entry.branch ? Theme.role("focus") : Theme.role("text_label")
                    font.family: Theme.displayFamily
                    font.hintingPreference: Font.PreferFullHinting
                    font.pixelSize: 18
                    font.capitalization: Font.AllUppercase
                }

                MouseArea {
                    id: mouse

                    anchors.fill: parent
                    enabled: parent.live
                    hoverEnabled: true
                    onClicked: {
                        if (entry.branch) {
                            entry.open = !entry.open;
                            return;
                        }
                        entry.modelData.triggered();
                        root.activated();
                    }
                }
            }

            Loader {
                active: entry.branch && entry.open
                // A Loader keeps its last size once switched off; hidden, it gives the layout the room back.
                visible: active
                Layout.fillWidth: true
                source: "TrayMenuList.qml"
                onLoaded: {
                    item.menu = entry.modelData;
                    item.depth = root.depth + 1;
                    item.activated.connect(root.activated);
                }
            }
        }
    }
}
