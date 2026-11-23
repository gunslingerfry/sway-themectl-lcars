pragma Singleton

import Quickshell
import Quickshell.I3
import Quickshell.Io
import QtQuick

// Window count per workspace number, read from `swaymsg -t get_tree`.
// I3.workspaces carries no window information, so the tree is re-read (debounced)
// whenever windows or workspaces change.
Singleton {
    id: root

    property var counts: ({})
    property var names: ({})     // workspace number -> its current sway name (renames leave stale entries in I3.workspaces)
    // Live workspaces straight from `swaymsg -t get_workspaces`: {number, name, output, focused, active, urgent}.
    // I3.workspaces keeps stale, pre-rename objects, so this list is the source of truth for the pills.
    property var list: []

    function parseWorkspaces(json) {
        list = JSON.parse(json).filter(w => w.num >= 0).map(w => ({
            "number": w.num,
            "name": w.name,
            "output": w.output,
            "focused": w.focused,
            "active": w.visible && !w.focused,
            "urgent": w.urgent
        }));
    }

    function countFor(workspaceNumber) {
        return counts[workspaceNumber] ?? 0;
    }

    // True when `workspace` (an I3Workspace) is the live object for its number: same name as sway reports now.
    function isCurrent(workspace) {
        const name = names[workspace.number];
        return name === undefined || name === workspace.name;
    }

    function countWindows(node) {
        const children = (node.nodes ?? []).concat(node.floating_nodes ?? []);
        if (children.length === 0) {
            return node.type === "con" || node.type === "floating_con" ? 1 : 0;
        }
        return children.reduce((sum, child) => sum + countWindows(child), 0);
    }

    function parse(json) {
        const result = {};
        const current = {};
        for (const output of JSON.parse(json).nodes ?? []) {
            for (const workspace of output.nodes ?? []) {
                if (workspace.type === "workspace" && workspace.num >= 0) {
                    result[workspace.num] = countWindows(workspace);
                    current[workspace.num] = workspace.name;
                }
            }
        }
        counts = result;
        names = current;
    }

    Timer {
        id: debounce

        interval: 150
        onTriggered: {
            tree.running = true;
            workspaces.running = true;
        }
    }

    Process {
        id: workspaces

        command: ["swaymsg", "-t", "get_workspaces"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    root.parseWorkspaces(text);
                } catch (e) {
                    console.warn("SwayTree: unreadable workspaces: " + e);
                }
            }
        }
    }

    Process {
        id: tree

        command: ["swaymsg", "-t", "get_tree"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    root.parse(text);
                } catch (e) {
                    console.warn("SwayTree: unreadable tree: " + e);
                }
            }
        }
    }

    I3IpcListener {
        subscriptions: ["window", "workspace"]
        onIpcEvent: event => {
            if (event.type === "window" && !["new", "close", "move"].includes(JSON.parse(event.data).change)) {
                return;
            }
            debounce.restart();
        }
    }

    Component.onCompleted: debounce.start()
}
