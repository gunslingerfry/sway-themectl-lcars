#!/usr/bin/env python3
"""Draw USS Enterprise NCC-1701-D (Galaxy class) in dorsal plan view as an SVG on stdout.

The bow points left. The style is an LCARS master systems display: a translucent hull with a
glowing outline, a cutaway of decks, bulkheads, and the major internal volumes in thin lines, and
the deflector, bussard collectors, warp field grilles, impulse engines, and windows picked out in
the accent colour. Structures hidden under the saucer are dashed. The background is transparent,
there is no text, and the output is the same on every run.

Usage: draw-enterprise-d-dorsal.py [--line COLOR] [--accent COLOR] [--pale COLOR]
       COLOR is #rrggbb; the defaults are #FF9933, #99CCFF, and #f5f6fa.
"""
import argparse
import math
import re

WIDTH, HEIGHT = 2200, 1500

# Ship coordinates are metres: x runs aft from the bow, y runs out from the centreline.
LENGTH, BEAM = 642.5, 463.7          # TNG Technical Manual overall length and beam
SCALE = 2.9                          # px per metre: the beam fills 90% of the canvas height
X0 = (WIDTH - LENGTH * SCALE) / 2
Y0 = HEIGHT / 2

# Saucer: an ellipse over the full beam and the forward 48.5% of the length (width 1.49 x length),
# its aft rim slightly flattened where the shuttlebay and impulse engines sit.
SAUCER_A = 0.2425 * LENGTH           # fore-aft semi-axis
SAUCER_B = BEAM / 2                  # lateral semi-axis
SAUCER_CX = SAUCER_A                 # centre
FLAT_Y = 72                          # half-width of the flattened aft rim
RIM_T = 25                           # rim rows (phasers, windows, lifeboats) end on this angle

# Engineering hull, starboard half: deflector housing (0.34 L) to stern (0.92 L), 0.2 B wide.
HULL = [(216, 0), (217.5, 20), (223, 34), (236, 41.5), (262, 44.5), (320, 46), (390, 46),
        (450, 44), (500, 40.5), (536, 35), (562, 27), (580, 17), (589, 0)]

# Dorsal neck, starboard half: rises from behind the deflector to the saucer's underside; its aft
# face, with shuttlebays 2 and 3, is at 0.6 L.
NECK = [(242, 0), (246, 26), (258, 44), (282, 49), (312, 41), (338, 37.5), (362, 34),
        (377, 31.5), (385, 26), (387.5, 12), (388, 0)]

# Nacelles: 0.49 L to the stern, 43 m wide, centrelines 0.31 B out. Offsets from the nacelle axis.
NACELLE_Y = 143
NACELLE = [(314, 0), (315.5, 10), (321, 17), (332, 20.5), (350, 21.5), (420, 21.5), (500, 21),
           (570, 19.5), (608, 17), (628, 13), (639, 7), (642.5, 0)]
BUSSARD = [(316.5, 0), (318, 9), (322.5, 15.5), (332, 18.8), (348, 19.8), (355, 11), (357, 0)]
GRILLE_X = (366, 604)                # warp field grilles run between these stations
GRILLE_Y = (8, 15)                   # inner and outer offsets of a grille band from the axis
GRILLE_CELLS = 20                    # cells along each grille band

# Pylons, starboard: swept from the hull's aft flanks (0.67-0.83 L) to the nacelles (0.74-0.89 L).
PYLON_LE = ((430, 30), (442, 62), (458, 98), (474, 132))     # leading edge, root to tip
PYLON_TE = ((535, 26), (540, 62), (555, 100), (572, 132))    # trailing edge, root to tip

# Internal volumes.
BRIDGE = (160, 0)                    # bridge module, deck 1, at the saucer's centre
SHUTTLEBAY_1 = (248, 300, 19)        # main shuttlebay: fore and aft stations, half-width
WARP_CORE = (410, 0)                 # warp core, standing vertically in main engineering
DEFLECTOR_X = 219                    # rim of the main deflector dish, under the saucer

