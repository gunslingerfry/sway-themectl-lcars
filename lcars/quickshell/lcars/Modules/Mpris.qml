import Quickshell.Services.Mpris as Media
import QtQuick
import Quickshell
import QtQuick.Layouts
import "../Frame"
import ".."

// Now-playing block. Shows the first playing player, else the first paused one that has a title,
// and collapses (visible false) when there is none.
// Click toggles play/pause; wheel up/down skips to the next/previous track.
// Art, state glyph and text are laid out from the inner end of the frame outward.
Block {
    id: root

    readonly property int artSize: 24
    readonly property int wheelStep: 120
    readonly property var candidates: Media.Mpris.players.values.filter(
        p => p.trackTitle.length > 0 && (p.isPlaying || p.playbackState === Media.MprisPlaybackState.Paused))
    readonly property var player: candidates.find(p => p.isPlaying) ?? candidates[0] ?? null
    readonly property string track: player ? [player.trackTitle, player.trackArtist].filter(s => s.length > 0).join(" – ") : ""
    property real wheelRemainder: 0

    visible: player !== null
    hoverable: true
    flickers: Theme.conduit         // its plate is a small screen: it stutters now and then like the rest
    implicitHeight: Theme.geometry("h")
    onClicked: {
        if (player && player.canTogglePlaying) {
            player.togglePlaying();
        }
    }
    onWheel: delta => {
        wheelRemainder += delta;
        if (Math.abs(wheelRemainder) < wheelStep) {
            return;
        }
        const forward = wheelRemainder > 0;
        wheelRemainder = 0;
        if (forward && player?.canGoNext) {
            player.next();
        } else if (!forward && player?.canGoPrevious) {
            player.previous();
        }
    }

    // Conduit themes: the player sits on a plate, since its text would be lost against the ducts.
    Rectangle {
        id: plate

        readonly property real span: Math.min(parent.width, root.artSize + glyph.implicitWidth + trackText.implicitWidth + 4 * root.padding)

        // Never narrower than `least`, so it does not change size with every short track name.
        readonly property real least: Math.min(parent.width, 420)

        visible: Theme.conduit
        x: root.mirrored ? 0 : parent.width - width
        y: 1
        width: Math.max(span, least)
        height: parent.height - 2
        color: Qt.rgba(root.tone.r * 0.22 * root.lit, root.tone.g * 0.22 * root.lit, root.tone.b * 0.22 * root.lit, 1)
        border.width: 1
        border.color: Qt.lighter(root.tone, 1 + 0.8 * root.lit)
    }

    // Conduit themes lay the player out inside its plate, art first and the track name pushed to the
    // right end, so the name always runs into the crack there.
    RowLayout {
        id: row

        x: (Theme.conduit ? plate.x : 0) + root.padding
        width: (Theme.conduit ? plate.width : parent.width) - 2 * root.padding
        height: parent.height
        spacing: root.padding
        layoutDirection: Theme.conduit || root.mirrored ? Qt.LeftToRight : Qt.RightToLeft

        Rectangle {
            Layout.preferredWidth: root.artSize
            Layout.preferredHeight: root.artSize
            Layout.alignment: Qt.AlignVCenter
            color: Theme.color("slate")

            Image {
                anchors.fill: parent
                source: root.player ? root.player.trackArtUrl : ""
                visible: status === Image.Ready
                asynchronous: true
                fillMode: Image.PreserveAspectCrop
                sourceSize: Qt.size(root.artSize, root.artSize)
            }
        }

        Text {
            id: glyph

            Layout.alignment: Qt.AlignVCenter
            text: root.player && root.player.isPlaying ? "\uf04b" : "\uf04c"
            color: Theme.blockInk
            font.family: Theme.nerdFamily
            font.pixelSize: 12
            font.hintingPreference: Font.PreferFullHinting
            renderType: Text.NativeRendering
        }

        Text {
            id: trackText

            Layout.fillWidth: true
            Layout.alignment: Theme.conduit ? Qt.AlignVCenter : Qt.AlignBottom
            text: root.track
            textFormat: Text.PlainText      // a track's name comes from its player, and is never markup
            horizontalAlignment: Theme.conduit || !root.mirrored ? Text.AlignRight : Text.AlignLeft
            elide: Theme.conduit || !root.mirrored ? Text.ElideLeft : Text.ElideRight
            color: Theme.blockInk
            font.family: Theme.displayFamily
            font.pixelSize: Math.min(20, Math.round(Theme.geometry("h") * 0.72))
            font.capitalization: Font.AllUppercase
            font.hintingPreference: Font.PreferFullHinting
            renderType: Text.NativeRendering
        }
    }

    // Its screen is cracked at the right end, like workspace 0.
    ScreenCrack {
        visible: Theme.conduit
        x: plate.x
        y: plate.y
        width: plate.width
        height: plate.height
        tone: root.tone
        seed: 0.81
    }
}
