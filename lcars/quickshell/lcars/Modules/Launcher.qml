import Quickshell
import Quickshell.Wayland
import QtQuick
import "../Launcher"
import ".."
import "../Launcher/Ranking.js" as Ranking

// Application launcher on one screen: a search pill over a ranked list of desktop entries, centred in a
// full-screen transparent overlay so that a click outside closes it. Only the owner decides which screen
// shows it. Keyboard focus is exclusive while shown, and nothing is indexed or ranked while hidden.
// The query is ranked once per change; the list resets to the frecent entries whenever it is hidden.
FocusOverlay {
    id: root

    readonly property string query: panel.text
    property var docs: []
    property var results: []

    function show() {
        if (!shown) {
            reindex();
            shown = true;
            rank();
        }
    }

    function hide() {
        shown = false;
        panel.text = "";
        docs = [];
        results = [];
    }

    function setQuery(text) {
        panel.text = text;
    }

    function launch(result) {
        if (!result) {
            return;
        }
        Frecency.record(result.id);
        result.entry.execute();
        hide();
    }

    function reindex() {
        docs = Ranking.index(DesktopEntries.applications.values);
    }

    function rank() {
        results = Ranking.rank(docs, query, Frecency.records, Date.now());
    }

    WlrLayershell.namespace: "lcars-launcher"

    onDismissed: hide()
    onQueryChanged: {
        if (shown) {
            rank();
        }
    }
    onVisibleChanged: {
        if (visible) {
            panel.focusInput();
        }
    }

    Connections {
        target: Frecency
        enabled: root.shown

        function onRecordsChanged() {
            root.rank();
        }
    }

    Connections {
        target: DesktopEntries.applications
        enabled: root.shown

        function onValuesChanged() {
            root.reindex();
            root.rank();
        }
    }

    LauncherPanel {
        id: panel

        active: root.shown
        x: root.centreX - width / 2
        y: root.centreY - height / 2
        results: root.results
        onLaunched: result => root.launch(result)
        onCancelled: root.hide()
    }
}
