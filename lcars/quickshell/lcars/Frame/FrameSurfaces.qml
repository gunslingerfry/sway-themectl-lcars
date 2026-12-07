import Quickshell
import Quickshell.I3
import Quickshell.Wayland
import QtQuick
import ".."
import "../Modules"
import "../Popups"

// Everything the frame puts on one screen: three transparent spacers that reserve the
// exclusive zones, the painted frame, and the overlays owned by modules.
Scope {
    id: root

    required property var screen
    property bool artVisible: true
    property string layoutMode: "auto"   // "away" previews the single-screen frame on the leftmost screen
    readonly property bool isLeft: screen.x === Math.min(...Quickshell.screens.map(s => s.x))
    readonly property bool away: layoutMode === "away" ? isLeft : Quickshell.screens.length === 1
    readonly property bool ownsFocus: I3.focusedMonitor !== null && I3.focusedMonitor.name === screen.name
    property alias tribute: tributeModule
    property alias launcher: launcherModule

    component Spacer: PanelWindow {
        screen: root.screen
        color: "transparent"
        mask: Region {}
        exclusionMode: Quickshell.env("LCARS_NO_ZONES") === "1" ? ExclusionMode.Ignore : ExclusionMode.Normal
        WlrLayershell.layer: WlrLayer.Top
        WlrLayershell.namespace: "lcars-spacer"
    }

    Spacer {
        anchors {
            top: true
            bottom: true
            left: root.isLeft
            right: !root.isLeft
        }
        implicitWidth: Theme.geometry("W")
        exclusiveZone: Theme.geometry("W") - Theme.geometry("overlap")   // windows run `overlap` px under the frame, hiding their rounded corners
    }

    Spacer {
        anchors {
            top: true
            left: true
            right: true
        }
        implicitHeight: Theme.geometry("h")
        exclusiveZone: Theme.geometry("h") - Theme.geometry("overlap")
    }

    Spacer {
        anchors {
            bottom: true
            left: true
            right: true
        }
        implicitHeight: Theme.geometry("h")
        exclusiveZone: Theme.geometry("h") - Theme.geometry("overlap")
    }

    Wallpaper {
        screen: root.screen
        isLeft: root.isLeft
    }

    FrameArt {
        screen: root.screen
        isLeft: root.isLeft
        away: root.away
        visible: root.artVisible
        onTributeRequested: tributeModule.show()
    }

    Tribute {
        id: tributeModule

        screen: root.screen
    }

    Launcher {
        id: launcherModule

        screen: root.screen
    }

    CommandMenu {
        screen: root.screen
    }

    CalendarPopup {
        screen: root.screen
    }

    WeatherPopup {
        screen: root.screen
    }

    TodoPopup {
        screen: root.screen
    }

    AgentsPopup {
        screen: root.screen
    }

    BatteryPopup {
        screen: root.screen
    }
}
