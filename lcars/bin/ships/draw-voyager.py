#!/usr/bin/env python3
"""Draw USS Voyager (NCC-74656, Intrepid class) as an LCARS cutaway schematic SVG.

Port side elevation, bow to the left, nacelles raised to their warp position, on a
transparent 2300x800 canvas with no text. The SVG goes to stdout and is the same on
every run.

Usage: draw-voyager.py [--line COLOR] [--accent COLOR] [--pale COLOR] > voyager.svg
"""
import argparse
import random
import re

WIDTH, HEIGHT = 2300, 800
SHIP_LENGTH = 344.6             # metres, bow tip to the shuttlebay doors
SHIP_TOP, SHIP_KEEL = 61.9, -0.3
SCALE = WIDTH * 0.9 / SHIP_LENGTH
X0 = (WIDTH - SHIP_LENGTH * SCALE) / 2
Y0 = HEIGHT / 2 + (SHIP_TOP + SHIP_KEEL) / 2 * SCALE
DECK = 3.75                     # deck height; 15 decks from the keel to the bridge

# Ship coordinates: x is metres aft of the bow tip, y is metres above the keel.
# A path is a list of SVG commands with ship-coordinate points:
# ("M", p), ("L", p), ("Q", c, p), ("C", c1, c2, p), ("Z",).

# --- Hull: saucer and secondary hull as one silhouette ----------------------------------
HULL = [
    ("M", (0.0, 37.45)),                                    # bow: saucer leading edge
    ("C", (0.0, 38.4), (0.7, 38.55), (1.8, 39.0)),          # nose, upper shoulder
    ("C", (10.0, 42.6), (42.0, 49.2), (96.0, 50.8)),        # saucer top, rising aft
    ("C", (101.0, 51.0), (103.0, 53.6), (108.0, 54.6)),     # bridge module, forward face
    ("C", (113.5, 55.8), (123.5, 56.2), (130.0, 55.3)),     # bridge dome
    ("C", (135.0, 54.6), (137.5, 52.0), (143.0, 51.7)),     # bridge module, aft face
    ("C", (168.0, 51.0), (192.0, 48.8), (214.0, 46.2)),     # saucer top, down to its trailing edge
    ("C", (250.0, 42.4), (300.0, 41.0), (342.6, 39.8)),     # secondary hull dorsal
    ("Q", (344.6, 39.6), (344.4, 37.9)),                    # stern, upper corner
    ("L", (342.0, 27.6)),                                   # shuttlebay doors
    ("Q", (341.7, 26.3), (340.2, 25.9)),                    # stern, lower corner
    ("C", (310.0, 17.0), (262.0, 6.6), (212.0, 2.6)),       # belly, rising to the stern
    ("C", (182.0, 0.2), (160.0, -0.3), (136.0, 0.3)),       # keel
    ("C", (119.0, 0.8), (107.0, 4.6), (102.8, 9.4)),        # chin below the deflector
    ("C", (98.0, 15.5), (94.5, 21.5), (91.6, 26.4)),        # deflector housing face
    ("C", (90.2, 28.6), (87.6, 29.4), (83.0, 29.6)),        # fillet under the saucer
    ("C", (50.0, 29.9), (15.0, 32.6), (1.8, 35.9)),         # saucer underside, forward
    ("C", (0.8, 36.15), (0.0, 36.6), (0.0, 37.45)),         # nose, lower shoulder
    ("Z",),
]

# --- Hull panel lines -------------------------------------------------------------------
SAUCER_RIM = [("M", (2.6, 37.5)), ("L", (211.7, 37.5))]
SAUCER_UNDERSIDE = [("M", (88.0, 29.4)), ("C", (130.0, 29.6), (180.0, 31.8), (211.5, 36.8))]
SAUCER_TRAILING_EDGE = [("M", (211.5, 36.8)), ("C", (212.4, 39.6), (213.4, 43.4), (214.0, 46.2))]
BRIDGE_BASE = [("M", (98.5, 51.0)), ("C", (112.0, 51.4), (130.0, 51.8), (141.5, 51.8))]
DEFLECTOR_RECESS = [("M", (90.8, 27.9)), ("C", (93.6, 28.4), (95.4, 27.6), (96.0, 26.4)),
                    ("L", (105.4, 11.6)), ("C", (106.0, 10.4), (105.0, 9.0), (103.3, 8.6))]
