#!/usr/bin/env python3
"""Draw the USS Enterprise NCC-1701-D as an LCARS cutaway schematic SVG.

A Galaxy class starship in port side elevation, bow to the left, drawn as
a master systems display line drawing on a transparent 2200x900 canvas,
meant to sit quietly over a starfield. The SVG goes to stdout and is the
same on every run.

Usage: draw-enterprise-d.py [--line COLOR] [--accent COLOR] [--pale COLOR]

Colours are #rrggbb strings; the defaults are #eb943a, #ea9c72, and
#f5f6fa.
"""
import argparse
import random
import re

# Ship geometry is in metres: x aft from the bow, y down from the top of
# the bridge dome. Key proportions, as fractions of the overall length L:
#   height, bridge dome to keel         0.22 L
#   saucer                              bow to 0.49 L, bridge at 0.25 L,
#                                       0.09 L thick at the centre
#   secondary hull                      deflector 0.29 L to stern 0.86 L,
#                                       deepest at 0.40-0.49 L
#   nacelles                            0.47 L to the tail, 0.04 L tall,
#                                       top level with the saucer's rim
#   pylons                              off the top of the hull's stern,
#                                       into the nacelle at 0.75-0.94 L
LENGTH = 642.5          # bow to nacelle tail
TALL = 142.0            # bridge dome to keel
DECK = TALL / 42        # 42 decks, evenly spaced

WIDTH, HEIGHT = 2200, 900
SCALE = WIDTH * 0.9 / LENGTH
X0 = WIDTH * 0.05
Y0 = (HEIGHT - TALL * SCALE) / 2

# A shape is a start point followed by segments: a bare point is a line to
# it, a pair of points a quadratic curve, three points a cubic curve.

# Saucer (primary hull): rounded rim band, cushioned body, lower sensor
# dome, bridge module, and an aft upper surface that falls in one curve
# to the impulse deck.
SAUCER = [
    (9, 24.8),
    ((4, 27.05), (0, 27.8), (0, 31)),           # rounded rim band
    ((0, 34.2), (4, 35.7), (9, 37.2)),
    ((35, 45), (95, 52), (150, 55)),            # ventral surface
    ((154, 55.3), (156, 58), (162, 58)),        # lower sensor dome
    (172, 58),
    ((178, 58), (180, 55.3), (184, 55)),
    ((240, 54), (285, 48), (306, 41)),          # ventral surface aft
    ((312, 39.5), (316, 35), (316, 31)),        # aft rim
    ((316, 28.5), (314.5, 27), (311, 26.3)),    # impulse deck
    ((296, 23.3), (283, 12.95), (262, 12.3)),   # dorsal surface, aft
    ((236, 11.5), (206, 9), (176, 8)),
    ((173, 3.5), (170, 0.3), (165, 0)),         # bridge module
    (153, 0),
    ((148, 0.3), (145, 3.5), (142, 8)),
    ((75, 9), (31, 14.9), (9, 24.8)),           # dorsal surface, forward
]

# Neck (interconnecting dorsal): filleted into the saucer's underside, a
# low fairing that leaves the saucer's aft surface on its tangent, long
# swept trailing edge; its base is in the hull.
NECK = [
    (240, 75),
    ((245, 63), (258, 50.1), (272, 47.9)),      # leading edge fillet
    (284, 42),
    (296, 30),
    ((298.5, 26.5), (300.3, 24.8), (302.2, 23.8)),
    ((308.2, 25.96), (322, 26.4), (332, 28.2)), # dorsal fairing
    ((342, 30), (366, 62), (405, 80)),          # trailing edge
    (405, 88),
]

# Engineering hull (secondary hull): deflector housing under the saucer,
# dish set into its face, keel, and a tapered stern below the pylon.
HULL = [
    (255, 68),
    ((235, 66.5), (208, 66), (196, 67.5)),      # deflector housing top
    ((190, 68.5), (187, 71), (187, 74.5)),      # brow
    ((183.5, 86), (185, 101), (194, 112.5)),    # deflector dish face
    ((197.6, 117.1), (210, 131), (228, 135)),   # chin
    ((255, 141), (285, 142), (315, 142)),       # keel
    ((390, 142), (458, 132), (505, 112)),       # aft ventral surface
    ((524, 104), (540, 97.5), (547, 93.5)),     # tapered stern
    ((551, 90.9), (550, 87.6), (543, 87)),
    ((505, 85), (440, 81.5), (405, 80)),        # dorsal surface
    ((330, 75), (280, 70), (255, 68)),
]

