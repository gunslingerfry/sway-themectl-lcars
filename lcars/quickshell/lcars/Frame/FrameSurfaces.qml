import Quickshell
import Quickshell.I3
import Quickshell.Wayland
import QtQuick
import ".."
import "../Modules"
import "../Popups"
import "../Sidebar"

// Everything the frame puts on one screen: three transparent spacers that reserve the
// exclusive zones (a middle screen, which has no sidebar, only the top and bottom ones), the
// painted frame, and the overlays owned by modules.
Scope {
    id: root

    required property var screen
    property bool artVisible: true
    property string layoutMode: "auto"   // "away" previews the single-screen frame on the leftmost screen
    readonly property bool isLeft: screen.x === Math.min(...Quickshell.screens.map(s => s.x))
    readonly property bool away: layoutMode === "away" ? isLeft : Quickshell.screens.length === 1
    // Neither the leftmost screen nor the rightmost, of three or more.
    readonly property bool middle: Quickshell.screens.length > 2 && !isLeft && screen.x !== Math.max(...Quickshell.screens.map(s => s.x))
    readonly property bool ownsFocus: I3.focusedMonitor !== null && I3.focusedMonitor.name === screen.name
    property alias tribute: tributeModule
    property alias launcher: launcherModule
    property alias commandMenu: commandMenuModule
    readonly property bool zones: Quickshell.env("LCARS_NO_ZONES") !== "1"
    // What other programs have reserved of this screen, in pixels of its width and its height: the
    // screen, less what the three spacers take, less what sway leaves the two probes. Another bar
    // shows here whichever started first. `measured` once sway has sized both probes.
    readonly property bool measured: across.width > 1 && down.height > 1
    readonly property var taken: ({
        "screen": screen.name,
        "width": Math.max(0, screen.width - (zones && !middle ? Theme.geometry("W") - Theme.geometry("overlap") : 0) - across.width),
        "height": Math.max(0, screen.height - (zones ? 2 * (Theme.geometry("h") - Theme.geometry("overlap")) : 0) - down.height)
    })

    component Spacer: PanelWindow {
        screen: root.screen
        color: "transparent"
        mask: Region {}
        exclusionMode: root.zones ? ExclusionMode.Normal : ExclusionMode.Ignore
        WlrLayershell.layer: WlrLayer.Top
        WlrLayershell.namespace: "lcars-spacer"
    }

    // An unseen strip one pixel thick that reserves nothing, so sway makes it as long as every bar leaves.
    component Probe: PanelWindow {
        screen: root.screen
        color: "transparent"
        mask: Region {}
        implicitWidth: 1
        implicitHeight: 1
        exclusionMode: ExclusionMode.Normal
        exclusiveZone: 0
        WlrLayershell.layer: WlrLayer.Background
        WlrLayershell.namespace: "lcars-probe"
    }

    Probe {
        id: down

        anchors {
            top: true
            bottom: true
            left: true
        }
    }

    // Keeps this screen from going idle while AwakeState.on. sway honours an inhibitor only while its
    // surface is mapped, so it sits on a probe, which stays mapped while the art is hidden.
    IdleInhibitor {
        window: down
        enabled: AwakeState.on
    }

    Probe {
        id: across

        anchors {
            top: true
            left: true
            right: true
        }
    }

    Spacer {
        visible: !root.middle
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
        middle: root.middle
    }

    FrameArt {
        screen: root.screen
        isLeft: root.isLeft
        away: root.away
        middle: root.middle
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
        id: commandMenuModule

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
    WindowsPopup { screen: root.screen }
    UpdatesPopup { screen: root.screen }
    PhonePopup { screen: root.screen }
    PipelinesPopup { screen: root.screen }

    // The moved meters card where it lies on this screen and its block is on another, fed from that
    // block; on the block's own screen the block's card draws it.
    LazyLoader {
        id: movedMeters

        readonly property var from: PopupState.origin("meters")     // a block even as the card goes, so its copy here never reads nothing

        active: from !== null && PopupState.spot("meters") !== null && from.screen !== root.screen && PopupState.showsOn("meters", root.screen)

        MeterGraphPopup {
            readonly property var source: movedMeters.from?.graphCard ?? null

            screen: root.screen
            block: movedMeters.from
            mirrored: source?.mirrored ?? false
            metric: source?.metric
            cores: source?.cores ?? []
            coreTotal: source?.coreTotal ?? 0
            temps: source?.temps ?? []
            fans: source?.fans ?? []
            fan: source?.fan ?? null
            fanHistory: source?.fanHistory
            facts: source?.facts ?? []
            sampleSeconds: source?.sampleSeconds ?? 2
            visible: true
            pinned: PopupState.isPinned("meters")
            onPinToggled: PopupState.setPinned("meters", false)
        }
    }
}
