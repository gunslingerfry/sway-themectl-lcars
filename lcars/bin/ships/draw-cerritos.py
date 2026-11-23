#!/usr/bin/env python3
"""Draw USS Cerritos (California class) as an LCARS master-systems-display cutaway, SVG on stdout.

Port side elevation, bow to the left: the saucer on top, the swept pylon with its open frame, the
long underslung nacelle, and the top of the centreline pod showing above it. The hull is a flat
fill with decks, bulkheads, and major internal volumes in thin lines; the deflector, bussards, warp
grilles, impulse engines, and windows are picked out in the accent colour. Transparent background,
no text, same output every run.

Usage: draw-cerritos.py [--line COLOR] [--accent COLOR] [--pale COLOR]
"""
import argparse
import math
import random
import re

W, H = 2200, 900
SHIP_PX = 1980                     # overall length (saucer bow to nacelle stern) in px
X0 = 110                           # bow x in px
Y0 = 184.7                         # top of the bridge superstructure in px

# Ship geometry is in units of overall length L: x runs bow (0) to stern (1), y runs down from the
# top of the bridge superstructure; the whole ship is 0.267 L tall. Segments are tuples of points:
# 1 point = L, 2 = Q, 3 = C.

# Saucer: 0.0 to 0.645 L, 0.053 L thick amidships, bridge superstructure 0.022 L above that.
SAUCER_BOW_TOP = (0.006, 0.035)
SAUCER_UPPER = [                                                    # bow to stern
    ((0.071, 0.028),),                                              # forward rim bevel
    ((0.0745, 0.0252),),
    ((0.200, 0.0245),),                                             # forward upper surface
    ((0.209, 0.0172),),
    ((0.241, 0.0168),),
    ((0.2545, 0.0025),),                                            # bridge superstructure
    ((0.380, 0.0025),),
    ((0.3835, 0.0062),),
    ((0.487, 0.0062),),                                             # raised sector aft of bridge
    ((0.490, 0.0115),),
    ((0.510, 0.015), (0.535, 0.021), (0.556, 0.0242)),
    ((0.578, 0.0255),),
    ((0.600, 0.027), (0.625, 0.0315), (0.6405, 0.0355)),            # aft rim bevel
]
SAUCER_STERN = ((0.6465, 0.037), (0.6465, 0.0575), (0.6405, 0.0595))
SAUCER_BOW_BOTTOM = (0.006, 0.062)
SAUCER_LOWER = [                                                    # bow to stern
    ((0.06, 0.0685), (0.12, 0.0725), (0.162, 0.0738)),              # forward lower surface
    ((0.165, 0.0768),),
    ((0.240, 0.0770),),                                             # ventral keel
    ((0.252, 0.0785),),
    ((0.530, 0.0790),),
    ((0.548, 0.0763),),
    ((0.5525, 0.0712),),                                            # keel's aft face (impulse)
    ((0.580, 0.069), (0.615, 0.065), (0.6405, 0.0595)),             # aft lower surface
]
SAUCER_BOW = ((0.0, 0.060), (0.0, 0.037), (0.006, 0.035))
SAUCER_DECKS = [0.0095, 0.017, 0.0245] + [0.0245 + 0.0068 * k for k in range(1, 8)]
SAUCER_SEAMS = [0.056, 0.150, 0.262, 0.383, 0.530, 0.565]          # hull panel joints
SAUCER_VOLUMES = [                                                  # x0, y0, x1, y1
    (0.262, 0.0035, 0.318, 0.0095),                                 # main bridge
    (0.336, 0.0095, 0.350, 0.0721),                                 # computer core
    (0.425, 0.0105, 0.545, 0.0303),                                 # shuttlebay, opening aft
    (0.256, 0.0585, 0.322, 0.0721),                                 # cargo bay over the pylon
    (0.180, 0.0313, 0.235, 0.0449),                                 # holodeck
    (0.400, 0.0381, 0.470, 0.0517),                                 # sickbay
]
BRIDGE_FACE = ((0.241, 0.0168), (0.2545, 0.0025))                  # superstructure's forward face