LINE_W, DETAIL_W, FINE_W = 2.5, 1.0, 0.8


# Drawing helpers -------------------------------------------------------------------------------

def px(x, y):
    return X0 + x * SCALE, Y0 + y * SCALE


def pt(x, y):
    return "%.1f,%.1f" % px(x, y)


def attrs(**kw):
    return "".join(' %s="%s"' % (k.replace("_", "-"), v) for k, v in kw.items())


def path(d, **kw):
    return '<path d="%s"%s/>' % (d, attrs(**kw))


def circle(centre, r, **kw):
    x, y = px(*centre)
    return '<circle cx="%.1f" cy="%.1f" r="%.1f"%s/>' % (x, y, r * SCALE, attrs(**kw))


def group(items, **kw):
    return "<g%s>%s</g>" % (attrs(**kw), "".join(items))


def line(a, b):
    return "M%s L%s" % (pt(*a), pt(*b))


def curve(a, control, b):
    return "M%s Q%s %s" % (pt(*a), pt(*control), pt(*b))


def smooth(points, closed=True):
    """A smooth cubic path through the points (Catmull-Rom with chord-scaled tangents)."""
    n = len(points)

    def at(i):
        return points[i % n] if closed else points[max(0, min(n - 1, i))]

    d = ["M" + pt(*points[0])]
    for i in range(n if closed else n - 1):
        p0, p1, p2, p3 = at(i - 1), at(i), at(i + 1), at(i + 2)
        d01, d12, d23 = math.dist(p0, p1), math.dist(p1, p2), math.dist(p2, p3)
        k1, k2 = d12 / (d01 + d12) / 3, d12 / (d12 + d23) / 3
        c1 = (p1[0] + (p2[0] - p0[0]) * k1, p1[1] + (p2[1] - p0[1]) * k1)
        c2 = (p2[0] - (p3[0] - p1[0]) * k2, p2[1] - (p3[1] - p1[1]) * k2)
        d.append("C%s %s %s" % (pt(*c1), pt(*c2), pt(*p2)))
    return " ".join(d) + (" Z" if closed else "")


def mirrored(half, dy=0.0, side=1):
    """Close a half outline (axis to axis) with its mirror image, moved out to dy on `side`."""
    full = half + [(x, -y) for x, y in reversed(half[1:-1])]
    return [(x, side * (dy + y)) for x, y in full]


def flip(points, side):
    return [(x, side * y) for x, y in points]


def half_width(points, x):
    """The half-width of a half outline at station x, by linear interpolation."""
    for (x0, y0), (x1, y1) in zip(points, points[1:]):
        if x0 <= x <= x1:
            return y0 + (y1 - y0) * (x - x0) / (x1 - x0)
    return 0.0


def capsule(centre, length, width):
    """A stadium outline (a rectangle with round ends), its long axis fore and aft."""
    (x, y), r = px(*centre), width * SCALE / 2
    h = length * SCALE / 2 - r
    return ("M%.1f,%.1f h%.1f a%.1f,%.1f 0 0 1 0,%.1f h%.1f a%.1f,%.1f 0 0 1 0,%.1f Z"
            % (x - h, y - r, 2 * h, r, r, 2 * r, -2 * h, r, r, -2 * r))


def bezier(p, u):
    v = 1 - u
    return tuple(v ** 3 * a + 3 * v * v * u * b + 3 * v * u * u * c + u ** 3 * d
                 for a, b, c, d in zip(*p))


def lerp(a, b, f):
    return tuple(p + (q - p) * f for p, q in zip(a, b))


# Saucer ----------------------------------------------------------------------------------------

def saucer_point(f, t):
    """The point at parametric angle t (degrees, 0 = aft) on the saucer ellipse scaled by f."""
    r = math.radians(t)
    return SAUCER_CX + f * SAUCER_A * math.cos(r), f * SAUCER_B * math.sin(r)


def saucer_t(f, y):
    """The parametric angle where the scaled saucer ellipse reaches half-width y, aft side."""
    return math.degrees(math.asin(y / (f * SAUCER_B)))


