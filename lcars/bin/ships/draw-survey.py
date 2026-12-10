#!/usr/bin/env python3
"""Draw a terrain survey as an SVG on stdout: contour lines over a made-up landscape, a thin
reticle ring over one hill, tick scales along two edges, and a bracket at each corner.

Usage: draw-survey.py [--line COLOR] [--accent COLOR] [--pale COLOR] > survey.svg

--line is the contours and scales, --accent the reticle, --pale the spot heights. The 1800x1000
canvas has a transparent background and no text; the contours fade out towards its edges. The
landscape comes from a fixed seed, so the SVG is the same on every run.
"""
import argparse
import math
import random
import re

WIDTH, HEIGHT = 1800, 1000
STEP = 8                        # grid pitch the contours are traced on, px
LEVELS = 22                     # contour lines between the lowest and highest ground
INDEX_EVERY = 5                 # every fifth contour is an index contour, drawn heavier
RETICLE = (1035.0, 430.0, 190.0)    # centre x, centre y, radius
MARGIN = 60                     # the corner brackets and scales stand this far in


def colour(text):
    if not re.fullmatch(r"#[0-9a-fA-F]{6}", text):
        raise argparse.ArgumentTypeError("expected #rrggbb, got %r" % text)
    return text.lower()


def landscape(seed=4211):
    """The ground: a few hills and hollows, and a gentle swell across it, as a function of px."""
    rng = random.Random(seed)
    bumps = []
    for _ in range(11):
        bumps.append((rng.uniform(0.1, 1.7), rng.uniform(0.1, 0.9),
                      rng.uniform(0.07, 0.26), rng.uniform(-0.55, 1.0)))
    bumps.append((RETICLE[0] / HEIGHT, RETICLE[1] / HEIGHT, 0.12, 1.1))     # the surveyed hill
    # Rough ground: waves in random directions, each octave finer and fainter than the last.
    waves = []
    for k in range(8):
        turn = rng.uniform(0, math.pi)
        waves.append((2 * math.pi * 0.8 * 1.5 ** k, math.cos(turn), math.sin(turn),
                      rng.uniform(0, 2 * math.pi), 0.13 / 1.75 ** k))

    def height(x, y):
        u, v = x / HEIGHT, y / HEIGHT
        h = 0.12 * u
        for f, cu, cv, phase, a in waves:
            h += a * math.sin(f * (u * cu + v * cv) + phase)
        for cx, cy, s, a in bumps:
            h += a * math.exp(-((u - cx) ** 2 + (v - cy) ** 2) / (2 * s * s))
        return h

    peaks = [(cx * HEIGHT, cy * HEIGHT) for cx, cy, s, a in bumps
             if a > 0.6 and 0.08 < cx * HEIGHT / WIDTH < 0.92 and 0.1 < cy < 0.9]
    return height, peaks