# Pylon: one swept strut from the keel to the nacelle, open in the middle. Its top and foot run
# into the saucer and nacelle and are masked there.
PYLON_START = (0.2535, 0.074)
PYLON = [
    ((0.3775, 0.074),),
    ((0.429, 0.175),),                                              # trailing edge
    ((0.4355, 0.1875), (0.460, 0.2025), (0.500, 0.2045)),           # fillet onto the nacelle
    ((0.500, 0.212),),
    ((0.3455, 0.212),),                                             # leading edge
]
PYLON_OPENING = [(0.315, 0.090), (0.352, 0.090), (0.399, 0.181), (0.366, 0.181)]

# Warp nacelle (port, nearest): 0.247 to 1.0 L, 0.06 L tall, chamfered stern.
NACELLE_START = (0.252, 0.2155)
HOUSING_TOP = ((0.262, 0.2095), (0.280, 0.2055), (0.300, 0.2045))  # bussard housing, top
HOUSING_BOTTOM_START = (0.290, 0.2645)
HOUSING_BOTTOM = ((0.275, 0.2635), (0.262, 0.259), (0.252, 0.253))
BUSSARD_FACE = ((0.2465, 0.249), (0.2465, 0.2195), NACELLE_START)
NACELLE = [
    HOUSING_TOP,
    ((0.9995, 0.2035),),                                            # top
    ((0.942, 0.2648),),                                             # stern chamfer
    ((0.3745, 0.2648),),                                            # bottom
    ((0.371, 0.2668),),                                             # ventral step
    ((0.314, 0.2668),),
    ((0.310, 0.2645),),
    (HOUSING_BOTTOM_START,),
    HOUSING_BOTTOM,                                                 # bussard housing, bottom
    BUSSARD_FACE,
]
BUSSARD_CAP_X = 0.2615                                              # aft edge of the glowing cap
BUSSARD_RING = (0.298, 0.307)                                       # x span, full housing height
GRILLE_UPPER = ((0.458, 0.2235), (0.957, 0.2235))
GRILLE_LOWER = ((0.470, 0.2455), (0.937, 0.2455))
WARP_COILS = (0.514, 0.930, 0.0155)                                 # first, last, pitch

# Centreline pod: hidden behind the nacelle except for its top, which shows above it.
POD_START = (0.587, 0.1888)
POD = [
    ((0.590, 0.182), (0.596, 0.1765), (0.604, 0.1762)),             # nose
    ((0.733, 0.1762),),                                             # top
    ((0.738, 0.1765), (0.741, 0.182), (0.748, 0.1848)),
    ((0.814, 0.2045),),                                             # aft ramp
    ((0.814, 0.212),),
    ((0.624, 0.212),),
    ((0.620, 0.2035),),
    ((0.600, 0.195), (0.592, 0.1915), (0.587, 0.1888)),             # chin
]
POD_FRAMES = (0.640, 0.690, 0.735)
POD_DECK = 0.1905
WARP_CORE = (0.663, 0.669, 0.1815, 0.215, 0.0045)                  # x0, x1, top, bottom, ring pitch
WARP_CORE_CAP = (0.660, 0.1785, 0.672, 0.1815)                      # matter injector housing
POD_VOLUMES = [(0.660, 0.1785, 0.672, 0.215)]                       # what the core occupies
DEFLECTOR = (0.5992, 0.1913, 0.0058, 0.0021, 24)                    # cx, cy, rx, ry, chin tilt

# Impulse engines: a strip on the keel's aft face.
IMPULSE_FACE = ((0.548, 0.0763), (0.5525, 0.0712))

LINE_W, INNER_W = 2.5, 1.0
HULL_FILL = 0.13


def px(x, y):
    return X0 + x * SHIP_PX, Y0 + y * SHIP_PX


def pt(p):
    return "%.1f,%.1f" % px(*p)


