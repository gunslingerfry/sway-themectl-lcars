import QtQuick
import QtQuick.Shapes
import ".."

// Hairline theme: the strip down a panel's left side, as the frame's popup cards draw it: a
// hairline at track opacity with a tick every 8 px, longer every fourth, kept `clear` px from each
// end so it stays off the corner brackets. New in this theme; it has no base file.
Shape {
    id: root

    property color tone: Theme.role("frame_primary")
    property int clear: Theme.lookup("hairline", "bracket", 12) + 6
    readonly property real lineX: Math.round(width * 0.6) + 0.5

    preferredRendererType: Shape.CurveRenderer

    ShapePath {
        fillColor: "transparent"
        strokeColor: Qt.alpha(root.tone, Theme.lookup("hairline", "track", 0.24))
        strokeWidth: 1
        capStyle: ShapePath.FlatCap

        PathMultiline {
            paths: {
                const top = root.clear;
                const bottom = root.height - root.clear;
                if (bottom <= top) {
                    return [];
                }
                const out = [[Qt.point(root.lineX, top), Qt.point(root.lineX, bottom)]];
                for (let y = top + 4, i = 0; y < bottom - 3; y += 8, i++) {
                    const length = i % 4 === 0 ? 7 : 4;
                    out.push([Qt.point(root.lineX - length, Math.round(y) + 0.5), Qt.point(root.lineX, Math.round(y) + 0.5)]);
                }
                return out;
            }
        }
    }
}