def contours(height):
    """Marching squares over the grid: for each level, the contour lines as lists of points."""
    nx, ny = WIDTH // STEP, HEIGHT // STEP
    grid = [[height(i * STEP, j * STEP) for i in range(nx + 1)] for j in range(ny + 1)]
    low = min(min(row) for row in grid)
    high = max(max(row) for row in grid)
    levels = [low + (high - low) * (k + 1) / (LEVELS + 1) for k in range(LEVELS)]

    def crossing(level, edge):
        """Where `level` crosses one grid edge: ('h', i, j) runs right of (i, j), ('v', i, j) down."""
        kind, i, j = edge
        a = grid[j][i]
        b = grid[j][i + 1] if kind == "h" else grid[j + 1][i]
        t = (level - a) / (b - a) if b != a else 0.5
        return ((i + t) * STEP, j * STEP) if kind == "h" else (i * STEP, (j + t) * STEP)

    # The corners above the level, as bits (top-left 1, top-right 2, bottom-right 4, bottom-left 8),
    # name the cell's edges each segment joins: top, right, bottom, left.
    table = {1: [(3, 0)], 2: [(0, 1)], 3: [(3, 1)], 4: [(1, 2)], 6: [(0, 2)], 7: [(3, 2)],
             8: [(2, 3)], 9: [(0, 2)], 11: [(1, 2)], 12: [(1, 3)], 13: [(0, 1)], 14: [(3, 0)]}
    out = []
    for level in levels:
        segments = []
        for j in range(ny):
            for i in range(nx):
                tl, tr = grid[j][i], grid[j][i + 1]
                bl, br = grid[j + 1][i], grid[j + 1][i + 1]
                case = (tl > level) | (tr > level) << 1 | (br > level) << 2 | (bl > level) << 3
                if case in (0, 15):
                    continue
                edges = [("h", i, j), ("v", i + 1, j), ("h", i, j + 1), ("v", i, j)]
                if case in (5, 10):        # a saddle: the centre decides which corners join
                    centre_high = (tl + tr + bl + br) / 4 > level
                    pairs = [(3, 0), (1, 2)] if (case == 5) != centre_high else [(0, 1), (2, 3)]
                else:
                    pairs = table[case]
                segments += [(edges[a], edges[b]) for a, b in pairs]
        out.append([[crossing(level, e) for e in chain] for chain in chains(segments)])
    return out


def chains(segments):
    """Joins segments that share a grid edge into runs of edges, open or closed."""
    touching = {}
    for n, (a, b) in enumerate(segments):
        touching.setdefault(a, []).append(n)
        touching.setdefault(b, []).append(n)
    used = [False] * len(segments)

    def walk(edge, came):
        run = []
        while True:
            onward = [n for n in touching[edge] if n != came and not used[n]]
            if not onward:
                return run
            came = onward[0]
            used[came] = True
            a, b = segments[came]
            edge = b if a == edge else a
            run.append(edge)

    out = []
    for n, (a, b) in enumerate(segments):
        if used[n]:
            continue
        used[n] = True
        forward = walk(b, n)
        backward = walk(a, n)
        out.append(backward[::-1] + [a, b] + forward)
    return out


def polyline(points):
    head = "M%.1f %.1f" % points[0]
    return head + "".join("L%.1f %.1f" % p for p in points[1:])


def reticle():
    """The ring over the surveyed hill: two circles, ticks round the outer one, a broken crosshair."""
    cx, cy, r = RETICLE
    parts = ['<circle cx="%.1f" cy="%.1f" r="%.1f"/>' % (cx, cy, r),
             '<circle cx="%.1f" cy="%.1f" r="%.1f" stroke-opacity="0.45"/>' % (cx, cy, r + 14)]
    ticks = []
    for k in range(72):
        a = math.radians(k * 5)
        length = 10 if k % 18 == 0 else 6 if k % 6 == 0 else 3
        r0 = r + 14
        ticks.append(((cx + r0 * math.cos(a), cy + r0 * math.sin(a)),
                      (cx + (r0 + length) * math.cos(a), cy + (r0 + length) * math.sin(a))))
    for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
        ticks.append(((cx + dx * (r - 34), cy + dy * (r - 34)), (cx + dx * (r - 6), cy + dy * (r - 6))))
        ticks.append(((cx + dx * 10, cy + dy * 10), (cx + dx * 26, cy + dy * 26)))
    parts += ['<path d="M%.1f %.1fL%.1f %.1f"/>' % (a + b) for a, b in ticks]
    parts.append('<circle cx="%.1f" cy="%.1f" r="1.6" stroke="none" fill-opacity="1"/>' % (cx, cy))
    return parts