def path_d(start, segments, close=True):
    """SVG path data for a start point and a list of L/Q/C segments in ship units."""
    cmd = {1: "L", 2: "Q", 3: "C"}
    d = ["M" + pt(start)] + [cmd[len(s)] + " ".join(pt(p) for p in s) for s in segments]
    return " ".join(d) + (" Z" if close else "")


def rounded_polygon_d(points, r):
    """Closed path through `points` with each corner rounded off over distance r."""
    d = []
    n = len(points)
    for i, p in enumerate(points):
        a, b = points[i - 1], points[(i + 1) % n]
        da = math.hypot(a[0] - p[0], a[1] - p[1])
        db = math.hypot(b[0] - p[0], b[1] - p[1])
        p_in = (p[0] + (a[0] - p[0]) * r / da, p[1] + (a[1] - p[1]) * r / da)
        p_out = (p[0] + (b[0] - p[0]) * r / db, p[1] + (b[1] - p[1]) * r / db)
        d.append(("M" if i == 0 else "L") + pt(p_in) + " Q" + pt(p) + " " + pt(p_out))
    return " ".join(d) + " Z"


def reverse(start, segments):
    """The same curve run backwards: returns (new_start, new_segments)."""
    points = [start] + [s[-1] for s in segments]
    out = [tuple(reversed(s[:-1])) + (points[i],) for i, s in reversed(list(enumerate(segments)))]
    return points[-1], out


def bezier(p0, seg, t):
    pts = [p0] + list(seg)
    while len(pts) > 1:
        pts = [((1 - t) * a[0] + t * b[0], (1 - t) * a[1] + t * b[1])
               for a, b in zip(pts, pts[1:])]
    return pts[0]


def t_at_x(p0, seg, x):
    """Parameter t where a segment with monotonic x reaches station x."""
    rising = seg[-1][0] > p0[0]
    lo, hi = 0.0, 1.0
    for _ in range(40):
        mid = (lo + hi) / 2
        if (bezier(p0, seg, mid)[0] < x) == rising:
            lo = mid
        else:
            hi = mid
    return lo


def split_cubic(p0, seg, t):
    """Split a cubic at t: returns (first half, second half) as segments."""
    def lerp(a, b):
        return (a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t)
    p1, p2, p3 = seg
    a, b, c = lerp(p0, p1), lerp(p1, p2), lerp(p2, p3)
    d, e = lerp(a, b), lerp(b, c)
    m = lerp(d, e)
    return (a, d, m), (e, c, p3)


def surface_y(start, segments, x):
    """y of a profile running bow to stern at station x, or None outside it."""
    p0 = start
    for seg in segments:
        if p0[0] <= x <= seg[-1][0] and seg[-1][0] > p0[0]:
            return bezier(p0, seg, t_at_x(p0, seg, x))[1]
        p0 = seg[-1]
    return None


def open_spans(lo, hi, cuts):
    """Sub-intervals of [lo, hi] left after removing the (a, b) intervals in cuts."""
    spans = [(lo, hi)]
    for a, b in cuts:
        spans = [s for p, q in spans for s in ((p, min(q, a)), (max(p, b), q)) if s[1] > s[0]]
    return spans


def bussard_cap_d():
    """The glowing cap: the nacelle's own nose contour, closed by a curved aft edge."""
    top, _ = split_cubic(NACELLE_START, HOUSING_TOP,
                         t_at_x(NACELLE_START, HOUSING_TOP, BUSSARD_CAP_X))
    first, bottom = split_cubic(HOUSING_BOTTOM_START, HOUSING_BOTTOM,
                                t_at_x(HOUSING_BOTTOM_START, HOUSING_BOTTOM, BUSSARD_CAP_X))
    return first[-1], [bottom, BUSSARD_FACE, top], cap_back(top[-1], first[-1])


def cap_back(top, bottom):
    """Aft edge of the bussard cap, bulging aft, from top to bottom."""
    bulge = BUSSARD_CAP_X + 0.004
    return ((bulge, top[1] + 0.008), (bulge, bottom[1] - 0.008), bottom)


