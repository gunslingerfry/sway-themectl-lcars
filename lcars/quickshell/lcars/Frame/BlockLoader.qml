import QtQuick
import Quickshell
import ".."
import "Blocks.js" as Blocks
import "Rows.js" as Rows

// One block of a layout, loaded from its file (Frame/Blocks.js) with its argument, and with `tint`
// as its colour. A block of the user's own takes its colour and its argument only if it has the
// properties for them. Its host places and sizes it.
// `present` is false while the block cannot show: its file is missing or did not load, or it says
// it is not `available`, or it is left out for being quiet. An entry marked "~" leaves its block
// out once the block has been `quiet` for the `quiet.after` token, or at once when it loads quiet,
// and brings it back as soon as it is not. `need` is the height the block asks for.
// The block can be pulled to another place (Frame/PullGrip.qml) once its host says where it stands
// in its layout (`at`); `pullSource` is the item left dimmed in its old place meanwhile.
Loader {
    id: loader

    required property var member      // a parsed member of a layout's list (Frame/Rows.js)
    required property string layout   // the layout that lists it, for the log
    property color tint
    readonly property var meta: Blocks.describe(member.name)
    // Marked "~" and not hidden: it then follows its block's `quiet`.
    readonly property bool hushes: member.hush === true && !member.hidden
    readonly property bool quiet: hushes && item?.quiet === true
    // Left out for being quiet: quiet for `quiet.after`, or quiet when it loaded. A block that
    // polls only while visible also polls while this is true, to learn when to come back.
    property bool hushed: false
    readonly property bool present: status !== Loader.Error && (item?.available ?? true) && !hushed
    readonly property real need: item ? item.implicitHeight : 0
    property var at: null                   // where it stands in its layout: { entry, member } (Rows.locate())
    property Item pullSource: loader

    opacity: Pull.source === loader ? 0.4 : 1

    onQuietChanged: {
        if (!quiet) {
            hush.stop();
            hushed = false;
        } else if (!hushed) {
            hush.restart();
        }
    }
    Component.onCompleted: {
        const props = {};
        if (meta.argProperty && member.arg) {
            props[meta.argProperty] = member.arg;
        }
        setSource(meta.source, props);
    }
    onLoaded: {
        const target = meta.color ?? "fill";
        if (!meta.own || target in item) {
            item[target] = Qt.binding(() => loader.tint);
        }
        if (meta.own && member.arg && "arg" in item) {
            item.arg = member.arg;      // with no colon, the block keeps its own
        }
        hush.stop();
        hushed = quiet;
    }
    onStatusChanged: {
        if (status === Loader.Error) {
            console.warn("BlockLoader: no block '" + member.name + "' in " + layout + ": " + meta.source.slice(3) + " did not load");
        }
    }

    PullGrip {
        layout: loader.layout
        at: loader.at
        member: loader.member
        block: loader.item
        source: loader.pullSource
        tint: loader.tint
        screen: loader.QsWindow.window?.screen ?? null
    }

    Timer {
        id: hush

        interval: Rows.quietAfter(Theme.lookup("quiet", "after", null))
        onTriggered: loader.hushed = loader.quiet
    }
}
