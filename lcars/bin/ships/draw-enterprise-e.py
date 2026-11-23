#!/usr/bin/env python3
"""Draw the USS Enterprise NCC-1701-E as an LCARS cutaway schematic.

The Sovereign-class starship in port side elevation, bow to the left,
printed as SVG on stdout: a transparent 2400x800 canvas with no text.

Usage: draw-enterprise-e.py [--line COLOR] [--accent COLOR] [--pale COLOR]
       COLOR is #rrggbb; the defaults are #2266ff, #88bbff, and #ebf0ff.

Coordinates are in ship units: the bow is x=0 and the nacelle tips are
x=1000 (685.7 m); the bridge roof is y=0, y grows downwards, and the
keel sits at y=128.6 (88.2 m).
"""
import argparse
import random
import re

WIDTH, HEIGHT = 2400, 800
SHIP_LENGTH, SHIP_HEIGHT = 1000.0, 128.6
SCALE = WIDTH * 0.9 / SHIP_LENGTH
X0 = WIDTH * 0.05
Y0 = (HEIGHT - SHIP_HEIGHT * SCALE) / 2
DECK = 5.3                  # deck spacing in ship units (about 3.6 m)
rng = random.Random(1701)


# ---------------------------------------------------------- geometry

def px(x, y):
    """Ship units to canvas pixels."""
    return X0 + x * SCALE, Y0 + y * SCALE


def fmt(*xy):
    """Ship-unit coordinate pairs as an SVG point list."""
    out = []
    for i in range(0, len(xy), 2):
        out.append("%.1f,%.1f" % px(xy[i], xy[i + 1]))
    return " ".join(out)


def d(path):
    """A path of (command, numbers...) tuples as an SVG path string."""
    parts = []
    for cmd, *nums in path:
        parts.append(cmd + (" " + fmt(*nums) if nums else ""))
    return " ".join(parts)


def flatten(path, steps=24):
    """The path as a polygon, each curve cut into `steps` pieces."""
    points, start = [], None
    for cmd, *n in path:
        if cmd == "M":
            start = (n[0], n[1])
            points.append(start)
        elif cmd == "L":
            points.append((n[0], n[1]))
        elif cmd in ("C", "Q"):
            p0 = points[-1]
            ctrl = [(n[i], n[i + 1]) for i in range(0, len(n), 2)]
            for s in range(1, steps + 1):
                points.append(bezier([p0] + ctrl, s / steps))
        elif cmd == "Z":
            points.append(start)
    return points


def bezier(pts, t):
    """The point at parameter t on the Bezier curve with control points pts."""
    while len(pts) > 1:
        pts = [(a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t)
               for a, b in zip(pts, pts[1:])]
    return pts[0]


def spans_at(poly, y):
    """The x intervals where the line at height y is inside the polygon."""
    xs = []
    for (x1, y1), (x2, y2) in zip(poly, poly[1:]):
        if (y1 <= y < y2) or (y2 <= y < y1):
            xs.append(x1 + (y - y1) * (x2 - x1) / (y2 - y1))
    xs.sort()
    return list(zip(xs[0::2], xs[1::2]))


# ------------------------------------------------------- svg helpers

def attributes(attrs):
    """Keyword arguments as SVG attributes; fill_opacity becomes fill-opacity."""
    return " ".join('%s="%s"' % (k.replace("_", "-"), v) for k, v in attrs.items())


def tag(name, **attrs):
    """One self-closing SVG element."""
    return "<%s %s/>" % (name, attributes(attrs))


def path_el(path, **attrs):
    """A <path> from a tuple path in ship units, or from a ready SVG path string."""
    return tag("path", d=path if isinstance(path, str) else d(path), **attrs)


def line_el(x1, y1, x2, y2, **attrs):
    """A <line> between two points in ship units."""
    (a, b), (c, e) = px(x1, y1), px(x2, y2)
    return tag("line", x1="%.1f" % a, y1="%.1f" % b, x2="%.1f" % c, y2="%.1f" % e,
               **attrs)


def rect_el(x, y, w, h, r=0.0, **attrs):
    """A <rect> with corner radius r, all in ship units."""
    a, b = px(x, y)
    return tag("rect", x="%.1f" % a, y="%.1f" % b, width="%.1f" % (w * SCALE),
               height="%.1f" % (h * SCALE), rx="%.1f" % (r * SCALE), **attrs)