def face_strip(a, b, inset, width, trim):
    """Closed path data for a strip just inside the hull face a-b, toward normal (uy, -ux)."""
    ux, uy = b[0] - a[0], b[1] - a[1]
    n = math.hypot(ux, uy)
    ux, uy = ux / n, uy / n
    nx, ny = uy, -ux                                    # left normal, into the hull
    a = (a[0] + ux * trim, a[1] + uy * trim)
    b = (b[0] - ux * trim, b[1] - uy * trim)
    corners = [(p[0] + nx * k, p[1] + ny * k) for p in (a, b) for k in (inset, inset + width)]
    return "M%s L%s L%s L%s Z" % tuple(pt(corners[i]) for i in (0, 2, 3, 1))


def upper(x):
    return surface_y(SAUCER_BOW_TOP, SAUCER_UPPER, x)


def lower(x):
    return surface_y(SAUCER_BOW_BOTTOM, SAUCER_LOWER, x)


def saucer_d():
    _, lower_rev = reverse(SAUCER_BOW_BOTTOM, SAUCER_LOWER)
    return path_d(SAUCER_BOW_TOP, SAUCER_UPPER + [SAUCER_STERN] + lower_rev + [SAUCER_BOW])


def attrs(**kw):
    return " ".join('%s="%s"' % (k.rstrip("_").replace("_", "-"), v) for k, v in kw.items())


def line(a, b, **kw):
    (x1, y1), (x2, y2) = px(*a), px(*b)
    return '<line x1="%.1f" y1="%.1f" x2="%.1f" y2="%.1f" %s/>' % (x1, y1, x2, y2, attrs(**kw))


def rect(x0, y0, x1, y1, r=0.0, **kw):
    (a, b), (c, d) = px(x0, y0), px(x1, y1)
    return ('<rect x="%.1f" y="%.1f" width="%.1f" height="%.1f" rx="%.1f" %s/>'
            % (a, b, c - a, d - b, r * SHIP_PX, attrs(**kw)))


def ellipse(cx, cy, rx, ry, tilt=0, **kw):
    x, y = px(cx, cy)
    return ('<ellipse cx="%.1f" cy="%.1f" rx="%.1f" ry="%.1f" '
            'transform="rotate(%g %.1f %.1f)" %s/>'
            % (x, y, rx * SHIP_PX, ry * SHIP_PX, tilt, x, y, attrs(**kw)))


def path(d, **kw):
    return '<path d="%s" %s/>' % (d, attrs(**kw))


def hull_shapes():
    """(id, path data) for each hull part, back to front."""
    pylon = path_d(PYLON_START, PYLON) + " " + rounded_polygon_d(PYLON_OPENING, 0.006)
    return [("pod", path_d(POD_START, POD)), ("pylon", pylon),
            ("saucer", saucer_d()), ("nacelle", path_d(NACELLE_START, NACELLE))]


def defs(shapes):
    d = dict(shapes)
    canvas = 'x="0" y="0" width="%d" height="%d"' % (W, H)
    out = ['<defs>',
           '<filter id="glow" filterUnits="userSpaceOnUse" %s>'
           '<feGaussianBlur stdDeviation="5"/></filter>' % canvas,
           '<filter id="glow-hot" filterUnits="userSpaceOnUse" %s>'
           '<feGaussianBlur stdDeviation="9"/></filter>' % canvas]
    for name in d:
        out.append('<clipPath id="clip-%s"><path d="%s" clip-rule="evenodd"/></clipPath>'
                   % (name, d[name]))
    # The pod sits behind the nacelle; the pylon's ends run into the saucer and nacelle.
    out.append('<mask id="behind-nacelle" maskUnits="userSpaceOnUse" %s>'
               '<rect %s fill="#fff"/><path d="%s" fill="#000"/></mask>'
               % (canvas, canvas, d["nacelle"]))
    out.append('<mask id="pylon-visible" maskUnits="userSpaceOnUse" %s><rect %s fill="#fff"/>'
               '<path d="%s" fill="#000"/><path d="%s" fill="#000"/></mask>'
               % (canvas, canvas, d["saucer"], d["nacelle"]))
    out.append('</defs>')
    return out


