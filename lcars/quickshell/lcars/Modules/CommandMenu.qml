import Quickshell
import Quickshell.Wayland
import QtQuick
import "../Launcher"
import ".."
import "../Launcher/Ranking.js" as Ranking

// The open command menu (see Menus) when it is open on this screen: its entries in the launcher's card,
// narrowed as you type. The keys are the launcher's: Up, Down, Tab, and Enter choose, as does a click;
// Escape, a click outside the card, or the keyboard going elsewhere closes it. In place of its
// entries, a menu that cannot run says which program it lacks, one still reading its entries says
// so, and one with none says that in its own words.
FocusOverlay {
    id: root

    // The menu open on this screen, or "". Set by follow(), not bound: showing the window announces its
    // `screen` again, and a binding that reads `screen` would loop.
    property string name: ""
    readonly property var menu: Menus.menus[name] ?? null
    readonly property string lacking: menu ? Menus.lacking(menu) : ""
    readonly property bool ready: menu !== null && lacking === ""
    readonly property var entries: ready ? Menus.entriesOf(name) : []
    readonly property var docs: Ranking.index(entries)
    readonly property var results: Ranking.filter(docs, panel.text)

    function follow() {
        name = Menus.screen === screen ? Menus.shown : "";
    }

    shown: menu !== null
    WlrLayershell.namespace: "lcars-menu"

    onDismissed: Menus.close(name)
    onNameChanged: panel.text = ""
    onVisibleChanged: {
        if (visible) {
            panel.focusInput();
        }
    }

    Connections {
        target: Menus

        function onShownChanged() {
            root.follow();
        }

        function onScreenChanged() {
            root.follow();
        }
    }

    LauncherPanel {
        id: panel

        active: root.shown
        prompt: root.menu?.prompt ?? ""
        notice: !root.ready ? root.lacking.toUpperCase() + " IS NOT INSTALLED"
            : root.entries.length > 0 ? "NO MATCHES"
            : Menus.busy(root.name) ? "READING"
            : root.menu?.empty ?? "NOTHING HERE"
        cardWidth: root.menu?.width ?? 560
        strike: root.menu?.strike ?? ({})
        x: root.centreX - width / 2
        y: root.centreY - height / 2
        results: root.results
        onLaunched: result => {
            if (result) {
                Menus.run(result.entry);
            }
        }
        onCancelled: Menus.close(root.name)
    }
}