# Port nacelle pylon: rises off the top of the hull's stern and sweeps
# back into the nacelle; its top is in the nacelle. The last segment is
# its root, drawn as a thin seam.
PYLON = [
    (538.5, 86.8),
    ((556, 76), (582, 62), (607, 49)),          # trailing edge
    (480, 49),
    ((468, 68), (442, 89), (416, 97)),          # leading edge
    ((460, 106), (510, 103), (538.5, 86.8)),    # root
]

# Port warp nacelle: bussard nose forward, thinning aft of the bussard,
# tapered end cap.
NACELLE = [
    (330, 38),
    (520, 38),                                  # dorsal line
    ((572, 38), (612, 39.2), (626, 40.6)),
    ((634, 41.4), (642.5, 44.5), (642.5, 47.5)),    # end cap
    ((642.5, 50.5), (636, 52.6), (626, 53.4)),
    ((596, 55.8), (440, 63.2), (345, 63.2)),    # ventral line
    ((318, 63.2), (306, 59), (303, 53)),        # nose
    ((301, 47), (305, 41), (314, 39)),
    ((319, 38.2), (324, 38), (330, 38)),
]
END_CAP_SEAM = 626

# Accent features.
DEFLECTOR = [
    (187, 74.5),
    ((183.5, 86), (185, 101), (194, 112.5)),    # dish face, on the hull line
    (198, 111.2),
    ((190.5, 100.5), (189, 86), (191.5, 75.5)), # back of the dish
]
DEFLECTOR_EMITTER = [
    (188.4, 86),
    ((186.6, 93.5), (189.8, 101)),
    ((189, 93.5), (188.4, 86)),
]
BUSSARD = [                                     # symmetric about y 50.5
    (331, 39.6),
    ((316, 39.6), (304.5, 44), (304.5, 50.5)),
    ((304.5, 57), (316, 61.4), (331, 61.4)),
    ((347, 61.4), (358, 57), (358, 50.5)),      # convex rear
    ((358, 44), (347, 39.6), (331, 39.6)),
]
GRILLE_X = (382, 612)
GRILLE_TOP = 47.4
GRILLE_BOTTOM = (53.4, 51)                      # tapers with the nacelle
GRILLE = [
    (GRILLE_X[0], GRILLE_TOP),
    (GRILLE_X[1], GRILLE_TOP),
    ((615.5, GRILLE_TOP), (615.5, GRILLE_BOTTOM[1]),
     (GRILLE_X[1], GRILLE_BOTTOM[1])),
    (GRILLE_X[0], GRILLE_BOTTOM[0]),
    ((378, GRILLE_BOTTOM[0]), (378, GRILLE_TOP), (GRILLE_X[0], GRILLE_TOP)),
]
IMPULSE_SAUCER = [
    (306, 27), (313.5, 28), ((316, 31), (313.5, 34.5)), (306, 35),
]
IMPULSE_NECK = [(334.4, 29.7), (342.8, 35.85), (341.9, 36.9), (333.75, 31)]


def pt(p):
    """A ship point as canvas "x,y"."""
    return "%.1f,%.1f" % (X0 + p[0] * SCALE, Y0 + p[1] * SCALE)


def is_point(item):
    return isinstance(item[0], (int, float))


def end_of(seg):
    return seg if is_point(seg) else seg[-1]


def path_d(shape, closed=True):
    """SVG path data for a shape."""
    parts = ["M" + pt(shape[0])]
    for seg in shape[1:]:
        if is_point(seg):
            parts.append("L" + pt(seg))
        else:
            op = "Q" if len(seg) == 2 else "C"
            parts.append(op + " ".join(pt(p) for p in seg))
    if closed:
        parts.append("Z")
    return " ".join(parts)


def bezier(ctrl, t):
    pts = list(ctrl)
    while len(pts) > 1:
        pts = [((1 - t) * a[0] + t * b[0], (1 - t) * a[1] + t * b[1])
               for a, b in zip(pts, pts[1:])]
    return pts[0]