KEEL_STRIP = [("M", (124.0, 2.2)), ("C", (180.0, 1.0), (250.0, 3.6), (330.0, 22.6))]
SHUTTLEBAY_DOOR_FRAME = [("M", (341.0, 28.4)), ("L", (343.2, 37.6))]
HULL_PANELS = [SAUCER_RIM, SAUCER_UNDERSIDE, SAUCER_TRAILING_EDGE, BRIDGE_BASE,
               DEFLECTOR_RECESS, KEEL_STRIP, SHUTTLEBAY_DOOR_FRAME]

# --- Deflector dish, set in the housing face --------------------------------------------
DEFLECTOR = [("M", (92.8, 25.5)), ("C", (95.8, 20.8), (99.0, 15.4), (102.4, 10.6)),
             ("Q", (101.2, 20.4), (92.8, 25.5)), ("Z",)]

# --- Impulse engines, at the saucer's trailing edge -------------------------------------
IMPULSE = [("M", (209.0, 39.2)), ("L", (212.0, 39.2)), ("L", (213.4, 44.6)),
           ("L", (210.4, 44.6)), ("Z",)]

# --- Nacelle pylon, swung up from the flank of the engineering hull ---------------------
PYLON = [
    ("M", (233.8, 33.0)),                                   # root, forward corner
    ("C", (236.6, 37.6), (253.0, 46.4), (264.0, 51.4)),     # leading edge, swept back
    ("L", (312.0, 51.7)),                                   # along the nacelle's underside
    ("C", (303.0, 45.0), (293.0, 37.5), (285.0, 31.6)),     # trailing edge, down to the hull
    ("C", (268.0, 31.0), (248.0, 30.9), (235.4, 31.2)),     # root, on the hull flank
    ("Q", (232.8, 31.3), (233.8, 33.0)),                    # root fairing
    ("Z",),
]
PYLON_SPAR = [("M", (242.0, 31.4)), ("C", (251.0, 37.4), (261.0, 45.4), (270.0, 51.5))]
PYLON_CONDUIT = [("M", (262.0, 31.0)), ("C", (271.0, 37.6), (281.0, 45.0), (289.0, 51.6))]
PYLON_PIVOT = (256.0, 35.0, 2.1)                            # centre and radius

# --- Nacelle ----------------------------------------------------------------------------
NACELLE = [
    ("M", (208.0, 56.6)),                                   # nose
    ("C", (208.2, 59.6), (212.6, 61.5), (221.0, 61.6)),     # bussard cap, top
    ("C", (260.0, 61.9), (300.0, 61.8), (326.0, 61.2)),     # top
    ("C", (334.0, 60.9), (340.5, 59.8), (342.2, 58.0)),     # aft taper, top
    ("Q", (343.0, 56.8), (341.6, 56.0)),                    # tail
    ("C", (336.0, 53.4), (330.0, 51.9), (322.0, 51.7)),     # aft taper, bottom
    ("C", (290.0, 51.4), (250.0, 51.3), (221.0, 51.5)),     # bottom
    ("C", (212.6, 51.6), (208.0, 53.6), (208.0, 56.6)),     # bussard cap, bottom
    ("Z",),
]
NACELLE_PANELS = [
    [("M", (221.5, 61.6)), ("C", (223.0, 58.4), (223.0, 54.8), (221.5, 51.5))],   # bussard housing
    [("M", (223.0, 53.3)), ("L", (330.0, 53.1))],                                 # lower chine
    [("M", (223.0, 59.9)), ("L", (328.0, 59.6))],                                 # upper chine
    [("M", (326.0, 61.2)), ("C", (327.4, 58.2), (327.4, 55.0), (325.0, 51.8))],   # aft cap
]
BUSSARD = [
    ("M", (209.2, 56.6)),
    ("C", (209.4, 59.0), (213.0, 60.7), (219.6, 60.8)),
    ("C", (221.0, 58.4), (221.0, 54.8), (219.6, 52.4)),
    ("C", (213.0, 52.5), (209.2, 54.2), (209.2, 56.6)),
    ("Z",),
]
WARP_COILS = range(228, 322, 5)                             # x of each coil, inside the nacelle
GRILLE = (228.0, 55.0, 318.0, 58.2)                         # warp field grille: x0, y0, x1, y1

