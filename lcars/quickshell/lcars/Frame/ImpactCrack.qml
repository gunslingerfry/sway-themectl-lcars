import QtQuick
import QtQuick.Shapes

// A large bare screen struck at one point, laid over the screen's face. Fractures run out from
// the point of impact, a few of them far across the screen and forking on the way; rings of short
// breaks join neighbouring fractures close in, as struck glass does; and the glass at the point
// itself is dead. Nothing is drawn past the item's edges.
// `impactX` and `impactY` place the point. `size` scales the whole break. Every length, angle,
// and choice comes from `seed`, so screens with different seeds break differently.
Shape {
    id: root

    property color tone: "white"
    property real seed: 0.5
    property real impactX: width * 0.8
    property real impactY: height * 0.2
    property real size: 1
    readonly property int spokes: 11
    readonly property var breaks: build(width, height, impactX, impactY, size, seed)

    function noise(n) {
        const v = Math.sin(n * 12.9898 + seed * 78.233) * 43758.5453;
        return v - Math.floor(v);
    }

    // The point `distance` along a polyline of {x, y, d} points, d being the distance run so far.
    function along(line, distance) {
        for (let i = 1; i < line.length; i++) {
            if (line[i].d >= distance) {
                const t = (distance - line[i - 1].d) / Math.max(0.001, line[i].d - line[i - 1].d);
                return Qt.point(line[i - 1].x + (line[i].x - line[i - 1].x) * t, line[i - 1].y + (line[i].y - line[i - 1].y) * t);
            }
        }
        return null;
    }

    // A jagged run from (x, y) heading `angle`, `length` long, cut off at the item's edges.
    function run(x, y, angle, length, pieces, wander, key) {
        const line = [{ "x": x, "y": y, "d": 0 }];
        let heading = angle;
        let gone = 0;
        for (let i = 0; i < pieces; i++) {
            const piece = length / pieces * (0.6 + 0.8 * noise(key + i * 3.1));
            heading += (noise(key + i * 7.7 + 1) - 0.5) * 2 * wander;
            let nx = x + Math.cos(heading) * piece;
            let ny = y + Math.sin(heading) * piece;
            // Stop at the glass's edge: shorten the piece to where it leaves.
            let keep = 1;
            if (nx < 0) { keep = Math.min(keep, x / (x - nx)); }
            if (nx > width) { keep = Math.min(keep, (width - x) / (nx - x)); }
            if (ny < 0) { keep = Math.min(keep, y / (y - ny)); }
            if (ny > height) { keep = Math.min(keep, (height - y) / (ny - y)); }
            nx = x + (nx - x) * keep;
            ny = y + (ny - y) * keep;
            gone += piece * keep;
            line.push({ "x": nx, "y": ny, "d": gone });
            x = nx;
            y = ny;
            if (keep < 1) {
                break;
            }
        }
        return line;
    }

    function points(line) {
        return line.map(p => Qt.point(p.x, p.y));
    }

    // {patch, main, minor, fine}: the dead glass, then the fractures by weight.
    function build(w, h, cx, cy, scale, pick) {
        const main = [];
        const minor = [];
        const fine = [];
        const rim = [];
        const lines = [];
        if (w <= 0 || h <= 0) {
            return { "patch": [], "main": [], "minor": [], "fine": [] };
        }
        for (let i = 0; i < spokes; i++) {
            const angle = (i + 0.15 + 0.7 * noise(i + 1)) * 2 * Math.PI / spokes;
            const far = noise(i + 20) > 0.62;
            const length = scale * (far ? 190 + 260 * noise(i + 40) : 38 + 70 * noise(i + 60));
            const start = scale * (6 + 7 * noise(i + 80));
            const sx = cx + Math.cos(angle) * start;
            const sy = cy + Math.sin(angle) * start;
            const line = run(sx, sy, angle, length, far ? 6 : 3, far ? 0.2 : 0.3, 100 + i * 13);
            lines.push(line);
            rim.push(Qt.point(sx, sy));
            (far ? main : minor).push(points(line));
            if (far) {
                // A fork partway out, and a hairline off the fork.
                const reach = line[line.length - 1].d;
                const from = along(line, reach * (0.35 + 0.3 * noise(i + 140)));
                if (from) {
                    const side = noise(i + 160) < 0.5 ? -1 : 1;
                    const fork = run(from.x, from.y, angle + side * (0.45 + 0.4 * noise(i + 180)), scale * (50 + 90 * noise(i + 200)), 3, 0.25, 300 + i * 17);
                    minor.push(points(fork));
                    const tip = along(fork, fork[fork.length - 1].d * 0.6);
                    if (tip) {
                        fine.push(points(run(tip.x, tip.y, angle - side * (0.6 + 0.5 * noise(i + 220)), scale * (22 + 40 * noise(i + 240)), 2, 0.3, 500 + i * 19)));
                    }
                }
            }
        }
        // Rings: short breaks from one fracture to the next, at a few distances from the point.
        const rings = [18, 34, 58, 92];
        for (let r = 0; r < rings.length; r++) {
            for (let i = 0; i < spokes; i++) {
                if (noise(700 + r * 31 + i * 5) > 0.66 - 0.1 * r) {
                    continue;
                }
                const a = along(lines[i], scale * rings[r] * (0.85 + 0.3 * noise(800 + r * 37 + i)));
                const b = along(lines[(i + 1) % spokes], scale * rings[r] * (0.85 + 0.3 * noise(900 + r * 41 + i)));
                if (a && b) {
                    (r < 2 ? minor : fine).push([a, b]);
                }
            }
        }
        rim.push(rim[0]);
        return { "patch": rim, "main": main, "minor": minor, "fine": fine };
    }

    preferredRendererType: Shape.CurveRenderer

    ShapePath {      // the dead glass at the point of impact
        strokeWidth: 1
        strokeColor: Qt.alpha(root.tone, 0.3)
        fillColor: Qt.rgba(0.01, 0.02, 0.01, 1)

        PathPolyline {
            path: root.breaks.patch
        }
    }

    ShapePath {      // the fractures that run far
        fillColor: "transparent"
        strokeColor: Qt.alpha(Qt.lighter(root.tone, 1.4), 0.78)
        strokeWidth: 1
        joinStyle: ShapePath.MiterJoin

        PathMultiline {
            paths: root.breaks.main
        }
    }

    ShapePath {      // the short ones, their forks, and the inner rings
        fillColor: "transparent"
        strokeColor: Qt.alpha(Qt.lighter(root.tone, 1.25), 0.5)
        strokeWidth: 1

        PathMultiline {
            paths: root.breaks.minor
        }
    }

    ShapePath {      // hairlines and the outer rings
        fillColor: "transparent"
        strokeColor: Qt.alpha(Qt.lighter(root.tone, 1.1), 0.28)
        strokeWidth: 1

        PathMultiline {
            paths: root.breaks.fine
        }
    }
}
