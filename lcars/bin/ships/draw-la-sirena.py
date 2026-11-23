#!/usr/bin/env python3
"""Draw La Sirena from Star Trek: Picard as an LCARS cutaway schematic.

La Sirena is a Kaplan F17 speed freighter. The drawing is a side
elevation, bow to the left: one low wedge of a hull that tapers from a
pointed bow to a deep stern, with the near warp nacelle along the aft
flank and past the stern. It has a flat fill, a glowing outline, thin
deck and bulkhead lines inside, and accent-coloured bridge glazing,
bussard collector, warp grille, impulse engines, and windows. There is
no text. The 2200x900 SVG has a transparent background, goes to
stdout, and is the same on every run.

Usage: draw-la-sirena.py [--line COLOR] [--accent COLOR] [--pale COLOR]
"""
import argparse
import re

WIDTH, HEIGHT = 2200, 900

# Ship units: bow tip at x=0, nacelle tail at x=1000, roof near y=12,
# y grows downward. Overall length:height is 1000:178.
SHIP_LENGTH, SHIP_TOP, SHIP_BOTTOM = 1000, 12, 190
SCALE = WIDTH * 0.90 / SHIP_LENGTH
LEFT = (WIDTH - SHIP_LENGTH * SCALE) / 2
TOP = (HEIGHT - (SHIP_TOP + SHIP_BOTTOM) * SCALE) / 2

# Outer parts as absolute paths in ship units. Only M, L, C, Q, and Z
# are used, so every number is half of a coordinate pair.
# Hull: one continuous wedge. Upper bow and roof are three tangent
# cubics; the stern face rakes aft; the belly is a single cubic.
HULL = ("M 0 128 C 40 106 110 80 180 68 C 260 54 360 34 470 24 "
        "C 560 16 700 12 866 12 Q 884 12 886 24 L 900 168 "
        "Q 901 186 884 188 C 600 194 200 182 0 128 Z")
# Near warp nacelle: bussard cap forward, tapering to a tail past the stern.
NACELLE = ("M 612 118 L 880 116 C 940 117 980 128 1000 140 "
           "C 980 150 940 158 880 160 L 612 160 "
           "C 596 160 588 150 588 139 C 588 128 596 118 612 118 Z")

# Skin depth of the inner hull and nacelle lines, in canvas pixels.
HULL_SKIN, NACELLE_SKIN = 7, 5

# Hull interior (hidden behind the nacelle and kept off the skin).
DECKS = (                   # x0, y, x1
    (255, 60, 900),         # deck 1 floor: quarters
    (0, 104, 900),          # deck 2 floor: bridge, lounge, engineering
    (90, 148, 352),         # deck 3 floor: stores forward of the hold
    (512, 148, 900),        # deck 3 floor: engineering aft of the hold
)
BULKHEADS = (               # x, y0, y1
    (255, 0, 104),          # bridge aft wall
    (130, 104, 200),
    (215, 104, 148),
    (400, 0, 60),
    (470, 60, 104),
    (530, 0, 104),          # engineering forward wall
    (620, 0, 60),
    (700, 60, 104),
    (790, 0, 60),
)
TURBOLIFT = (300, 66, 314, 142)
WARP_CORE = (542, 66, 572, 182)
WARP_CORE_CHAMBER = (546, 113, 568, 125)   # reaction chamber, drawn as an accent
CARGO_HOLD = "M 352 110 L 512 110 L 512 178 L 380 178 L 352 152 Z"
CARGO_CRATES = ((392, 160, 412, 178), (414, 160, 434, 178), (403, 142, 423, 160),
                (470, 164, 490, 178))

# Nacelle interior.
NACELLE_SEAMS = ((620, 148, 900, 148),)
NACELLE_FRAMES = (680, 760, 840)

# Accent features.
# Bridge glazing: a visor on the forward face. The shape is clipped to
# the hull, so its top edge is the outline; both ends rake aft. The sill
# runs from (136, 96) to (244, 74) and the mullions stop on it.
GLAZING_SILL = (136, 96, 244, 74)
BRIDGE_GLAZING = "M 118 60 L 230 40 L 244 74 L 136 96 Z"
GLAZING_MULLIONS = (172, 208)
BUSSARD = "M 607 120 C 597 121 590 129 590 139 C 590 149 597 157 607 158 Z"
WARP_GRILLE = (640, 131, 940, 137, 7)    # x0, y0 (top left), x1, y1 (top right), depth
IMPULSE_ENGINES = (                      # parallelograms just inside the stern face
    "M 881 32 L 886 32 L 891 96 L 886 96 Z",
)
WINDOWS = (                 # y, then the (x0, x1) of each dash
    (42, ((420, 436), (446, 462), (548, 566), (640, 658), (668, 686), (720, 738))),
    (82, ((290, 306), (360, 378), (388, 406), (600, 618), (740, 758), (768, 786))),
)
NAV_LIGHTS = ((5, 127), (995, 140), (880, 16))

