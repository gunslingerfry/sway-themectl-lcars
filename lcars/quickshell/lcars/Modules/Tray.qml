import Quickshell
import Quickshell.Io
import QtQuick
import Quickshell.Services.SystemTray
import "../Frame"
import "../Sidebar"
import ".."

// Status-notifier icons wrapped inside a block. A few known applications get an LCARS badge in the
// theme's colours (the rules in TrayIcons.js); any other icon is redrawn in the block's ink.
//
// Your own rules go in tray.json in your sway-themectl overlay, beside where theme.toml would be:
// ~/.config/sway-themectl/lcars/tray.json reaches every lcars theme. The block reads it as
// ~/.config/themes/active/tray.json, again whenever it changes and after a theme switch. It is a
// list of rules in the shape of the built-in ones, tried before them, first match wins:
//   [ { "badge": "chat", "keywords": ["signal"] }, { "badge": "", "keywords": ["steam"] } ]
// A keyword matches anywhere in the item's id or title, ignoring case. `badge` names one of the
// set's badges (TrayIcons.js) or an SVG of your own in the overlay's assets/tray/, without the
// extension. "" keeps that application's own icon in its own colours.
Block {
    id: root

    // One icon's menu at a time: an icon says so before it opens its menu, and every other icon
    // closes its own. With no icon, as on a click that opens no menu, every menu closes.
    signal menuOpening(Item icon)

    onClicked: menuOpening(null)

    property var rules: []
    readonly property Item lineItem: icons     // its first line of icons, on a strip

    FontMetrics {
        id: labelMetrics

        font.family: Theme.displayFamily
        font.hintingPreference: Font.PreferFullHinting
        font.pixelSize: root.labelSize
    }

    label: "TRAY"
    quiet: SystemTray.items.values.length === 0
    implicitHeight: icons.implicitHeight + labelMetrics.height + 2 * padding

    FileView {
        id: file

        path: Quickshell.env("HOME") + "/.config/themes/active/tray.json"
        watchChanges: true
        printErrors: false      // the file is optional
        onFileChanged: reload()
        onLoaded: {
            try {
                const parsed = JSON.parse(text());
                if (!Array.isArray(parsed)) {
                    throw new Error("not a list");
                }
                root.rules = parsed;
            } catch (e) {
                console.warn("Tray: tray.json is not a JSON list of { \"badge\", \"keywords\" } rules: " + e);
                root.rules = [];
            }
        }
        onLoadFailed: root.rules = []
    }

    // A theme switch retargets `active`, which the file watch does not see.
    Connections {
        target: Theme

        function onRevisionChanged() {
            file.reload();
        }
    }

    Flow {
        id: icons

        x: root.padding
        y: root.padding
        width: parent.width - 2 * root.padding
        spacing: root.padding

        Repeater {
            model: SystemTray.items

            TrayIcon {
                mirrored: root.mirrored
                rules: root.rules
                host: root
            }
        }
    }
}