def group(items, **attrs):
    """A <g> around the given element strings."""
    return "<g %s>%s</g>" % (attributes(attrs), "".join(items))


# ---------------------------------------------------------- outlines

# Saucer and secondary hull as one silhouette, clockwise from the bow.
HULL = [
    ("M", 2.2, 30.6),
    # saucer upper surface, rising from the rim to the superstructure
    ("C", 25, 24.2, 100, 16, 190, 11.5),
    ("C", 205, 10.75, 214, 7.5, 232, 7),
    # bridge module
    ("C", 238, 1.5, 248, 0, 255, 0), ("C", 263, 0, 272, 2, 277, 7),
    # superstructure aft of the bridge, then down to the trailing edge
    ("L", 304, 7), ("C", 312, 7, 318, 9.95, 326, 10.5),
    ("C", 370, 13.5, 434, 21, 451.5, 29),
    ("L", 452.5, 38),
    # saucer underside, overhanging the neck that carries it
    ("C", 447, 41, 440, 43, 430, 44),
    # neck fairing from the saucer down to the secondary hull's spine
    ("C", 444, 50, 474, 56, 520, 57),
    ("C", 650, 60, 780, 64, 889, 73),
    # stern (main shuttlebay doors), raked slightly forward at the foot
    ("C", 894, 73.4, 894.5, 77, 893, 80),
    ("L", 888, 89), ("C", 887, 90.5, 886, 90.8, 884, 91.1),
    # keel, one long sweep down and forward to the deflector housing
    ("C", 815, 105, 670, 122, 530, 127),
    ("C", 460, 130, 380, 129.5, 342, 126.5),
    # chin, then the deflector face raked back up to the saucer
    ("C", 337, 126, 332, 124, 329, 121),
    ("C", 316, 108, 295, 87, 284, 70),
    ("C", 280, 65, 270, 61, 258, 60),
    # saucer lower surface back to the bow
    ("C", 180, 59, 90, 54, 25, 42),
    ("C", 12.5, 39.7, 7, 37.1, 2.2, 35.4),
    # blunt nose
    ("C", 0.6, 34.83, 0.6, 31.05, 2.2, 30.6),
    ("Z",),
]

# Port warp nacelle.
NACELLE = [
    ("M", 476, 31),
    # bussard nose rising into the flat top, near the saucer's height
    ("C", 478, 22, 494, 16, 522, 14.5),
    ("L", 930, 13.5),
    # aft taper and the exhaust face
    ("C", 960, 14, 988, 19, 1000, 25),
    ("L", 1000, 31),
    ("C", 985, 38, 955, 43, 910, 44),
    ("L", 520, 44),
    ("C", 495, 44, 477, 39, 476, 31),
    ("Z",),
]

# Port warp pylon, swept up and aft from the hull to the nacelle.
PYLON = [
    ("M", 648, 98),
    # leading edge, swept up and aft
    ("C", 672, 88, 706, 62, 726, 44),
    ("L", 812, 44),
    # trailing edge, curving back down into the hull's flank
    ("C", 798, 60, 782, 82, 764, 97),
    ("C", 732, 101, 684, 101, 648, 98),
    ("Z",),
]


# --------------------------------------------------- interior detail

def decks():
    """A line on every deck through the whole hull, every fourth stronger."""
    out = []
    for i in range(1, 25):
        y = 1.5 + i * DECK
        strength = "0.30" if i % 4 == 0 else "0.16"
        out.append(line_el(-5, y, 900, y, stroke_opacity=strength))
    return out


def bulkheads():
    """Frames across the decks: (x, top, bottom) in ship units."""
    frames = [
        # saucer
        (55, 20, 50), (105, 14, 57), (155, 11, 58), (200, 10, 59), (318, 9, 60),
        (360, 11, 59), (398, 14, 57), (430, 24, 50),
        # secondary hull
        (345, 60, 127), (470, 58, 129), (530, 60, 129), (590, 61, 128), (650, 62, 126),
        (705, 64, 120), (760, 66, 115), (810, 68, 106), (855, 71, 99),
    ]
    return [line_el(x, a, x, b, stroke_opacity="0.20") for x, a, b in frames]