def scales():
    """A tick scale along the bottom and one down the left, and a bracket at each corner."""
    parts = []
    y = HEIGHT - MARGIN
    x0, x1 = MARGIN + 40, WIDTH - MARGIN - 40
    parts.append('<path d="M%d %dL%d %d" stroke-opacity="0.5"/>' % (x0, y, x1, y))
    for n, x in enumerate(range(x0, x1 + 1, 20)):
        length = 12 if n % 10 == 0 else 7 if n % 5 == 0 else 4
        parts.append('<path d="M%d %dL%d %d"/>' % (x, y, x, y - length))
    x = MARGIN
    y0, y1 = MARGIN + 40, HEIGHT - MARGIN - 40
    parts.append('<path d="M%d %dL%d %d" stroke-opacity="0.5"/>' % (x, y0, x, y1))
    for n, y in enumerate(range(y0, y1 + 1, 20)):
        length = 12 if n % 10 == 0 else 7 if n % 5 == 0 else 4
        parts.append('<path d="M%d %dL%d %d"/>' % (x, y, x + length, y))
    arm = 26
    for cx, sx in ((MARGIN - 20, 1), (WIDTH - MARGIN + 20, -1)):
        for cy, sy in ((MARGIN - 20, 1), (HEIGHT - MARGIN + 20, -1)):
            parts.append('<path d="M%d %dL%d %dL%d %d" stroke-width="2"/>'
                         % (cx + sx * arm, cy, cx, cy, cx, cy + sy * arm))
    return parts


def draw(line, accent, pale):
    height, peaks = landscape()
    out = ['<svg xmlns="http://www.w3.org/2000/svg" width="%d" height="%d" viewBox="0 0 %d %d">'
           % (WIDTH, HEIGHT, WIDTH, HEIGHT), "<defs>",
           '<radialGradient id="fade" cx="0.5" cy="0.5" r="0.5">'
           '<stop offset="0.55" stop-color="#ffffff"/><stop offset="1" stop-color="#000000"/>'
           "</radialGradient>",
           '<mask id="edge" maskUnits="userSpaceOnUse" x="0" y="0" width="%d" height="%d">'
           '<rect width="%d" height="%d" fill="url(#fade)"/></mask>' % (WIDTH, HEIGHT, WIDTH, HEIGHT),
           "</defs>"]

    plain, index = [], []
    for k, level in enumerate(contours(height)):
        target = index if (k + 1) % INDEX_EVERY == 0 else plain
        target += [polyline(p) for p in level if len(p) > 2]
    out.append('<g mask="url(#edge)" fill="none" stroke="%s" stroke-linejoin="round">' % line)
    out.append('<path stroke-width="0.8" stroke-opacity="0.26" d="%s"/>' % "".join(plain))
    out.append('<path stroke-width="1.3" stroke-opacity="0.5" d="%s"/>' % "".join(index))
    out.append("</g>")

    out.append('<g fill="none" stroke="%s" stroke-width="1" stroke-opacity="0.55">' % line)
    out += scales()
    out.append("</g>")

    out.append('<g fill="%s" fill-opacity="0" stroke="%s" stroke-width="1" stroke-opacity="0.8">'
               % (accent, accent))
    out += reticle()
    out.append("</g>")

    out.append('<g fill="none" stroke="%s" stroke-width="1.2" stroke-opacity="0.85">' % pale)
    for x, y in peaks:
        out.append('<path d="M%.1f %.1fL%.1f %.1fM%.1f %.1fL%.1f %.1f"/>'
                   % (x - 5, y, x + 5, y, x, y - 5, x, y + 5))
    out.append("</g>")
    out.append("</svg>")
    return "\n".join(out)


def main():
    parser = argparse.ArgumentParser(description="Draw a terrain survey as an SVG on stdout.")
    parser.add_argument("--line", type=colour, default="#a9dbe8",
                        help="contour and scale colour (default #a9dbe8)")
    parser.add_argument("--accent", type=colour, default="#e9f6f9",
                        help="reticle colour (default #e9f6f9)")
    parser.add_argument("--pale", type=colour, default="#d5e9ee",
                        help="spot height colour (default #d5e9ee)")
    args = parser.parse_args()
    print(draw(args.line, args.accent, args.pale))


if __name__ == "__main__":
    main()