def polygon(shape, steps=16):
    """The shape flattened to a list of points."""
    pts = [shape[0]]
    for seg in shape[1:]:
        if is_point(seg):
            pts.append(seg)
        else:
            ctrl = (pts[-1],) + tuple(seg)
            pts.extend(bezier(ctrl, i / steps) for i in range(1, steps + 1))
    return pts


def inside(poly, p):
    x, y = p
    hit = False
    for (x1, y1), (x2, y2) in zip(poly, poly[1:] + poly[:1]):
        if (y1 > y) != (y2 > y) and x < x1 + (y - y1) * (x2 - x1) / (y2 - y1):
            hit = not hit
    return hit


def probes(p, margin):
    x, y = p
    return ((x, y), (x - margin, y), (x + margin, y),
            (x, y - margin), (x, y + margin))


def well_inside(poly, p, margin):
    return all(inside(poly, q) for q in probes(p, margin))


def touches(poly, p, margin):
    """Whether p comes within about `margin` of the shape."""
    return any(inside(poly, q) for q in probes(p, margin))


def line(a, b):
    return '<path d="M%s L%s"/>' % (pt(a), pt(b))


def curve(*pts):
    """An open quadratic (3 points) or cubic (4 points) curve."""
    op = "Q" if len(pts) == 3 else "C"
    return '<path d="M%s %s%s"/>' % (
        pt(pts[0]), op, " ".join(pt(p) for p in pts[1:]))


def rect(x, y, w, h):
    return shape_el([(x, y), (x + w, y), (x + w, y + h), (x, y + h)])


def circle(c, r):
    x, y = pt(c).split(",")
    return '<circle cx="%s" cy="%s" r="%.1f"/>' % (x, y, r * SCALE)


def shape_el(shape, closed=True):
    return '<path d="%s"/>' % path_d(shape, closed)


def group(content, **attrs):
    """A <g> element; underscores in attribute names become hyphens."""
    keys = " ".join('%s="%s"' % (k.replace("_", "-"), v)
                    for k, v in attrs.items())
    return "<g %s>%s</g>" % (keys, content)


def mask(mask_id, shapes):
    """A mask that hides whatever lies inside `shapes`."""
    holes = "".join('<path d="%s" fill="black"/>' % path_d(s) for s in shapes)
    return ('<mask id="%s" maskUnits="userSpaceOnUse" x="0" y="0" '
            'width="%d" height="%d"><rect width="%d" height="%d" '
            'fill="white"/>%s</mask>'
            % (mask_id, WIDTH, HEIGHT, WIDTH, HEIGHT, holes))


def clip(clip_id, shapes):
    return '<clipPath id="%s">%s</clipPath>' % (
        clip_id, "".join(shape_el(s) for s in shapes))


def blur(filter_id, deviation):
    return ('<filter id="%s" filterUnits="userSpaceOnUse" x="0" y="0" '
            'width="%d" height="%d"><feGaussianBlur stdDeviation="%.1f"/>'
            '</filter>' % (filter_id, WIDTH, HEIGHT, deviation))


def deck_y(n):
    """Top of deck n."""
    return (n - 1) * DECK


def structure():
    """Decks and frames through the saucer, neck, and engineering hull."""
    els = [line((-5, deck_y(n)), (560, deck_y(n))) for n in range(2, 43)]
    els += [line((x, 0), (x, TALL)) for x in range(20, 560, 22)]
    return els


def grille_bottom(x):
    """The grille's lower edge at x."""
    (x1, x2), (y1, y2) = GRILLE_X, GRILLE_BOTTOM
    return y1 + (y2 - y1) * (x - x1) / (x2 - x1)


def nacelle_structure():
    """Coil housing, coil bulkheads, end cap seam, and pylon spars."""
    els = [line((300, 43), (END_CAP_SEAM, 43)),
           curve((300, 59), (440, 59.2), (590, 54), (END_CAP_SEAM, 50.6))]
    els += [line((x, 37), (x, 64)) for x in range(394, 612, 16)]
    els += [curve((END_CAP_SEAM, 40.6), (628.5, 47), (END_CAP_SEAM, 53.4)),
            line((472, 66), (566, 66)),
            curve((440, 96), (490, 97), (528, 88))]
    return els