TOKEN = re.compile(r"[A-Za-z]|-?\d+(?:\.\d+)?")


def to_canvas(d):
    """Map an absolute path in ship units onto canvas pixels."""
    out, pending = [], []
    for tok in TOKEN.findall(d):
        if tok.isalpha():
            out.append(tok)
            continue
        pending.append(float(tok))
        if len(pending) == 2:
            x, y = pending
            out.append("%.1f,%.1f" % (LEFT + x * SCALE, TOP + y * SCALE))
            pending = []
    return " ".join(out)


def attrs(**kw):
    """SVG attributes from keywords, fill_opacity -> fill-opacity."""
    return "".join(' %s="%s"' % (k.replace("_", "-"), v) for k, v in kw.items())


def path(d, **kw):
    return '<path d="%s"%s/>' % (to_canvas(d), attrs(**kw))


def segment(x0, y0, x1, y1, **kw):
    return path("M %s %s L %s %s" % (x0, y0, x1, y1), **kw)


def box(x0, y0, x1, y1, **kw):
    return path("M %s %s L %s %s L %s %s L %s %s Z"
                % (x0, y0, x1, y0, x1, y1, x0, y1), **kw)


def dot(x, y, r, **kw):
    cx, cy = LEFT + x * SCALE, TOP + y * SCALE
    return '<circle cx="%.1f" cy="%.1f" r="%.1f"%s/>' % (cx, cy, r, attrs(**kw))


def capsule(x0, y0, x1, y1, **kw):
    """An upright box with fully rounded top and bottom."""
    r = (x1 - x0) / 2
    return path("M %s %s Q %s %s %s %s Q %s %s %s %s L %s %s "
                "Q %s %s %s %s Q %s %s %s %s Z"
                % (x0, y0 + r, x0, y0, x0 + r, y0, x1, y0, x1, y0 + r,
                   x1, y1 - r, x1, y1, x1 - r, y1, x0, y1, x0, y1 - r), **kw)


def grille(x0, y0, x1, y1, depth):
    """A warp field grille: a slim parallelogram with cross slats."""
    shapes = [path("M %s %s L %s %s L %s %s L %s %s Z"
                   % (x0, y0, x1, y1, x1, y1 + depth, x0, y0 + depth),
                   fill_opacity="0.35")]
    n = max(2, int((x1 - x0) / 9))
    for i in range(1, n):
        x, y = round(x0 + (x1 - x0) * i / n, 1), round(y0 + (y1 - y0) * i / n, 1)
        shapes.append(segment(x, y, x, y + depth))
    return shapes


def skin(d, depth):
    """A ring one pixel wide, depth pixels inside the shape's edge.

    Only valid inside a mask that already hides the outer depth pixels.
    """
    return path(d, stroke_width=2 * depth + 2)


def hull_lines():
    """Thin structure lines inside the hull."""
    lines = [skin(HULL, HULL_SKIN)]
    lines += [segment(x0, y, x1, y) for x0, y, x1 in DECKS]
    lines += [segment(x, y0, x, y1) for x, y0, y1 in BULKHEADS]
    lines.append(capsule(*TURBOLIFT))
    x0, y0, x1, y1 = WARP_CORE
    lines.append(capsule(*WARP_CORE))
    lines += [segment(x0, y, x1, y) for y in range(y0 + 14, y1 - 8, 10)]
    lines.append(path(CARGO_HOLD))
    lines += [box(*c) for c in CARGO_CRATES]
    return lines


def nacelle_lines():
    """Thin structure lines inside the nacelle."""
    lines = [skin(NACELLE, NACELLE_SKIN)]
    lines += [segment(*s) for s in NACELLE_SEAMS]
    lines += [segment(x, 110, x, 170) for x in NACELLE_FRAMES]
    return lines


def accents():
    """Glowing features: bussard, grille, impulse engines, windows."""
    shapes = [path(BUSSARD, fill_opacity="0.55")]
    shapes += grille(*WARP_GRILLE)
    shapes += [path(e, fill_opacity="0.6") for e in IMPULSE_ENGINES]
    shapes.append(box(*WARP_CORE_CHAMBER, fill_opacity="0.45"))
    for y, dashes in WINDOWS:
        shapes += [segment(a, y, b, y, stroke_width="3.5", stroke_linecap="round")
                   for a, b in dashes]
    return shapes


