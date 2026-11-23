import Quickshell.Io
import QtQuick

// Finds which of `programs` are on PATH. check() looks them up in one sh process; `found` then
// maps each program asked about to true or false. A check asked for while one runs follows it.
Process {
    id: root

    property var programs: []
    property var found: ({})
    property bool again: false

    // Whether every program named by `needs`, a name or a list of names, was found. An empty
    // `needs` is always met.
    function has(needs) {
        const names = Array.isArray(needs) ? needs : (needs ? [needs] : []);
        return names.every(name => found[name] === true);
    }

    function check() {
        if (running) {
            again = true;
            return;
        }
        running = programs.length > 0;
    }

    command: ["sh", "-c", "for p; do if command -v \"$p\" >/dev/null; then echo \"1 $p\"; else echo \"0 $p\"; fi; done", "sh"].concat(programs)
    stdout: StdioCollector {
        onStreamFinished: {
            const next = Object.assign({}, root.found);
            text.split("\n").forEach(line => {
                if (line.length > 2) {
                    next[line.slice(2)] = line[0] === "1";
                }
            });
            root.found = next;
        }
    }
    onExited: {
        if (again) {
            again = false;
            check();
        }
    }
}