def saucer_arc(f, t0, t1):
    a, b = saucer_point(f, t0), saucer_point(f, t1)
    large = 1 if (t1 - t0) % 360 > 180 else 0
    return "M%s A%.1f,%.1f 0 %d 1 %s" % (pt(*a), f * SAUCER_A * SCALE, f * SAUCER_B * SCALE,
                                         large, pt(*b))


def saucer_arc_length(f, t0, t1, steps=240):
    """The length in px of the scaled saucer ellipse from angle t0 to t1."""
    pts = [px(*saucer_point(f, t0 + (t1 - t0) * i / steps)) for i in range(steps + 1)]
    return sum(math.dist(a, b) for a, b in zip(pts, pts[1:]))


def fitted_dashes(pattern, length):
    """Scale a dash pattern (ending on a gap) so a path of this length starts and ends on a dash."""
    period = sum(pattern)
    n = max(1, round((length + pattern[-1]) / period))
    k = length / (n * period - pattern[-1])
    return " ".join("%.2f" % (v * k) for v in pattern)


def saucer_row(f, t0, t1, pattern, **kw):
    """A dashed arc of the scaled saucer ellipse whose dashes end exactly at t0 and t1."""
    return path(saucer_arc(f, t0, t1),
                stroke_dasharray=fitted_dashes(pattern, saucer_arc_length(f, t0, t1)), **kw)


def saucer_outline():
    t = saucer_t(1, FLAT_Y)
    x, y = saucer_point(1, t)
    # The flattened aft rim leaves the ellipse along its tangent, so the joins stay smooth.
    tx, ty = SAUCER_A * math.sin(math.radians(t)), SAUCER_B * math.cos(math.radians(t))
    handle = FLAT_Y / 3
    c = x + tx * handle / ty
    return saucer_arc(1, t, 360 - t) + " C%s %s %s Z" % (pt(c, -y + handle), pt(c, y - handle),
                                                         pt(x, y))


def saucer_details():
    out = []
    for f in (0.27, 0.42, 0.57, 0.71, 0.82):        # concentric deck corridors
        t = saucer_t(f, 26 + 8 * f)                  # stop short of the dorsal spine
        out.append(path(saucer_arc(f, t, 360 - t), stroke_opacity=0.42))
    for t in range(40, 321, 20):                    # radial bulkheads
        out.append(path(line(saucer_point(0.27, t), saucer_point(0.82, t)), stroke_opacity=0.3))
    out.append(saucer_row(0.765, RIM_T, 360 - RIM_T, (3.5, 5, 3.5, 5, 3.5, 5, 3.5, 16),
                          stroke_opacity=0.32, stroke_width=4.5))       # lifeboat hatches

    # Dorsal spine: the raised superstructure from the bridge aft to the main shuttlebay.
    for s in (1, -1):
        out.append(path("M%s C%s %s %s" % (pt(185, s * 15), pt(222, s * 17), pt(262, s * 24),
                                            pt(302, s * 27)), stroke_opacity=0.55))
    bx, _ = BRIDGE
    out.append(path(smooth(mirrored([(bx - 27, 0), (bx - 22, 15), (bx - 5, 23), (bx + 14, 21),
                                     (bx + 26, 12), (bx + 29, 0)])), stroke_opacity=0.55))
    out.append(circle(BRIDGE, 12, stroke_opacity=0.75, stroke_width=1.3))
    out.append(circle(BRIDGE, 6, stroke_opacity=0.5))
    out.append(path(line((bx + 13, -8), (bx + 22, -8)) + " " + line((bx + 22, -8), (bx + 22, 8))
                    + " " + line((bx + 22, 8), (bx + 13, 8)), stroke_opacity=0.45))  # lounge

    # Main shuttlebay, opening aft through the rim.
    fore, aft, w = SHUTTLEBAY_1
    out.append(path("M%s L%s L%s L%s Z" % (pt(fore, -w), pt(aft, -w), pt(aft, w), pt(fore, w)),
                    stroke_opacity=0.5))
    for x in (aft - 6, aft - 2.5):
        out.append(path(line((x, -w), (x, w)), stroke_opacity=0.4))
    out.append(path(line((fore + 4, 0), (aft - 8, 0)), stroke_opacity=0.3))
    return out