def panel_lines():
    """Hull plating seams and the saucer's join to the secondary hull."""
    seams = [
        # saucer rim band, upper and lower edges
        [("M", 6, 30), ("C", 120, 25, 330, 24, 440, 29)],
        [("M", 8, 37.5), ("C", 120, 40, 330, 41, 445, 38)],
        # superstructure base ring
        [("M", 170, 12.5), ("C", 220, 11, 320, 11, 360, 13)],
        # saucer lower surface carried aft over the secondary hull
        [("M", 258, 60), ("C", 340, 60, 410, 47, 430, 44)],
        # secondary hull dorsal and ventral strakes
        [("M", 300, 66), ("C", 450, 64, 700, 67, 878, 79)],
        [("M", 342, 121), ("C", 470, 124.5, 700, 118, 850, 97)],
        # deflector housing rim, set back behind the dish
        [("M", 292.5, 61.6), ("C", 303.5, 78.6, 324.5, 99.6, 337.5, 112.6),
         ("C", 340.5, 115.6, 342, 118.5, 342, 121)],
    ]
    return [path_el(s, fill="none", stroke_opacity="0.42") for s in seams]


def volumes():
    """The major internal spaces, outlined."""
    out = []
    # bridge (deck 1) and the observation lounge behind it
    out.append(rect_el(241, 1.8, 30, 4.4, 1.5))
    out.append(rect_el(281, 7.9, 22, 4.0, 1.2))
    # main computer core, through the saucer below the bridge
    out.append(rect_el(250, 8, 9, 49, 3))
    # main turbolift trunk
    out.append(line_el(234, 8, 234, 57, stroke_opacity="0.4"))
    # forward lounge at the saucer's leading edge
    out.append(path_el([("M", 32, 33), ("C", 50, 30, 80, 29.5, 110, 29.5),
                        ("L", 110, 39.5), ("C", 80, 40, 50, 39.5, 32, 38), ("Z",)],
                       fill="none"))
    # sickbay and crew blocks
    out.append(rect_el(150, 18, 60, 9.6, 1.5))
    out.append(rect_el(320, 23.5, 70, 9.6, 1.5))
    out.append(rect_el(130, 44, 70, 9.6, 1.5))
    # captain's yacht, docked in the saucer's belly
    out.append(path_el([("M", 182, 58.6), ("C", 195, 52.5, 235, 52.5, 248, 59.6)],
                       fill="none"))
    # forward torpedo launcher, above the deflector
    out.append(rect_el(296, 63.5, 50, 4.5, 2))
    # warp core: decks 9 to 24, with the reaction chamber at its middle
    out.append(rect_el(398, 44, 12, 82, 4))
    for y in range(48, 124, 4):
        if not 80 <= y <= 88:
            out.append(line_el(399.5, y, 408.5, y, stroke_opacity="0.4"))
    out.append(rect_el(395, 79.5, 18, 9.5, 4.5))
    # main engineering at the core's base, with a mezzanine
    out.append(rect_el(364, 96, 110, 15.9, 2))
    out.append(line_el(414, 101.3, 474, 101.3, stroke_opacity="0.4"))
    # cargo bays
    for x in (560, 606, 652):
        out.append(rect_el(x, 96, 40, 15.9, 2))
    # main shuttlebay and its flight deck, opening through the stern
    out.append(path_el([("M", 764, 77.5), ("L", 878, 80),
                        ("C", 882, 82.5, 882, 86.5, 878, 89), ("L", 764, 91), ("Z",)],
                       fill="none"))
    out.append(line_el(764, 87, 880, 87, stroke_opacity="0.4"))
    return out


def nacelle_details():
    """Warp coils and the plasma conduit inside the nacelle."""
    out = [line_el(x, 16.5, x, 41.5, stroke_opacity="0.24")
           for x in range(548, 918, 14)]
    out.append(line_el(540, 29, 950, 29, stroke_opacity="0.3"))
    # section joints: bussard, pylon root and tip, aft taper
    for x in (552, 720, 815, 914):
        out.append(line_el(x, 14, x, 44, stroke_opacity="0.45"))
    out.append(line_el(530, 16.5, 925, 16.5, stroke_opacity="0.35"))
    out.append(line_el(518, 41.5, 905, 41.5, stroke_opacity="0.35"))
    return out


def pylon_details():
    """Plasma conduit and a structural rib along the pylon."""
    runs = [
        [("M", 682, 101), ("C", 704, 86, 732, 62, 754, 44)],
        [("M", 720, 101), ("C", 740, 86, 766, 62, 784, 44)],
    ]
    return [path_el(r, fill="none", stroke_opacity="0.35") for r in runs]


