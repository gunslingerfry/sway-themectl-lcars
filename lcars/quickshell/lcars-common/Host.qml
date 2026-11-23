// Canonical copy shared by every LCARS config through symlinks (bin/sync-common.sh). Edit only this file.
pragma Singleton

import Quickshell
import Quickshell.Io
import QtQuick

// The machine's host name, as the kernel has it. What the frames show for it is Theme.hostName().
Singleton {
    id: root

    property string name: ""

    FileView {
        path: "/proc/sys/kernel/hostname"
        onLoaded: root.name = text().trim()
    }
}
