import QtQuick
import QtQuick.Shapes

// A large bare screen struck at one point, laid over the screen's face. Fractures run out from
// the point of impact, a few of them far across the screen and forking on the way; rings of short
// breaks join neighbouring fractures close in, as struck glass does; and the glass at the point
// itself is dead. Away from the point there are only the long fractures and their forks: loose
// short breaks out there read as stray lines. Round the point the screen is bruised: a ragged
// blotch where it shows nothing at all, whatever lies under it, then a stain that thins out
// through a band of the wrong colour, `stain`, which by default sits across the colour wheel
// from `tone`. Nothing is drawn past the item's edges.
// `impactX` and `impactY` place the point. `size` scales the whole break. Every length, angle,
// and choice comes from `seed`, so screens with different seeds break differently.
// No fracture runs far in the directions from `calmFrom` to `calmTo`, in radians clockwise from
// pointing right (so a quarter turn is straight down): one that would is cut off where it would
// have forked, and does not fork.
Shape {
    id: root

    property color tone: "white"
    property real seed: 0.5
    property real impactX: width * 0.8
    property real impactY: height * 0.2
    property real size: 1
    property real calmFrom: 0
    property real calmTo: 0
    property color stain: Qt.hsla((tone.hslHue + 0.45) % 1, 0.7, 0.4, 1)
    readonly property real bruise: 72 * size      // how far the stain reaches
    readonly property int spokes: 11
    readonly property var breaks: build(width, height, impactX, impactY, size, seed, calmFrom, calmTo)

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

    // A run from (x, y) heading `angle`, `length` long, cut off at the item's edges. It is made
    // of straight pieces of uneven length, each kinked up to `wander` radians off `angle` itself:
    // the kinks do not add up, so the run keeps its line as a break in glass does, and never bends
    // into an arc.
    function run(x, y, angle, length, pieces, wander, key) {
        const line = [{ "x": x, "y": y, "d": 0 }];
        let gone = 0;
        for (let i = 0; i < pieces; i++) {
            const piece = length / pieces * (0.45 + 1.1 * noise(key + i * 3.1));
            const heading = angle + (noise(key + i * 7.7 + 1) - 0.5) * 2 * wander;
            let nx = x + Math.cos(heading) * piece;
            let ny = y + Math.sin(heading) * piece;
            // Stop at the glass's edge: shorten the piece to where it leaves.
            let keep = 1;
            if (nx < 0) { keep = Math.min(keep, x / (x - nx)); }
            if (nx > width) { keep = Math.min(keep, (width - x) / (nx - x)); }
            if (ny < 0) { keep = Math.min(keep, y / (y - ny)); }
            if (ny > height) { keep = Math.min(keep, (height - y) / (ny - y)); }
            keep = Math.max(0, keep);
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

    // The polyline as far as `distance` along it.
    function cut(line, distance) {
        const end = along(line, distance);
        if (!end) {
            return line;
        }
        const kept = line.filter(p => p.d < distance);
        kept.push({ "x": end.x, "y": end.y, "d": distance });
        return kept;
    }

    function points(line) {
        return line.map(p => Qt.point(p.x, p.y));
    }

    // A ragged closed outline round the point, between `near` and `far` px from it.
    function blot(cx, cy, near, far, corners, key) {
        const outline = [];
        for (let i = 0; i < corners; i++) {
            const angle = (i + 0.6 * noise(key + i * 3.7)) * 2 * Math.PI / corners;
            const reach = near + (far - near) * noise(key + i * 9.1 + 5);
            outline.push(Qt.point(Math.max(0, Math.min(width, cx + Math.cos(angle) * reach)), Math.max(0, Math.min(height, cy + Math.sin(angle) * reach))));
        }
        outline.push(outline[0]);
        return outline;
    }

    // {patch, main, minor}: the dead glass, the fractures that run far, and the rest.
    function build(w, h, cx, cy, scale, pick, quietFrom, quietTo) {
        const main = [];
        const minor = [];
        const rim = [];
        const lines = [];
        if (w <= 0 || h <= 0) {
            return { "patch": [], "main": [], "minor": [] };
        }
        for (let i = 0; i < spokes; i++) {
            const angle = (i + 0.15 + 0.7 * noise(i + 1)) * 2 * Math.PI / spokes;
            const long = noise(i + 20) > 0.62;
            const calm = angle >= quietFrom && angle <= quietTo;
            const far = long && !calm;
            const length = scale * (long ? 142 + 195 * noise(i + 40) : 38 + 70 * noise(i + 60));
            const start = scale * (6 + 7 * noise(i + 80));
            // Held inside the glass: a point of impact at an edge or corner would start some outside.
            const sx = Math.max(0, Math.min(w, cx + Math.cos(angle) * start));
            const sy = Math.max(0, Math.min(h, cy + Math.sin(angle) * start));
            let line = run(sx, sy, angle, length, long ? 3 : 2, long ? 0.16 : 0.22, 100 + i * 13);
            const forkAt = line[line.length - 1].d * (0.35 + 0.3 * noise(i + 140));
            if (long && calm) {
                line = cut(line, forkAt);
            }
            lines.push(line);
            rim.push(Qt.point(sx, sy));
            (long ? main : minor).push(points(line));
            if (far) {
                // A fork partway out.
                const from = along(line, forkAt);
                if (from) {
                    const side = noise(i + 160) < 0.5 ? -1 : 1;
                    minor.push(points(run(from.x, from.y, angle + side * (0.45 + 0.4 * noise(i + 180)), scale * (38 + 68 * noise(i + 200)), 2, 0.2, 300 + i * 17)));
                }
            }
        }
        // Rings: short breaks from one fracture to the next, at two distances close to the point.
        const rings = [18, 34];
        for (let r = 0; r < rings.length; r++) {
            for (let i = 0; i < spokes; i++) {
                if (noise(700 + r * 31 + i * 5) > 0.66 - 0.1 * r) {
                    continue;
                }
                const a = along(lines[i], scale * rings[r] * (0.85 + 0.3 * noise(800 + r * 37 + i)));
                const b = along(lines[(i + 1) % spokes], scale * rings[r] * (0.85 + 0.3 * noise(900 + r * 41 + i)));
                if (a && b) {
                    minor.push([a, b]);
                }
            }
        }
        rim.push(rim[0]);
        return { "patch": rim, "main": main, "minor": minor };
    }

    preferredRendererType: Shape.CurveRenderer

    ShapePath {      // the stain: dark at the point, thinning out through the wrong colour to nothing
        strokeColor: "transparent"
        fillGradient: RadialGradient {
            centerX: root.impactX
            centerY: root.impactY
            // Off centre by the seed, so the stain is denser to one side and no neat ring.
            focalX: centerX + (root.noise(31) - 0.5) * 0.7 * root.bruise
            focalY: centerY + (root.noise(32) - 0.5) * 0.7 * root.bruise
            centerRadius: root.bruise

            GradientStop { position: 0; color: Qt.rgba(0, 0, 0, 0.9) }
            GradientStop { position: 0.2; color: Qt.rgba(0, 0, 0, 0.6) }
            GradientStop { position: 0.4; color: Qt.alpha(root.stain, 0.26) }
            GradientStop { position: 0.8; color: Qt.alpha(Qt.lighter(root.tone, 1.3), 0.07) }
            GradientStop { position: 1; color: Qt.alpha(root.tone, 0) }
        }

        PathPolyline {
            path: root.width > 0 ? root.blot(root.impactX, root.impactY, root.bruise, root.bruise, 28, 40) : []
        }
    }

    ShapePath {      // the blotch: a ragged patch round the point that shows nothing
        strokeColor: "transparent"
        fillColor: Qt.rgba(0.01, 0.02, 0.01, 1)

        PathPolyline {
            // Many corners, none far out from the next: ragged, with no one corner jutting.
            path: root.width > 0 ? root.blot(root.impactX, root.impactY, 19 * root.size, 27 * root.size, 19, 60) : []
        }
    }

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

    ShapePath {      // the short ones, the forks, and the rings
        fillColor: "transparent"
        strokeColor: Qt.alpha(Qt.lighter(root.tone, 1.25), 0.5)
        strokeWidth: 1

        PathMultiline {
            paths: root.breaks.minor
        }
    }
}
