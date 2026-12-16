import Quickshell.Io
import QtQuick
import "../Frame"
import "../Sidebar"
import "DiskMounts.js" as DiskMounts
import ".."

// Mounted filesystems with usage meters, refreshed every 30 seconds. Height follows the row count.
// A click swaps every row's readout between used percent and used / size; another swaps back.
// On a strip it shows the fullest filesystem and its level.
Block {
    id: root

    property var mounts: []
    property bool amounts: false
    readonly property var fullest: mounts.reduce((most, mount) => most === null || mount.percent > most.percent ? mount : most, null)
    readonly property string line: fullest ? fullest.target + " " + fullest.percent + "%" : Theme.relabel(label) + " --"
    readonly property real level: fullest ? fullest.percent : NaN

    label: "Disks"
    hoverable: true
    cracked: true                 // conduit themes: this screen is always broken
    onClicked: amounts = !amounts
    implicitHeight: 2 * padding + rows.implicitHeight + (rows.visible ? padding : 0) + labelHeight

    Timer {
        interval: 30000
        running: root.visible
        repeat: true
        triggeredOnStart: true
        onTriggered: poll.running = true
    }

    Process {
        id: poll

        command: ["findmnt", "-rno", "TARGET,FSTYPE,SIZE,USED,USE%,SOURCE", "-t", "ext4,btrfs,xfs,vfat,exfat,ntfs,ntfs3,f2fs"]
        stdout: StdioCollector {
            onStreamFinished: root.mounts = DiskMounts.parse(text)
        }
    }

    Column {
        id: rows

        visible: root.mounts.length > 0
        spacing: root.padding
        anchors {
            top: parent.top
            left: parent.left
            right: parent.right
            margins: root.padding
        }

        Repeater {
            model: root.mounts

            DiskRow {
                required property var modelData

                width: rows.width
                target: modelData.target
                percent: modelData.percent
                used: modelData.used
                size: modelData.size
                amounts: root.amounts
            }
        }
    }
}