def hull(shapes, c):
    masks = {"pod": "url(#behind-nacelle)", "pylon": "url(#pylon-visible)"}
    out = ['<g fill="none" stroke="%s" stroke-width="5" stroke-opacity="0.4" filter="url(#glow)">'
           % c.line]
    for name, d in shapes:
        out.append(path(d, mask=masks[name]) if name in masks else path(d))
    out.append('</g>')
    for name, d in shapes:
        kw = {"mask": masks[name]} if name in masks else {}
        out.append(path(d, fill=c.line, fill_opacity=HULL_FILL, fill_rule="evenodd", stroke=c.line,
                        stroke_width=LINE_W, stroke_opacity=0.9, stroke_linejoin="round", **kw))
    return out


def saucer_interior(c):
    """Decks, bulkheads, and major volumes inside the saucer."""
    out = ['<g clip-path="url(#clip-saucer)" fill="none" stroke="%s" stroke-width="%s">'
           % (c.line, INNER_W)]
    vols = SAUCER_VOLUMES
    for y in SAUCER_DECKS:
        x0 = 0.205 if y < 0.025 else 0.0            # superstructure decks: only above the hull
        cuts = [(v[0], v[2]) for v in vols if v[1] < y < v[3]]
        for a, b in open_spans(x0, 0.65, cuts):
            out.append(line((a, y), (b, y), stroke_opacity=0.24))
    for x in SAUCER_SEAMS:
        cuts = [(v[1], v[3]) for v in vols if v[0] < x < v[2]]
        for a, b in open_spans(0.0, 0.08, cuts):
            out.append(line((x, a), (x, b), stroke_opacity=0.32))

    for x0, y0, x1, y1 in vols:
        out.append(rect(x0, y0, x1, y1, r=0.0015, stroke_opacity=0.55))
    for y in SAUCER_DECKS[1:-1]:                                        # computer core levels
        out.append(line((0.336, y), (0.350, y), stroke_opacity=0.45))
    for x in (0.440, 0.475, 0.510):                                     # parked shuttles
        out.append(path("M%s L%s L%s L%s Z" % (pt((x, 0.0295)), pt((x + 0.004, 0.0215)),
                                               pt((x + 0.020, 0.0215)), pt((x + 0.023, 0.0295))),
                        stroke_opacity=0.5))
    for dx in (0.0, 0.006):                                             # diagonal turbolift
        out.append(line((0.085 + dx, 0.0721), (0.150 + dx, 0.0245), stroke_opacity=0.4))

    # Bulkheads: one or two per deck between seams, scattered but repeatable.
    rng = random.Random(75567)
    bounds = [0.0] + SAUCER_SEAMS + [0.65]
    for top, bottom in zip(SAUCER_DECKS, SAUCER_DECKS[1:]):
        for a, b in zip(bounds, bounds[1:]):
            n = 0 if b - a < 0.05 else 1 if b - a < 0.11 else 2
            for i in range(n):
                x = a + (b - a) * (i + rng.uniform(0.3, 0.7)) / n
                inside = upper(x) < top - 0.001 and lower(x) > bottom + 0.001
                clear = not any(v[0] - 0.004 < x < v[2] + 0.004 and v[1] < bottom and v[3] > top
                                for v in vols)
                if inside and clear:
                    out.append(line((x, top), (x, bottom), stroke_opacity=0.18))
    out.append('</g>')
    return out