# --- Major internal volumes as boxes (x0, y0, x1, y1); they knock out the lines behind them
WARP_CORE = (153.4, 3.0, 158.6, 45.5)
VOLUMES = [
    (111.0, 52.6, 128.0, 55.4),                             # bridge
    WARP_CORE,
    (137.0, 11.25, 182.0, 18.75),                           # main engineering
    (290.0, 28.0, 339.0, 37.6),                             # main shuttlebay
    (192.0, 18.75, 222.0, 26.25),                           # cargo bay 1
    (236.0, 11.25, 262.0, 18.75),                           # cargo bay 2
    (195.0, 39.4, 207.0, 44.6),                             # impulse reactor
    (150.0, 41.25, 178.0, 48.75),                           # mess hall and observation lounge
    (40.0, 41.25, 62.0, 45.0),                              # astrometrics
]
VOLUME_RADIUS = 0.9
KNOCKOUT_PAD = 0.6                                          # clear space around each volume
CORE_CHAMBER = (152.2, 13.4, 159.8, 16.6)                   # reaction chamber, engineering deck
CORE_RING_PITCH = 1.6
SHUTTLES = [(300.0, 28.1, 308.5, 30.0), (314.0, 28.1, 322.5, 30.0)]
LANDING_BAYS = [(115.0, 4.2, 122.0, 5.6), (176.0, 1.8, 184.0, 3.2), (226.0, 5.8, 233.0, 7.2)]
AEROSHUTTLE = [("M", (20.0, 35.0)), ("C", (34.0, 36.0), (54.0, 35.2), (66.0, 33.4)),
               ("Q", (69.0, 32.9), (68.0, 32.0)),
               ("C", (52.0, 32.0), (34.0, 33.0), (20.0, 35.0)), ("Z",)]

# --- Frames: main bulkheads through every deck, with a few short ones between ----------
FRAME_STATIONS = [24, 48, 72, 96, 120, 145, 187, 229, 270, 312]  # x, clear of volume walls
TICK_CHANCE = 0.22
TICK_MARGIN = 0.8                                           # keep tick ends off the outline

# --- Windows: rows of (y, x from, x to, pitch); only dashes well inside the hull survive.
WINDOW_ROWS = ([(y, 4.0, 214.0, 4.4) for y in (35.6, 39.4, 43.1, 46.9)]
               + [(y, 100.0, 338.0, 5.0) for y in (9.4, 13.1, 16.9, 20.6, 24.4)])
WINDOW_LENGTH = 2.0
WINDOW_MARGIN = 1.7
WINDOW_CHANCE = 0.65

# --- Pale highlights: running lights and the brightest points, (x, y, radius) ----------
HIGHLIGHTS = [(3.6, 37.45, 0.35), (119.5, 55.0, 0.3), (156.0, 15.0, 0.55),
              (342.2, 39.0, 0.35), (226.0, 60.9, 0.3)]


def rounded_rect(x0, y0, x1, y1, r):
    """A box with quarter-curve corners of radius r, as a path."""
    return [("M", (x0 + r, y0)), ("L", (x1 - r, y0)), ("Q", (x1, y0), (x1, y0 + r)),
            ("L", (x1, y1 - r)), ("Q", (x1, y1), (x1 - r, y1)), ("L", (x0 + r, y1)),
            ("Q", (x0, y1), (x0, y1 - r)), ("L", (x0, y0 + r)), ("Q", (x0, y0), (x0 + r, y0)),
            ("Z",)]


def line(x1, y1, x2, y2):
    return [("M", (x1, y1)), ("L", (x2, y2))]