def volumes():
    """The major internal spaces, a little brighter than the deck grid."""
    els = [
        rect(150, 1, 18, deck_y(2) - 1),                    # main bridge
        rect(158, deck_y(3), 8, deck_y(15) - deck_y(3)),    # computer core
        rect(254, 15.4, 24, 6),                             # main shuttlebay
        rect(318, 28.8, 10, 2.5),                           # battle bridge
        rect(204, 89, 22, 12),                              # deflector ctrl
        rect(300, deck_y(36), 66, DECK * 1.6),              # main engineering
        rect(228, 116, 54, 12),                             # cargo bays
        rect(420, 98, 40, 12),                              # aft cargo bays
    ]
    core_x, core_w = 330, 7                                 # warp core
    els.append(rect(core_x, deck_y(22), core_w, deck_y(42) - deck_y(22)))
    els += [line((core_x, y), (core_x + core_w, y))
            for y in range(int(deck_y(23)), int(deck_y(41)), 4)]
    els += [circle((c, deck_y(41) + 1.6), 1.5)              # antimatter pods
            for c in (318, 323, 344, 349)]
    els += [line((x, 12), (x, 50)) for x in (110, 205, 250)]  # turbolifts
    els += [line((x, 70), (x, 145)) for x in (280, 395)]
    els.append(curve((337, deck_y(22)), (380, 80), (440, 86)))  # plasma feed
    return els


def panel_lines():
    return [
        line((10, 26.2), (305, 26.2)),                      # saucer rim band
        line((14, 36.4), (306, 36.4)),
        curve((240, 54), (285, 48), (306, 41)),             # separation seam
        curve((306, 41), (312, 39.5), (316, 35), (316, 31)),
        curve((316, 31), (316, 28.5), (314.5, 27), (311, 26.3)),
        curve((24, 21), (50, 15), (90, 13), (134, 12.5)),   # phaser arrays
        curve((183, 12.5), (215, 13), (245, 14), (264, 15)),
        curve((32, 40.6), (62, 45.2), (100, 48.4), (138, 49.6)),
        line((192, 73), (300, 75.5)),                       # hull strakes
        curve((206, 121), (232, 134), (275, 139.5), (330, 139.5)),
    ]


def windows():
    """Rows of small dashes along the decks where the skin is visible."""
    rng = random.Random(1701)
    saucer, neck, hull = polygon(SAUCER), polygon(NECK), polygon(HULL)
    keep_clear = [polygon(s) for s in (PYLON, NACELLE, DEFLECTOR,
                                        IMPULSE_SAUCER, IMPULSE_NECK)]
    rows = [                    # (part, y, first x, last x)
        (saucer, 29.2, 12, 300), (saucer, 33.4, 12, 300),   # rim band
        (saucer, 17.5, 62, 130), (saucer, 17.5, 186, 250),  # dorsal
        (neck, 58, 255, 300),
        (hull, 84, 205, 400), (hull, 106, 210, 480),
    ]
    els = []
    for poly, y, start, end in rows:
        x = start + rng.uniform(0, 3)
        while x < end:
            a, b = (x, y), (x + 2.4, y)
            visible = (well_inside(poly, a, 2.2) and well_inside(poly, b, 2.2)
                       and not any(touches(k, a, 2.5) or touches(k, b, 2.5)
                                   for k in keep_clear))
            if visible and rng.random() > 0.15:
                els.append(line(a, b))
            x += rng.choice((5, 6, 6, 11))
    # Ten Forward's tall windows on the leading edge.
    els += [line((x, 30.6), (x, 33.2)) for x in (5, 7.6, 10.2)]
    return els


def accents():
    shapes = (DEFLECTOR, DEFLECTOR_EMITTER, BUSSARD, GRILLE,
              IMPULSE_SAUCER, IMPULSE_NECK)
    els = [shape_el(s) for s in shapes]
    els += [line((x, GRILLE_TOP + 1.2), (x, grille_bottom(x) - 1.2))
            for x in range(394, GRILLE_X[1], 16)]           # grille segments
    return els