def lower_interior(c):
    """Pylon turbolift and conduit, nacelle coils, pod warp core, panel lines."""
    out = ['<g fill="none" stroke="%s" stroke-width="%s">' % (c.line, INNER_W)]
    out.append('<g clip-path="url(#clip-pylon)" mask="url(#pylon-visible)">')
    for dx in (0.0, 0.006):                                             # diagonal turbolift
        out.append(line((0.285 + dx, 0.074), (0.3445 + dx, 0.212), stroke_opacity=0.45))
    out.append(line((0.374, 0.074), (0.432, 0.212), stroke_opacity=0.4))  # power conduit
    for y in (0.110, 0.140, 0.170):                                     # strut panel joints
        x = 0.267 + (y - 0.095) / 1.49
        out.append(line((x + 0.006, y), (x + 0.024, y), stroke_opacity=0.4))
    out.append('</g><g clip-path="url(#clip-nacelle)">')
    out.append(line((0.307, 0.2165), (1.0, 0.2165), stroke_opacity=0.4))  # dorsal band
    out.append(line((0.31, 0.2555), (0.96, 0.2555), stroke_opacity=0.3))
    out.append(line((0.381, 0.2045), (0.405, 0.265), stroke_opacity=0.45))  # housing joint
    out.append(line((0.320, 0.2045), (0.320, 0.2668), stroke_opacity=0.35))
    first, last, pitch = WARP_COILS
    for k in range(int((last - first) / pitch) + 1):                    # warp coils
        x = first + k * pitch
        out.append(line((x, 0.2295), (x, 0.2428), stroke_opacity=0.25))
    for x in (0.338, 0.355):                                            # bussard field coils
        out.append(rect(x, 0.226, x + 0.012, 0.243, r=0.003, stroke_opacity=0.4))
    out.append('</g><g clip-path="url(#clip-pod)" mask="url(#behind-nacelle)">')
    cuts = [(v[0], v[2]) for v in POD_VOLUMES if v[1] < POD_DECK < v[3]]
    for a, b in open_spans(0.607, 0.81, cuts):
        out.append(line((a, POD_DECK), (b, POD_DECK), stroke_opacity=0.35))
    for x in POD_FRAMES:
        out.append(line((x, 0.176), (x, 0.205), stroke_opacity=0.3))
    x0, x1, top, bottom, ring = WARP_CORE                               # warp core, runs on
    out.append(rect(x0, top, x1, bottom, stroke_opacity=0.55))          # down out of view
    out.append(rect(*WARP_CORE_CAP, r=0.001, stroke_opacity=0.55))
    for k in range(1, int((bottom - top) / ring) + 1):
        y = top + k * ring
        out.append(line((x0 - 0.0015, y), (x1 + 0.0015, y), stroke_opacity=0.4))
    out.append('</g></g>')
    return out


def accents(c):
    """Accent features, drawn twice: a blurred copy for glow, then sharp."""
    a = []
    start, nose, back = bussard_cap_d()
    a.append(path(path_d(start, nose + [back]), fill=c.accent, fill_opacity=0.45))
    a.append(path(path_d(nose[-1][-1], [back], close=False), fill="none", stroke=c.accent,
                  stroke_width=1.5))
    a.append('<g clip-path="url(#clip-nacelle)">%s</g>'
             % rect(BUSSARD_RING[0], 0.20, BUSSARD_RING[1], 0.27, fill=c.accent, fill_opacity=0.4,
                    stroke=c.accent, stroke_width=1.2))
    a.append(line((0.316, 0.2235), (0.370, 0.2235), stroke=c.accent, stroke_width=3,
                  stroke_linecap="round", stroke_opacity=0.8))         # bussard light bar
    for (p, q), offsets in ((GRILLE_UPPER, (0.0, 0.0035)), (GRILLE_LOWER, (0.0,))):
        for dy in offsets:
            a.append(line((p[0] + dy * 0.6, p[1] + dy), (q[0] - dy, q[1] + dy), stroke=c.accent,
                          stroke_width=2.6, stroke_linecap="round"))
    for k, y in enumerate((0.2305, 0.2340, 0.2375, 0.2410)):           # grille's stacked front
        a.append(line((0.461 + 0.0035 * k, y), (0.505, y), stroke=c.accent,
                      stroke_width=1.6, stroke_linecap="round", stroke_opacity=0.8))
    cx, cy, rx, ry, tilt = DEFLECTOR
    a.append(ellipse(cx, cy, rx, ry, tilt, fill=c.accent, fill_opacity=0.5, stroke=c.accent,
                     stroke_width=1.4))
    a.append(path(face_strip(*IMPULSE_FACE, inset=0.0011, width=0.0026, trim=0.0005),
                  fill=c.accent, fill_opacity=0.8, stroke=c.accent, stroke_width=1.0,
                  stroke_linejoin="round"))                             # impulse engines
    return ['<g filter="url(#glow-hot)" opacity="0.95">'] + a + ['</g>'] + a