def px(point):
    """A ship-coordinate point as an SVG coordinate pair."""
    x, y = point
    return "%.1f,%.1f" % (X0 + x * SCALE, Y0 - y * SCALE)


def svg_d(cmds):
    return " ".join(cmd[0] + " ".join(px(p) for p in cmd[1:]) for cmd in cmds)


def bezier(points, t):
    while len(points) > 1:
        points = [(a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t)
                  for a, b in zip(points, points[1:])]
    return points[0]


def flatten(cmds, steps=24):
    """The path as a polygon in ship coordinates."""
    points, here = [], None
    for cmd in cmds:
        if cmd[0] in "ML":
            points.append(cmd[1])
        elif cmd[0] in "QC":
            curve = [here] + list(cmd[1:])
            points.extend(bezier(curve, i / steps) for i in range(1, steps + 1))
        if cmd[0] != "Z":
            here = cmd[-1]
    return points


def bounds(cmds):
    """The bounding box (x0, y0, x1, y1) of a path."""
    xs, ys = zip(*flatten(cmds))
    return min(xs), min(ys), max(xs), max(ys)


def edges(poly):
    return zip(poly, poly[1:] + poly[:1])


def inside(poly, x, y):
    hit = False
    for (x1, y1), (x2, y2) in edges(poly):
        if (y1 > y) != (y2 > y) and x < x1 + (y - y1) * (x2 - x1) / (y2 - y1):
            hit = not hit
    return hit


def spans(poly, y):
    """The x intervals where the horizontal line at height y lies inside the polygon."""
    xs = sorted(x1 + (y - y1) * (x2 - x1) / (y2 - y1)
                for (x1, y1), (x2, y2) in edges(poly) if (y1 > y) != (y2 > y))
    return list(zip(xs[0::2], xs[1::2]))


def vertical_spans(poly, x):
    """The y intervals where the vertical line at x lies inside the polygon."""
    return spans([(y, x_) for x_, y in poly], x)


def keep_out_boxes():
    """Boxes that interior lines and windows stay clear of: volumes and accent features."""
    shapes = [AEROSHUTTLE, IMPULSE, DEFLECTOR]
    return VOLUMES + SHUTTLES + LANDING_BAYS + [CORE_CHAMBER] + [bounds(s) for s in shapes]


def deck_lines(hull):
    out = []
    for k in range(1, 15):
        y = k * DECK
        out.extend(line(a, y, b, y) for a, b in spans(hull, y))
    return out


def frames(hull):
    """Main frames: one line per station from the lowest to the highest deck it crosses."""
    out = []
    for x in FRAME_STATIONS:
        for lo, hi in vertical_spans(hull, x):
            k_lo, k_hi = int(lo / DECK) + 1, int(hi / DECK)
            if k_lo * DECK - lo < TICK_MARGIN:
                k_lo += 1
            if hi - k_hi * DECK < TICK_MARGIN:
                k_hi -= 1
            if k_hi > k_lo:
                out.append(line(x, k_lo * DECK, x, k_hi * DECK))
    return out


def ticks(hull, rng):
    """A few short bulkheads, one deck high, between the main frames."""
    out = []
    bays = list(zip([0] + FRAME_STATIONS, FRAME_STATIONS + [SHIP_LENGTH]))
    for k in range(15):
        lo, hi = k * DECK, (k + 1) * DECK
        for a, b in bays:
            if rng.random() >= TICK_CHANCE:
                continue
            x = a + (b - a) * rng.choice((0.33, 0.5, 0.67))
            ends_inside = all(inside(hull, x, y) for y in (lo - TICK_MARGIN, hi + TICK_MARGIN))
            if lo > 0 and ends_inside:
                out.append(line(x, lo, x, hi))
    return out