def saucer_windows():
    return [saucer_row(0.95, RIM_T, 360 - RIM_T, (6, 3, 6, 3, 6, 3, 6, 3, 6, 13),
                       stroke_opacity=0.7, stroke_width=1.6),
            saucer_row(0.981, 152, 208, (15, 5), stroke_opacity=0.8,
                       stroke_width=2.2)]           # Ten Forward, at the bow


def phaser_array():
    """The dorsal saucer phaser array, an elliptical strip just inside the rim."""
    return [path(saucer_arc(0.885, RIM_T, 360 - RIM_T), stroke_width=1.8, stroke_opacity=0.5)]


def impulse_engines():
    """The saucer's impulse engines, flanking the neck on the aft rim."""
    f = 0.965
    t0, t1 = saucer_t(f, 36), RIM_T - 2.5          # outboard ends just short of the rim rows
    return [path(saucer_arc(f, a, b), stroke_width=3.5, stroke_opacity=0.85, stroke_linecap="round")
            for a, b in ((t0, t1), (360 - t1, 360 - t0))]


# Engineering hull and neck ---------------------------------------------------------------------

def hull_details():
    out = []
    xs = [x for x, _ in HULL if 300 <= x <= 562] + [570]
    for s in (1, -1):
        out.append(path(smooth([(x, s * (half_width(HULL, x) - 6)) for x in xs], closed=False),
                        stroke_opacity=0.32))       # deck edge
        out.append(path(line((392, s * 20), (552, s * 20)), stroke_opacity=0.26))
        out.append(path(curve((386, s * 26), (410, s * 22), (432, s * 9)),
                        stroke_opacity=0.4))        # neck's trailing slope down to the hull
    out.append(path(line((388, 0), (582, 0)), stroke_opacity=0.3))     # keel
    for x in range(400, 561, 20):                   # frames
        w = half_width(HULL, x) - 6
        out.append(path(line((x, -w), (x, w)), stroke_opacity=0.22))
    return out


def neck_details():
    out = []
    for s in (1, -1):
        out.append(path("M%s L%s L%s L%s Z" % (pt(350, s * 5), pt(383, s * 5), pt(383, s * 25),
                                                pt(350, s * 25)), stroke_opacity=0.5))  # bay 2, 3
        out.append(path(line((379.5, s * 5), (379.5, s * 25)), stroke_opacity=0.4))
        out.append(path(smooth([(308, s * 35), (338, s * 31.5), (364, s * 28.5), (378, s * 26.5)],
                               closed=False), stroke_opacity=0.3))
    out.append(path(line((306, 0), (350, 0)), stroke_opacity=0.32))
    for x in (322, 336):
        w = half_width(NECK, x) - 7
        out.append(path(line((x, -w), (x, w)), stroke_opacity=0.26))
    return out


def engineering_volumes():
    cx, _ = WARP_CORE
    out = [path(smooth(mirrored([(cx - 20, 0), (cx - 17, 15), (cx - 4, 22), (cx + 14, 22),
                                 (cx + 24, 13), (cx + 27, 0)])), stroke_opacity=0.5),
           circle(WARP_CORE, 4.5, stroke_opacity=0.75, stroke_width=1.3),
           circle(WARP_CORE, 8.5, stroke_opacity=0.45)]
    for s in (1, -1):                               # plasma conduits, ending at the nacelles
        for k in (-1.6, 1.6):
            end_x = 522 - k
            end_y = NACELLE_Y - half_width(NACELLE, end_x)
            out.append(path("M%s C%s %s %s L%s" % (
                pt(cx + 4, s * (6 + k)), pt(cx + 34 - k, s * (12 + k)),
                pt(cx + 62 - k, s * (22 + k)), pt(cx + 74 - k, s * (36 + k)),
                pt(end_x, s * end_y)), stroke_opacity=0.4))
    for x in (490, 510, 530):                       # antimatter storage pods, between frames
        for y in (-11, 11):
            out.append(path(capsule((x, y), 13, 7), stroke_opacity=0.4))
    return out