# --------------------------------------------------- accent features

def dish(a, b, depth, bulge=0.0):
    """A dish recessed into a hull face, seen edge-on, as a closed tuple path.

    The chord a-b lies along the face, bowed outwards (to the chord's right)
    by `bulge` times its length to follow the face; the dish's back is an
    arc sunk `depth` units into the hull, to the chord's left.
    """
    (ax, ay), (bx, by) = a, b
    mx, my = (ax + bx) / 2, (ay + by) / 2
    length = ((bx - ax) ** 2 + (by - ay) ** 2) ** 0.5
    nx, ny = -(by - ay) / length, (bx - ax) / length
    return [("M", ax, ay),
            ("Q", mx + nx * length * bulge, my + ny * length * bulge, bx, by),
            ("Q", mx - nx * depth * 2, my - ny * depth * 2, ax, ay),
            ("Z",)]


# deflector dish ends, set 1.5 units inside the secondary hull's raked face
DISH_TOP, DISH_BOTTOM = (289.6, 75.4), (325.1, 114.9)


def deflector():
    """Navigational deflector, edge-on in the secondary hull's raked face."""
    return [path_el(dish(DISH_TOP, DISH_BOTTOM, 7, 0.03), fill_opacity="0.3",
                    stroke_width="1.2"),
            path_el(dish(DISH_TOP, DISH_BOTTOM, 3.5, 0.03), fill="none", stroke_width="1",
                    stroke_opacity="0.7")]


def bussard():
    """Bussard collector at the nacelle's nose, its trailing edge swept."""
    return [path_el([("M", 479.5, 31), ("C", 481, 23, 494, 17, 518, 16.5),
                     ("L", 548, 16.5), ("L", 534, 41.5), ("L", 518, 41.5),
                     ("C", 496, 41.5, 480.5, 38, 479.5, 31), ("Z",)],
                    fill_opacity="0.24", stroke_width="1.2")]


def grille():
    """Warp field grille running most of the nacelle's length."""
    out = [path_el([("M", 566, 23), ("L", 900, 23), ("C", 906, 23, 906, 35, 900, 35),
                    ("L", 558, 35), ("Z",)], fill_opacity="0.22", stroke_width="1.2")]
    out += [line_el(x, 24, x, 34, stroke_width="1", stroke_opacity="0.5")
            for x in range(572, 900, 10)]
    return out


def impulse():
    """Main impulse engine at the saucer's trailing edge."""
    return [path_el([("M", 433, 26), ("L", 449.5, 29.6), ("L", 450.5, 36.6),
                     ("L", 433, 36), ("C", 430, 33.5, 430, 28.5, 433, 26), ("Z",)],
                    fill_opacity="0.45", stroke_width="1.2")]


def windows(hull_poly):
    """Window dashes on the saucer rim and the secondary hull's upper decks."""
    rows = [
        # saucer: upper decks, just above and just below the rim band
        (17.6, 150, 420), (27.4, 0, 440), (40.5, 0, 440),
        # secondary hull, below the spine
        (69.5, 290, 880),
    ]
    out = []
    for y, lo, hi in rows:
        x = lo
        while x < hi:
            if clear_of_outline(hull_poly, x, y) and rng.random() > 0.25:
                out.append(line_el(x, y, x + 1.2, y))
            x += rng.choice((5.0, 5.0, 5.0, 10.0))
    return out


def clear_of_outline(poly, x, y, inset=11.0, gap=3.5):
    """True when (x, y) is inside the polygon with room to spare all round."""
    def inside(px_, py_):
        return any(a <= px_ <= b for a, b in spans_at(poly, py_))
    return (inside(x - inset, y) and inside(x + inset, y)
            and inside(x, y - gap) and inside(x, y + gap))


# ---------------------------------------------------------- assembly

def colour(value):
    """An argparse type: a #rrggbb colour, lower-cased."""
    if not re.fullmatch(r"#[0-9a-fA-F]{6}", value):
        raise argparse.ArgumentTypeError("expected #rrggbb, got %r" % value)
    return value.lower()