def windows(hull, pylon, rng):
    """Window dashes along the deck rows, clear of the outline, the volumes, and the pylon."""
    out, m = [], WINDOW_MARGIN
    boxes = keep_out_boxes()
    for y, start, end, pitch in WINDOW_ROWS:
        x = start
        while x <= end:
            x2 = x + WINDOW_LENGTH
            clear = (all(inside(hull, wx, y + dy) for wx in (x, x2) for dy in (-m, m))
                     and inside(hull, x - m, y) and inside(hull, x2 + m, y)
                     and not any(bx0 - 1.0 < x2 and x < bx1 + 1.0
                                 and by0 - 1.0 < y < by1 + 1.0
                                 for bx0, by0, bx1, by1 in boxes)
                     and not any(inside(pylon, wx, y) for wx in (x - 1.0, x2 + 1.0)))
            if clear and rng.random() < WINDOW_CHANCE:
                out.append(line(x, y, x2, y))
            x += pitch
    return out


def attrs(pairs):
    return "".join(' %s="%s"' % (k.replace("_", "-"), v) for k, v in pairs.items())


def path(cmds, **kw):
    return '<path d="%s"%s/>' % (svg_d(cmds), attrs(kw))


def circle(x, y, r, **kw):
    cx, cy = px((x, y)).split(",")
    return '<circle cx="%s" cy="%s" r="%.1f"%s/>' % (cx, cy, r * SCALE, attrs(kw))


def group(items, **kw):
    return "<g%s>%s</g>" % (attrs(kw), "".join(items))


def mask(name, canvas, items):
    """A mask that shows everything except the given black shapes."""
    return ('<mask id="%s" maskUnits="userSpaceOnUse" %s><rect %s fill="#ffffff"/>%s</mask>'
            % (name, canvas, canvas, "".join(items)))