def deflector():
    """The main deflector's rim, hidden under the saucer: one shallow arc, convex forward."""
    return [path(curve((DEFLECTOR_X + 9, -32), (DEFLECTOR_X - 5, 0), (DEFLECTOR_X + 9, 32)))]


# Pylons and nacelles ---------------------------------------------------------------------------

def pylon_outline(side):
    le, te = flip(PYLON_LE, side), flip(PYLON_TE, side)
    return "M%s C%s %s %s L%s C%s %s %s Z" % (pt(*le[0]), pt(*le[1]), pt(*le[2]), pt(*le[3]),
                                             pt(*te[3]), pt(*te[2]), pt(*te[1]), pt(*te[0]))


def pylon_details(side):
    le, te = flip(PYLON_LE, side), flip(PYLON_TE, side)
    spars = [path(line(lerp(le[0], te[0], f), lerp(le[3], te[3], f)), stroke_opacity=0.32)
             for f in (0.28, 0.72)]
    ribs = [path(line(bezier(le, u), bezier(te, u)), stroke_opacity=0.25) for u in (0.45, 0.72)]
    return spars + ribs


def nacelle_outline(side):
    return smooth(mirrored(NACELLE, NACELLE_Y, side))


def nacelle_details(side):
    yc = side * NACELLE_Y
    out = [path(line((360, yc), (628, yc)), stroke_opacity=0.35)]                     # spine
    for x in range(372, 600, 11):                                                      # coils
        out.append(path(line((x, yc - 6), (x, yc + 6)), stroke_opacity=0.3, stroke_width=FINE_W))
    for s in (1, -1):                                                                  # deck edge
        out.append(path(smooth([(352, yc + s * 18), (500, yc + s * 17.6), (590, yc + s * 15.5)],
                               closed=False), stroke_opacity=0.25))
    out.append(path(curve((612, yc - 17), (608, yc), (612, yc + 17)), stroke_opacity=0.35))
    return out


def bussard(side):
    yc = side * NACELLE_Y
    out = [path(smooth(mirrored(BUSSARD, NACELLE_Y, side)), fill_opacity=0.2, stroke_width=1.5)]
    for x, h in ((324, 15), (333, 17.5), (342, 18.5)):                                 # vanes
        out.append(path(curve((x, yc - h), (x + 5, yc), (x, yc + h)), stroke_opacity=0.6,
                        stroke_width=FINE_W))
    return out


def grilles(side):
    out = []
    x0, x1 = GRILLE_X
    inner, outer = GRILLE_Y
    for s in (1, -1):
        a, b = side * NACELLE_Y + s * inner, side * NACELLE_Y + s * outer
        out.append(path("M%s L%s L%s L%s Z" % (pt(x0 + 3, a), pt(x1, a), pt(x1 - 4, b), pt(x0, b)),
                        fill_opacity=0.15, stroke_width=1.2))
        slats = [line((x, a), (x, b)) for x in [x0 + (x1 - x0) * i / GRILLE_CELLS
                                                 for i in range(1, GRILLE_CELLS)]]
        out.append(path(" ".join(slats), stroke_opacity=0.4, stroke_width=FINE_W))
    return out


# Assembly --------------------------------------------------------------------------------------

def colour(value):
    if not re.fullmatch(r"#[0-9a-fA-F]{6}", value):
        raise argparse.ArgumentTypeError("expected #rrggbb, got %r" % value)
    return value


def mask(name, shown, hidden, start_shown=True):
    """Show the `shown` paths and hide the `hidden` ones, over a shown or hidden canvas."""
    body = ['<rect width="%d" height="%d" fill="%s"/>' % (WIDTH, HEIGHT,
                                                          "#fff" if start_shown else "#000")]
    body += [path(d, fill="#fff") for d in shown] + [path(d, fill="#000") for d in hidden]
    return ('<mask id="%s" maskUnits="userSpaceOnUse" x="0" y="0" width="%d" height="%d">%s</mask>'
            % (name, WIDTH, HEIGHT, "".join(body)))


