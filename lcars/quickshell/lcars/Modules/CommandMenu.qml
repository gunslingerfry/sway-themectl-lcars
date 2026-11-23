import Quickshell
import Quickshell.Wayland
import QtQuick
import "../Launcher"
import ".."
import "../Launcher/Ranking.js" as Ranking

// The open command menu (see Menus) when it is open on this screen: its entries in the launcher's card,
// narrowed as you type. The keys are the launcher's: Up, Down, Tab, and Enter choose, as does a click;
// Escape, a click outside the card, or the keyboard going elsewhere closes it. A menu that cannot run
// says which program it needs in place of its entries.
FocusOverlay {
    id: root

    // The menu open on this screen, or "". Set by follow(), not bound: showing the window announces its
    // `screen` again, and a binding that reads `screen` would loop.
    property string name: ""
    readonly property var menu: Menus.menus[name] ?? null
    readonly property bool ready: menu !== null && Menus.ready(menu)
    readonly property var docs: ready ? Ranking.index(menu.entries) : []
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
        notice: root.ready ? "NO MATCHES" : (root.menu?.needs ?? "").toUpperCase() + " IS NOT INSTALLED"
        cardWidth: 560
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