def glazing(accent):
    """Bridge glazing on the forward face, with its top edge on the hull."""
    x0, y0, x1, y1 = GLAZING_SILL

    def sill(x):
        return y0 + (x - x0) * (y1 - y0) / (x1 - x0)

    return ['<g clip-path="url(#hull-clip)">',
            path(BRIDGE_GLAZING, fill=accent, fill_opacity="0.10", stroke=accent,
                 stroke_opacity="0.6", stroke_width="1.2"),
            *[segment(x, 30, x, sill(x), stroke=accent, stroke_opacity="0.5",
                      stroke_width="1") for x in GLAZING_MULLIONS],
            "</g>"]


def mask(mask_id, shown=(), hidden=()):
    """A canvas-sized mask: shown shapes white, then hidden shapes black."""
    return ['<mask id="%s" maskUnits="userSpaceOnUse" x="0" y="0" width="%d" height="%d">'
            % (mask_id, WIDTH, HEIGHT),
            *shown, *hidden, "</mask>"]


def blur(filter_id, deviation):
    return ('<filter id="%s" x="-10%%" y="-30%%" width="120%%" height="160%%">'
            '<feGaussianBlur stdDeviation="%s"/></filter>' % (filter_id, deviation))


def svg(line, accent, pale):
    parts = [path(HULL), path(NACELLE)]
    canvas = '<rect width="%d" height="%d" fill="#fff"/>' % (WIDTH, HEIGHT)
    out = [
        '<svg xmlns="http://www.w3.org/2000/svg" xmlns:xlink="http://www.w3.org/1999/xlink" '
        'width="%d" height="%d" viewBox="0 0 %d %d">' % (WIDTH, HEIGHT, WIDTH, HEIGHT),
        "<defs>",
        blur("soft", 6),
        blur("bright", 7),
        '<clipPath id="hull-clip">', path(HULL), "</clipPath>",
        # A double-width stroke masked to the outside of the silhouette
        # leaves one clean outline around the union of the parts.
        *mask("outside", [canvas], ['<g fill="#000">', *parts, "</g>"]),
        # Hull lines stay off the skin and stop where the nacelle passes in front.
        *mask("hull-inside",
              [path(HULL, fill="#fff")],
              [path(HULL, fill="none", stroke="#000", stroke_width=2 * HULL_SKIN),
               path(NACELLE, fill="#000", stroke="#000", stroke_width=3)]),
        *mask("nacelle-inside",
              [path(NACELLE, fill="#fff")],
              [path(NACELLE, fill="none", stroke="#000", stroke_width=2 * NACELLE_SKIN)]),
        '<g id="outline" mask="url(#outside)" fill="none" stroke="%s" stroke-width="5" '
        'stroke-linejoin="round">' % line, *parts, "</g>",
        '<g id="accents" fill="%s" stroke="%s" stroke-width="1.5" stroke-linejoin="round">'
        % (accent, accent), *accents(), "</g>",
        "</defs>",
        '<g filter="url(#soft)" opacity="0.55"><use xlink:href="#outline"/></g>',
        '<g fill="%s" opacity="0.13">' % line, *parts, "</g>",
        '<g fill="none" stroke="%s" stroke-width="1" stroke-opacity="0.45" '
        'stroke-linejoin="round">' % line,
        '<g mask="url(#hull-inside)">', *hull_lines(), "</g>",
        '<g mask="url(#nacelle-inside)">', *nacelle_lines(), "</g>",
        "</g>",
        # The nacelle's edge where it passes in front of the hull.
        '<g clip-path="url(#hull-clip)">',
        path(NACELLE, fill="none", stroke=line, stroke_width="1.6", stroke_opacity="0.85"),
        "</g>",
        '<g filter="url(#bright)"><use xlink:href="#accents"/></g>',
        '<use xlink:href="#accents"/>',
        *glazing(accent),
        '<use xlink:href="#outline"/>',
        '<g fill="%s">' % pale, *[dot(x, y, 2.6) for x, y in NAV_LIGHTS], "</g>",
        "</svg>",
    ]
    return "\n".join(out) + "\n"


def colour(value):
    if not re.fullmatch(r"#[0-9a-fA-F]{6}", value):
        raise argparse.ArgumentTypeError("expected #rrggbb, got %r" % value)
    return value.lower()


def main():
    parser = argparse.ArgumentParser(description="Print an LCARS cutaway of La Sirena as SVG.")
    parser.add_argument("--line", type=colour, default="#6d748c",
                        help="hull and structure colour")
    parser.add_argument("--accent", type=colour, default="#41c4f7",
                        help="glazing, grille, engines, windows")
    parser.add_argument("--pale", type=colour, default="#d2d5df", help="smallest highlights")
    args = parser.parse_args()
    print(svg(args.line, args.accent, args.pale), end="")


if __name__ == "__main__":
    main()