def draw(line_colour, accent, pale):
    """The whole drawing as an SVG document string."""
    rng = random.Random(74656)
    hull, pylon = flatten(HULL), flatten(PYLON)
    canvas = 'x="0" y="0" width="%d" height="%d"' % (WIDTH, HEIGHT)
    thin = dict(fill="none", stroke=line_colour, stroke_width=1)
    outline = dict(fill="none", stroke=line_colour, stroke_width=2.5, stroke_linejoin="round")

    structure = [path(c) for c in deck_lines(hull) + frames(hull) + ticks(hull, rng)]
    boxes = VOLUMES + SHUTTLES + LANDING_BAYS
    volume_shapes = ([rounded_rect(*box, VOLUME_RADIUS) for box in boxes]
                     + [rounded_rect(*CORE_CHAMBER, 1.2), AEROSHUTTLE])
    volumes = [path(c) for c in volume_shapes]
    cx0, cy0, cx1, cy1 = WARP_CORE
    rings = int((cy1 - cy0) / CORE_RING_PITCH)
    ring_heights = [cy0 + CORE_RING_PITCH * i for i in range(1, rings)]
    core_rings = [path(line(cx0, y, cx1, y)) for y in ring_heights
                  if not CORE_CHAMBER[1] < y < CORE_CHAMBER[3]]
    panels = [path(c) for c in HULL_PANELS]
    coils = [path(line(x, 49.0, x, 64.0)) for x in WARP_COILS]

    gx0, gy0, gx1, gy1 = GRILLE
    grille = path(rounded_rect(*GRILLE, 0.8))
    grille_ribs = [path(line(x, gy0, x, gy1)) for x in WARP_COILS if gx0 < x < gx1]
    window_dashes = [path(c) for c in windows(hull, pylon, rng)]
    accents = [path(DEFLECTOR), path(BUSSARD), path(IMPULSE)]
    knockouts = group([path(c) for c in volume_shapes + [IMPULSE, DEFLECTOR]],
                      fill="#000000", stroke="#000000", stroke_linejoin="round",
                      stroke_width="%.1f" % (2 * KNOCKOUT_PAD * SCALE))

    out = ['<svg xmlns="http://www.w3.org/2000/svg" width="%d" height="%d" viewBox="0 0 %d %d">'
           % (WIDTH, HEIGHT, WIDTH, HEIGHT), "<defs>"]
    out.append('<clipPath id="hull-clip">%s</clipPath>' % path(HULL))
    out.append('<clipPath id="pylon-clip">%s</clipPath>' % path(PYLON))
    out.append('<clipPath id="nacelle-clip">%s</clipPath>' % path(NACELLE))
    out.append(mask("behind-pylon", canvas, [path(PYLON, fill="#000000")]))
    out.append(mask("knockout", canvas, [knockouts]))
    for name, blur in (("glow", 5), ("accent-glow", 9)):
        out.append('<filter id="%s" filterUnits="userSpaceOnUse" %s>'
                   '<feGaussianBlur stdDeviation="%d"/></filter>' % (name, canvas, blur))
    out.append("</defs>")

    # soft glow: one blurred copy of the outlines, behind everything
    out.append(group([group([path(HULL)], mask="url(#behind-pylon)"), path(PYLON), path(NACELLE)],
                     filter="url(#glow)", fill="none", stroke=line_colour, stroke_width=6,
                     stroke_opacity=0.45))

    # hull; the pylon stands in front of it, so the hull is masked out there
    behind_volumes = group([group(structure, stroke_opacity=0.17),
                            group(panels, stroke_opacity=0.42)], mask="url(#knockout)")
    interior = group([behind_volumes,
                      group(volumes, fill=line_colour, fill_opacity=0.05, stroke_opacity=0.42),
                      group(core_rings, stroke_opacity=0.35)],
                     clip_path="url(#hull-clip)", **thin)
    out.append(group([path(HULL, fill=line_colour, fill_opacity=0.12), interior,
                      path(HULL, **outline)], mask="url(#behind-pylon)"))

    # pylon
    out.append(path(PYLON, fill=line_colour, fill_opacity=0.12))
    out.append(group([path(PYLON_CONDUIT), path(PYLON_SPAR), circle(*PYLON_PIVOT)],
                     clip_path="url(#pylon-clip)", stroke_opacity=0.42, **thin))
    out.append(path(PYLON, **outline))

    # nacelle
    out.append(path(NACELLE, fill=line_colour, fill_opacity=0.12))
    out.append(group([group(coils, stroke_opacity=0.17),
                      group([path(c) for c in NACELLE_PANELS], stroke_opacity=0.42)],
                     clip_path="url(#nacelle-clip)", **thin))
    out.append(path(NACELLE, **outline))

    # accent features: a softened glow, then the features themselves
    out.append(group([group(accents, fill=accent, stroke=accent, stroke_width=3),
                      group([grille], fill=accent, fill_opacity=0.35),
                      group(window_dashes, fill="none", stroke=accent, stroke_width=2,
                            stroke_opacity=0.3)],
                     filter="url(#accent-glow)", opacity=0.55))
    out.append(group(accents, fill=accent, fill_opacity=0.25, stroke=accent, stroke_width=1.5))
    out.append(group([grille], fill=accent, fill_opacity=0.14, stroke=accent, stroke_width=1,
                     stroke_opacity=0.7))
    out.append(group(grille_ribs, fill="none", stroke=accent, stroke_width=1,
                     stroke_opacity=0.45))
    out.append(group(window_dashes, fill="none", stroke=accent, stroke_width=1.6,
                     stroke_opacity=0.6, stroke_linecap="round"))
    out.append(group([circle(*h) for h in HIGHLIGHTS], fill=pale, fill_opacity=0.95))
    out.append("</svg>")
    return "\n".join(out)


def colour(text):
    if not re.fullmatch(r"#[0-9a-fA-F]{6}", text):
        raise argparse.ArgumentTypeError("expected #rrggbb, got %r" % text)
    return text.lower()


def main():
    parser = argparse.ArgumentParser(
        description="Draw USS Voyager as an LCARS cutaway schematic SVG on stdout.")
    parser.add_argument("--line", type=colour, default="#ffbb33",
                        help="hull line colour (default #ffbb33)")
    parser.add_argument("--accent", type=colour, default="#2288ff",
                        help="deflector, bussard, grille, impulse, and window colour "
                             "(default #2288ff)")
    parser.add_argument("--pale", type=colour, default="#e6f2ff",
                        help="small highlight colour (default #e6f2ff)")
    args = parser.parse_args()
    print(draw(args.line, args.accent, args.pale))


if __name__ == "__main__":
    main()