def main():
    """Parse the colours and print the SVG."""
    parser = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    parser.add_argument("--line", type=colour, default="#2266ff")
    parser.add_argument("--accent", type=colour, default="#88bbff")
    parser.add_argument("--pale", type=colour, default="#ebf0ff")
    args = parser.parse_args()
    line, accent, pale = args.line, args.accent, args.pale

    hull, nacelle, pylon = d(HULL), d(NACELLE), d(PYLON)
    accents = deflector() + bussard() + grille() + impulse()
    lights = windows(flatten(HULL))
    highlights = [
        # pale: deflector emitter, bussard, warp core reaction chamber
        line_el(306.5, 92.5, 311, 97.5, stroke_width="1.8"),
        path_el([("M", 486, 25), ("C", 490, 21, 497, 19.5, 505, 19.2)], fill="none",
                stroke_width="1.4"),
        line_el(400, 84.2, 408, 84.2, stroke_width="1.4", stroke_opacity="0.8"),
    ]

    out = ['<svg xmlns="http://www.w3.org/2000/svg" width="%d" height="%d" '
           'viewBox="0 0 %d %d">' % (WIDTH, HEIGHT, WIDTH, HEIGHT)]
    out.append("<defs>")
    out.append('<filter id="glow" x="-5%" y="-30%" width="110%" height="160%">'
               '<feGaussianBlur stdDeviation="7"/></filter>')
    out.append('<filter id="accent-glow" x="-5%" y="-30%" width="110%" height="160%">'
               '<feComponentTransfer><feFuncA type="linear" slope="2"/>'
               '</feComponentTransfer><feMorphology operator="dilate" radius="1.5"/>'
               '<feGaussianBlur stdDeviation="9"/></filter>')
    out.append('<filter id="light-glow" x="-5%" y="-30%" width="110%" height="160%">'
               '<feGaussianBlur stdDeviation="4"/></filter>')
    out.append('<clipPath id="hull-clip"><path d="%s"/></clipPath>' % hull)
    out.append('<clipPath id="nacelle-clip"><path d="%s"/></clipPath>' % nacelle)
    out.append('<clipPath id="pylon-clip"><path d="%s"/></clipPath>' % pylon)
    # the near nacelle and pylon hide what lies behind them
    out.append('<mask id="behind" maskUnits="userSpaceOnUse" x="0" y="0" '
               'width="%d" height="%d"><rect width="%d" height="%d" fill="#ffffff"/>'
               '<path d="%s" fill="#000000"/><path d="%s" fill="#000000"/></mask>'
               % (WIDTH, HEIGHT, WIDTH, HEIGHT, nacelle, pylon))
    out.append("</defs>")

    # soft glow of the whole outline
    out.append(group([path_el(p) for p in (hull, nacelle, pylon)],
                     fill="none", stroke=line, stroke_width="6", stroke_opacity="0.45",
                     filter="url(#glow)"))

    # hull: fill, cutaway interior, outline, lights
    interior = decks() + bulkheads() + panel_lines() + volumes()
    out.append(group([
        path_el(hull, fill=line, fill_opacity="0.13", stroke="none"),
        group(interior, clip_path="url(#hull-clip)", fill="none", stroke=line,
              stroke_width="1", stroke_opacity="0.5"),
        path_el(hull, fill="none", stroke=line, stroke_width="2.5",
                stroke_linejoin="round"),
    ], mask="url(#behind)"))

    # pylon, then the nacelle in front of it
    for shape, clip, details in ((pylon, "pylon-clip", pylon_details()),
                                 (nacelle, "nacelle-clip", nacelle_details())):
        out.append(path_el(shape, fill=line, fill_opacity="0.13", stroke="none"))
        out.append(group(details, clip_path="url(#%s)" % clip, fill="none", stroke=line,
                         stroke_width="1"))
        out.append(path_el(shape, fill="none", stroke=line, stroke_width="2.5",
                           stroke_linejoin="round"))

    # accents with a stronger glow, then windows and pale highlights
    out.append(group(accents, fill=accent, stroke=accent, opacity="0.75",
                     filter="url(#accent-glow)"))
    out.append(group([group(lights, filter="url(#light-glow)")], mask="url(#behind)",
                     stroke=accent, stroke_width="3", opacity="0.6"))
    out.append(group(accents, fill=accent, stroke=accent))
    out.append(group(lights, mask="url(#behind)", stroke=accent, stroke_width="1.6",
                     stroke_opacity="0.75", stroke_linecap="round"))
    out.append(group(highlights, stroke=pale, stroke_linecap="round"))
    out.append("</svg>")
    print("\n".join(out))


if __name__ == "__main__":
    main()
