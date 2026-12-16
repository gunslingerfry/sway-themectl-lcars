import Quickshell
import Quickshell.Io
import QtQuick
import "../Frame"
import ".."

// A thin bar of icon buttons, each running a command. The block's title names the button under
// the pointer.
//
// The built-in buttons take screenshots with grimshot (saved where grimshot saves, and copied), and start
// and stop a screen recording of an area (bin/lcars-record, with wf-recorder and slurp).
// A button whose program is missing is left out, and with no button left the block is hidden.
//
// To add your own, put actions.json in your sway-themectl overlay, beside where theme.toml would
// be: ~/.config/sway-themectl/lcars/actions.json reaches every lcars theme. The bar reads it as
// ~/.config/themes/active/actions.json, again whenever it changes and after a theme switch. It holds
//   { "add": [ ACTION, ... ] }   buttons that follow the built-in ones, or
//   [ ACTION, ... ]              buttons that replace them.
// An ACTION is an object with these keys:
//   "icon"     a glyph of the theme's Nerd Font, such as "\uf120" (JSON's \u escape works)
//   "label"    the title shown while the pointer is on the button
//   "command"  what a click runs, detached, as a list of words: ["foot", "-e", "htop"]. It is not
//              a shell line; for one, use ["sh", "-c", "..."]
//   "needs"    optional: a program, or a list of programs, that must be on PATH for the button to
//              be shown. They are looked up once each time the list loads.
//   "active"   optional, for an action that stays in progress: { "watch": [...], "icon": "...",
//              "label": "..." }. The bar keeps the `watch` command running; it prints a line
//              whenever the state may have changed, "0" for idle and anything else for in
//              progress. Meanwhile the button shows the active icon and label in the urgent
//              colour. A click runs `command` in either state, so the command does the toggling.
// For example, a button that opens a terminal running htop, shown only where foot is installed:
//   { "add": [ { "icon": "\uf080", "label": "Processes", "command": ["foot", "htop"], "needs": ["foot", "htop"] } ] }
Block {
    id: root

    readonly property string bin: Quickshell.env("HOME") + "/.config/themes/active/bin/"
    readonly property var defaults: [
        shot("\uf125", "Shot area", "area"),
        shot("\uf2d0", "Shot window", "window"),
        shot("\uf108", "Shot output", "output"),
        shot("\uf24d", "Shot all screens", "screen"),
        {
            "icon": "\uf03d",
            "label": "Record area",
            "command": [bin + "lcars-record"],
            "needs": ["wf-recorder", "slurp"],
            "active": {
                "watch": [bin + "record-state"],
                "icon": "\uf04d",
                "label": "Stop recording"
            }
        }
    ]
    property var actions: defaults
    // The actions whose programs were all found.
    readonly property var shown: actions.filter(action => checker.has(action.needs))
    property Item hovered: null
    readonly property Item lineItem: buttons   // its first line of buttons, on a strip
    readonly property int iconSize: 22
    readonly property int buttonWidth: iconSize + padding

    function shot(icon, label, target) {
        return {
            "icon": icon,
            "label": label,
            "command": ["grimshot", "--notify", "savecopy", target],
            // grimshot picks an area or a window with slurp
            "needs": target === "area" || target === "window" ? ["grimshot", "slurp"] : "grimshot"
        };
    }

    // Every program the actions need, once each.
    function programsOf(list) {
        const names = [];
        list.forEach(action => [].concat(action.needs ?? []).forEach(name => {
            if (name && !names.includes(name)) {
                names.push(name);
            }
        }));
        return names;
    }

    function use(list) {
        actions = list;
        checker.check();
    }

    label: hovered ? hovered.label : "Actions"
    available: shown.length > 0     // no buttons, no block
    implicitHeight: padding + Math.max(iconSize, buttons.implicitHeight) + padding + labelHeight

    ProgramCheck {
        id: checker

        programs: root.programsOf(root.actions)
        Component.onCompleted: check()
    }

    FileView {
        id: file

        path: Quickshell.env("HOME") + "/.config/themes/active/actions.json"
        watchChanges: true
        printErrors: false      // the file is optional; without it the built-in set stands
        onFileChanged: reload()
        onLoaded: {
            try {
                const parsed = JSON.parse(text());
                if (Array.isArray(parsed)) {
                    root.use(parsed.length > 0 ? parsed : root.defaults);
                } else {
                    root.use(root.defaults.concat(Array.isArray(parsed.add) ? parsed.add : []));
                }
            } catch (e) {
                console.warn("Actions: actions.json is neither a JSON list nor { \"add\": [...] }: " + e);
                root.use(root.defaults);
            }
        }
        onLoadFailed: root.use(root.defaults)
    }

    // A theme switch retargets `active`, which the file watch does not see.
    Connections {
        target: Theme

        function onRevisionChanged() {
            file.reload();
        }
    }

    // Buttons that do not fit on one row wrap onto the next. A mirrored block keeps them in order
    // and against its outer edge.
    Flow {
        id: buttons

        readonly property real needed: root.shown.length * (root.buttonWidth + spacing) - spacing

        x: root.mirrored ? parent.width - root.padding - width : root.padding
        y: root.padding
        width: Math.max(0, Math.min(parent.width - 2 * root.padding, needed))
        spacing: root.padding

        Repeater {
            model: root.shown

            Item {
                id: button

                required property var modelData
                required property int index
                readonly property var whileActive: modelData.active ?? null
                property bool active: false
                readonly property string icon: active && whileActive.icon ? whileActive.icon : modelData.icon
                readonly property string label: active && whileActive.label ? whileActive.label : modelData.label

                width: root.buttonWidth
                height: root.iconSize

                Process {       // the action's watch, kept running for as long as the button exists
                    command: button.whileActive?.watch ?? []
                    running: command.length > 0
                    stdout: SplitParser {
                        onRead: line => button.active = line.trim() !== "0"
                    }
                    onRunningChanged: {
                        if (!running) {
                            button.active = false;
                        }
                    }
                }

                Text {
                    anchors.centerIn: parent
                    text: button.icon
                    color: button.active ? Theme.role("urgent") : Theme.blockInk
                    opacity: mouse.containsMouse || button.active ? 1 : 0.7
                    font.family: Theme.nerdFamily
                    font.pixelSize: root.iconSize - 4
                }

                MouseArea {
                    id: mouse

                    anchors.fill: parent
                    hoverEnabled: true
                    onEntered: root.hovered = button
                    onExited: if (root.hovered === button) root.hovered = null
                    onClicked: Quickshell.execDetached(button.modelData.command)
                }
            }
        }
    }
}