def highlights():
    spots = ((157.5, 0.2), (188.3, 93.5), (333.5, deck_y(36) + 3),
             (0.9, 31), (641.8, 47.5))
    return [circle(c, 0.8) for c in spots]


def colour_arg(value):
    if not re.match(r"^#[0-9a-fA-F]{6}$", value):
        raise argparse.ArgumentTypeError("expected #rrggbb, got %r" % value)
    return value.lower()


def build_svg(line_colour, accent_colour, pale_colour):
    centre, near = [SAUCER, NECK, HULL], [PYLON, NACELLE]
    # Each outline is masked where another part covers it, so only the
    # silhouette and the near side's own edges show.
    outline = "".join((
        group(shape_el(SAUCER), mask="url(#m-saucer)"),
        group(shape_el(NECK), mask="url(#m-neck)"),
        group(shape_el(HULL), mask="url(#m-hull)"),
        group(shape_el(PYLON[:-1], closed=False), mask="url(#m-pylon)"),
        shape_el(NACELLE),
    ))
    pylon_root = shape_el([end_of(PYLON[-2]), PYLON[-1]], closed=False)
    accent = "".join(accents())
    lights = "".join(windows())
    spots = "".join(highlights())

    defs = "".join((
        blur("glow", 6), blur("glow-accent", 10), blur("glow-tight", 2.5),
        clip("c-centre", centre), clip("c-near", near),
        mask("m-near", near),
        mask("m-saucer", [NECK, HULL] + near),
        mask("m-neck", [SAUCER, HULL] + near),
        mask("m-hull", [SAUCER, NECK] + near),
        mask("m-pylon", [NACELLE]),
    ))
    thin = dict(fill="none", stroke=line_colour, stroke_width=1)
    layers = [
        # Glow: a blurred copy of the outline, a stronger one on accents.
        group(outline, fill="none", stroke=line_colour, stroke_width=5,
              stroke_linejoin="round", opacity=0.45, filter="url(#glow)"),
        group(accent, fill="none", stroke=accent_colour, stroke_width=4,
              opacity=0.55, filter="url(#glow-accent)"),
        group(lights, fill="none", stroke=accent_colour, stroke_width=2.5,
              opacity=0.35, filter="url(#glow-tight)"),
        # Hull fill as one group, so overlapping parts do not darken.
        group("".join(shape_el(s) for s in centre + near),
              fill=line_colour, opacity=0.13),
        # Cutaway: deck grid, major volumes, panel lines.
        group("".join(structure()), opacity=0.16,
              clip_path="url(#c-centre)", mask="url(#m-near)", **thin),
        group("".join(volumes() + panel_lines()), opacity=0.4,
              clip_path="url(#c-centre)", mask="url(#m-near)", **thin),
        group("".join(nacelle_structure()), opacity=0.3,
              clip_path="url(#c-near)", **thin),
        group(pylon_root, fill="none", stroke=line_colour, stroke_width=1.2,
              opacity=0.5, mask="url(#m-pylon)"),
        # Outline, accents, windows, and the pale pin lights on top.
        group(outline, fill="none", stroke=line_colour, stroke_width=2.5,
              stroke_linejoin="round", opacity=0.95),
        group(accent, fill=accent_colour, fill_opacity=0.2,
              stroke=accent_colour, stroke_width=1.3, opacity=0.95),
        group(lights, fill="none", stroke=accent_colour, stroke_width=1.8,
              stroke_linecap="round", opacity=0.5),
        group(spots, fill=pale_colour, opacity=0.9,
              filter="url(#glow-tight)"),
        group(spots, fill=pale_colour),
    ]
    return "\n".join(
        ['<svg xmlns="http://www.w3.org/2000/svg" width="%d" height="%d" '
         'viewBox="0 0 %d %d">' % (WIDTH, HEIGHT, WIDTH, HEIGHT),
         "<defs>%s</defs>" % defs]
        + layers + ["</svg>"])


def main():
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--line", type=colour_arg, default="#eb943a")
    parser.add_argument("--accent", type=colour_arg, default="#ea9c72")
    parser.add_argument("--pale", type=colour_arg, default="#f5f6fa")
    args = parser.parse_args()
    print(build_svg(args.line, args.accent, args.pale))


if __name__ == "__main__":
    main()