def windows(c):
    """Window rows as short dashes, in groups with gaps; no dash crosses a seam or a volume."""
    rng = random.Random(567)
    out = ['<g stroke="%s" stroke-width="2.2" stroke-linecap="round" stroke-opacity="0.8">'
           % c.accent]

    def row(x0, x1, y, frames, volumes, pitch=0.0085):
        keep_out = [(f - 0.007, f + 0.003) for f in frames]
        keep_out += [(v[0] - 0.006, v[2] + 0.002) for v in volumes
                     if v[1] - 0.002 < y < v[3] + 0.002]
        x = x0
        while x < x1:
            for _ in range(rng.randint(3, 8)):
                if x < x1 and not any(a < x < b for a, b in keep_out):
                    out.append(line((x, y), (x + 0.004, y)))
                x += pitch
            x += rng.uniform(0.010, 0.026)

    row(0.010, 0.630, 0.0415, SAUCER_SEAMS, SAUCER_VOLUMES)            # saucer rim, upper row
    row(0.014, 0.625, 0.0550, SAUCER_SEAMS, SAUCER_VOLUMES)            # saucer rim, lower row
    row(0.392, 0.480, 0.0130, SAUCER_SEAMS, SAUCER_VOLUMES, 0.010)     # superstructure
    row(0.612, 0.725, 0.1835, POD_FRAMES, POD_VOLUMES, 0.011)          # pod
    out.append('</g>')
    return out


def highlights(c):
    """Smallest bright points: bridge windows, deflector core, marker lights."""
    out = ['<g fill="%s">' % c.pale]
    (fx0, fy0), (fx1, fy1) = BRIDGE_FACE
    for y in (0.0058, 0.0130):                                          # bridge viewports
        x = fx0 + (fx1 - fx0) * (fy0 - y) / (fy0 - fy1) + 0.003
        out.append(line((x, y), (x + 0.0025, y), stroke=c.pale, stroke_width=2.0,
                        stroke_linecap="round"))
    for x, y, r in ((DEFLECTOR[0], DEFLECTOR[1], 2.0), (0.0012, 0.0485, 2.2),
                    (0.997, 0.2055, 1.8), (0.6455, 0.0485, 1.8)):
        cx, cy = px(x, y)
        out.append('<circle cx="%.1f" cy="%.1f" r="%.1f"/>' % (cx, cy, r))
    out.append('</g>')
    return out


def colour(value):
    if not re.fullmatch(r"#[0-9a-fA-F]{6}", value):
        raise argparse.ArgumentTypeError("expected #rrggbb, got %r" % value)
    return value.lower()


def main():
    ap = argparse.ArgumentParser(description="Draw USS Cerritos as an LCARS cutaway SVG.")
    ap.add_argument("--line", type=colour, default="#ff7700")
    ap.add_argument("--accent", type=colour, default="#ffaa44")
    ap.add_argument("--pale", type=colour, default="#ffeecc")
    c = ap.parse_args()
    shapes = hull_shapes()
    out = ['<svg xmlns="http://www.w3.org/2000/svg" width="%d" height="%d" viewBox="0 0 %d %d">'
           % (W, H, W, H)]
    out += defs(shapes)
    out += hull(shapes, c)
    out += saucer_interior(c)
    out += lower_interior(c)
    out += accents(c)
    out += windows(c)
    out += highlights(c)
    out.append('</svg>')
    print("\n".join(out))


if __name__ == "__main__":
    main()