def blur(name, deviation):
    return ('<filter id="%s" filterUnits="userSpaceOnUse" x="0" y="0" width="%d" height="%d">'
            '<feGaussianBlur stdDeviation="%g"/></filter>' % (name, WIDTH, HEIGHT, deviation))


def main():
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--line", type=colour, default="#FF9933", help="hull lines and fill")
    parser.add_argument("--accent", type=colour, default="#99CCFF", help="lit features")
    parser.add_argument("--pale", type=colour, default="#f5f6fa", help="smallest highlights")
    args = parser.parse_args()

    saucer = saucer_outline()
    hull = smooth(mirrored(HULL))
    neck = smooth(mirrored(NECK))
    nacelles = [nacelle_outline(s) for s in (1, -1)]
    pylons = [pylon_outline(s) for s in (1, -1)]

    # Each part's lines are masked by the parts lying above it: saucer over neck over hull over
    # pylons. The nacelles also lie over the pylons.
    defs = [blur("glow", 6), blur("bloom", 11),
            mask("above-saucer", [], [saucer]),
            mask("above-neck", [], [saucer, neck]),
            mask("above-hull", [], [saucer, neck, hull] + nacelles),
            mask("under-saucer", [saucer], [], start_shown=False)]

    outlines = group([path(d, mask="url(#above-hull)") for d in pylons]
                     + [path(hull, mask="url(#above-neck)"), path(neck, mask="url(#above-saucer)")]
                     + [path(d) for d in nacelles + [saucer]],
                     fill="none", stroke=args.line, stroke_width=LINE_W, stroke_linejoin="round")
    fill = group([path(d) for d in pylons + [hull, neck] + nacelles + [saucer]], fill=args.line,
                 opacity=0.13)
    hidden = group([path(hull)], mask="url(#under-saucer)", fill="none",
                   stroke=args.line, stroke_width=DETAIL_W, stroke_opacity=0.3,
                   stroke_dasharray="7 6")
    hidden_deflector = group(deflector(), fill="none", stroke=args.accent, stroke_width=1.3,
                             stroke_opacity=0.45, stroke_dasharray="5 5", stroke_linecap="round")
    details = group([group(pylon_details(1) + pylon_details(-1), mask="url(#above-hull)"),
                     group(hull_details(), mask="url(#above-neck)"),
                     group(neck_details(), mask="url(#above-saucer)"),
                     group(engineering_volumes() + nacelle_details(1) + nacelle_details(-1)),
                     group(saucer_details())],
                    fill="none", stroke=args.line, stroke_width=DETAIL_W, stroke_linecap="round")
    accents = group(impulse_engines() + saucer_windows() + phaser_array()
                    + bussard(1) + bussard(-1) + grilles(1) + grilles(-1),
                    fill=args.accent, fill_opacity=0, stroke=args.accent, stroke_linejoin="round")
    highlights = [BRIDGE, WARP_CORE, (SAUCER_CX, SAUCER_B - 2.5),
                  (SAUCER_CX, 2.5 - SAUCER_B), (319.5, NACELLE_Y), (319.5, -NACELLE_Y)]
    pale = group([circle(p, 0.75) for p in highlights], fill=args.pale, opacity=0.9)

    print('<svg xmlns="http://www.w3.org/2000/svg" width="%d" height="%d" viewBox="0 0 %d %d">'
          % (WIDTH, HEIGHT, WIDTH, HEIGHT))
    print("<defs>%s</defs>" % "".join(defs))
    print(group([outlines], filter="url(#glow)", opacity=0.6))
    print(group([accents], filter="url(#bloom)", opacity=0.9))
    for layer in (fill, hidden, hidden_deflector, details, outlines, accents, pale):
        print(layer)
    print("</svg>")


if __name__ == "__main__":
    main()
