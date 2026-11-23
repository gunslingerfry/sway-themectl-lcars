#!/usr/bin/env python3
"""Draw Deep Space Nine (Terok Nor, a Cardassian Nor-class station) as an SVG on stdout.

An LCARS master-systems-display cutaway in flat elevation, seen edge-on: the central core with
Ops on top and the fusion core below, the habitat and docking rings as one band, two docking
pylon pairs hooking inward at the sides, and the third pair behind the core with its hooked
tips foreshortened toward the viewer. The background is transparent, there is no text, and
the output is the same on every run.

Usage: draw-deep-space-nine.py [--line COLOR] [--accent COLOR] [--pale COLOR] > ds9.svg
"""
import argparse
import math
import re

SIZE = 1600
UNIT = 720.0                    # pixels per docking-ring radius
CX = CY = SIZE / 2
COS30 = math.cos(math.radians(30))

# All geometry is in docking-ring radii: x to the right, z up, the ring plane at z = 0.
# The side pylon pairs sit 30 degrees off the picture plane; the third pair is directly behind.

# Central core, right half, top to bottom: two smooth runs that meet at the Ops collar.
OPS = [(0.000, 0.262), (0.022, 0.259), (0.034, 0.250),              # sensor dome
       (0.052, 0.243), (0.062, 0.231), (0.063, 0.216),              # Ops module
       (0.057, 0.204), (0.043, 0.197)]                              # Ops underside
CORE_BODY = [(0.042, 0.188), (0.118, 0.180), (0.188, 0.154),        # upper core dome
             (0.234, 0.112), (0.251, 0.064), (0.253, 0.015),        # Promenade rim
             (0.244, -0.042), (0.222, -0.090),                      # Promenade underside
             (0.201, -0.135), (0.189, -0.185), (0.173, -0.240),     # lower core bulb: fusion reactors
             (0.141, -0.295), (0.098, -0.352),                      # lower cone
             (0.050, -0.405), (0.000, -0.440)]                      # fusion exhaust

# Habitat ring and docking ring, seen edge-on as one band; upper right quarter, from inside the core.
HABITAT_IN, HABITAT_OUT, HABITAT_H = 0.41, 0.50, 0.050
DOCK_OUT, DOCK_H = 1.00, 0.035
BAND_START = (0.20, HABITAT_H)
BAND = [
    ("L", (0.468, HABITAT_H)),                                      # habitat ring
    ("Q", (0.498, HABITAT_H), (0.502, DOCK_H)),
    ("L", (0.975, DOCK_H)),                                         # docking ring
    ("C", (0.993, DOCK_H), (DOCK_OUT, 0.020), (DOCK_OUT, 0.0)),
]
DOCK_PORTS = (12, 47, 56)       # azimuths (degrees) of the outer docking ports clear of the pylons

# Upper docking pylon arm in true side profile: centreline, radial depth, and tangential width.
ARM = ((0.955, DOCK_H), (0.975, 0.330), (0.960, 0.645), (0.705, 0.648))
ARM_DEPTH = ((0.0, 0.112), (0.25, 0.078), (0.55, 0.068), (0.80, 0.070), (1.0, 0.066))
ARM_WIDTH = ((0.0, 0.130), (0.30, 0.084), (0.60, 0.062), (0.85, 0.060), (1.0, 0.066))
ARM_FILLET = 0.024              # radius where the pylon flows into the docking ring
ARM_TIP = 0.010                 # how far the square end face sits past the centreline
END_ROUND = 0.006               # corner rounding of the end faces
REAR_CAP = 1.08                 # the rear pylon's end face, relative to its arm width
STATIONS = sorted({i / 40 for i in range(41)} | {0.005, 0.012, 0.9625, 0.9875})


def parse_args():
    def colour(text):
        if not re.fullmatch(r"#[0-9a-fA-F]{6}", text):
            raise argparse.ArgumentTypeError("expected #rrggbb, got %r" % text)
        return text

    parser = argparse.ArgumentParser(description="Print an LCARS cutaway of Deep Space Nine as SVG.")
    parser.add_argument("--line", type=colour, default="#D78017", help="hull and structure colour")
    parser.add_argument("--accent", type=colour, default="#66FFFF", help="lit features")
    parser.add_argument("--pale", type=colour, default="#FFF7A3", help="smallest highlights")
    return parser.parse_args()


# --- geometry helpers -------------------------------------------------------------------------

def xy(p):
    """Station coordinates to an SVG 'x,y' pair."""
    return "%.1f,%.1f" % (CX + p[0] * UNIT, CY - p[1] * UNIT)


def flip_x(p):
    return (-p[0], p[1])


def flip_z(p):
    return (p[0], -p[1])


def interp(knots, s):
    """Value of (s, value) knots at s on a smooth cubic (Hermite) curve, so the hull has no kinks."""
    def slope(i):
        lo, hi = knots[max(i - 1, 0)], knots[min(i + 1, len(knots) - 1)]
        return (hi[1] - lo[1]) / (hi[0] - lo[0])

    for i in range(len(knots) - 1):
        (s0, v0), (s1, v1) = knots[i], knots[i + 1]
        if s <= s1:
            h = s1 - s0
            u = (s - s0) / h
            return ((2 * u ** 3 - 3 * u ** 2 + 1) * v0 + (u ** 3 - 2 * u ** 2 + u) * h * slope(i)
                    + (-2 * u ** 3 + 3 * u ** 2) * v1 + (u ** 3 - u ** 2) * h * slope(i + 1))
    return knots[-1][1]


def bezier(ctrl, t):
    """Point at t on a Bezier curve of any degree (de Casteljau)."""
    pts = list(ctrl)
    while len(pts) > 1:
        pts = [((1 - t) * a[0] + t * b[0], (1 - t) * a[1] + t * b[1]) for a, b in zip(pts, pts[1:])]
    return pts[0]


def catmull(points, before=None, after=None):
    """Cubic segments through `points` from points[0] (Catmull-Rom).

    `before` and `after` are phantom neighbours that set the end tangents; by default the ends
    aim at their nearest point.
    """
    pts = [before or points[0]] + list(points) + [after or points[-1]]
    segs = []
    for i in range(1, len(pts) - 2):
        p0, p1, p2, p3 = pts[i - 1:i + 3]
        c1 = (p1[0] + (p2[0] - p0[0]) / 6, p1[1] + (p2[1] - p0[1]) / 6)
        c2 = (p2[0] - (p3[0] - p1[0]) / 6, p2[1] - (p3[1] - p1[1]) / 6)
        segs.append(("C", c1, c2, p2))
    return segs


def mapped(segs, f):
    return [(kind, *[f(p) for p in pts]) for kind, *pts in segs]


def reverse(start, segs):
    """The same run of segments traced backward, as (new start, segments)."""
    ends = [start] + [pts[-1] for _, *pts in segs]
    out = []
    for i in range(len(segs) - 1, -1, -1):
        kind, *pts = segs[i]
        out.append((kind, *reversed(pts[:-1]), ends[i]))
    return ends[-1], out


def path(start, segs):
    return " ".join(["M" + xy(start)] + [kind + " ".join(xy(p) for p in pts) for kind, *pts in segs])


def outline(start, segs, mirror):
    """Closed outline: `segs` from `start`, then their mirror image run backward.

    The half outline must start and end on the mirror line; `mirror` is flip_x or flip_z.
    """
    _, back = reverse(start, segs)
    return path(start, segs + mapped(back, mirror)) + " Z"


def sampled(start, segs, steps=12):
    """Points along a segment list, curves subdivided."""
    pts, cur = [start], start
    for kind, *ctrl in segs:
        if kind == "L":
            pts.append(ctrl[0])
        else:
            pts.extend(bezier([cur] + ctrl, k / steps) for k in range(1, steps + 1))
        cur = ctrl[-1]
    return pts


def polyline(points):
    return "M" + " L".join(xy(p) for p in points)


def rect(x0, z0, x1, z1, round_=0.0):
    """A rectangle path between corners, optionally with rounded corners."""
    x0, x1 = min(x0, x1), max(x0, x1)
    z0, z1 = min(z0, z1), max(z0, z1)
    k = min(round_, (x1 - x0) / 2, (z1 - z0) / 2)
    if k <= 0:
        return polyline([(x0, z0), (x1, z0), (x1, z1), (x0, z1)]) + " Z"
    return path((x0 + k, z0), [("L", (x1 - k, z0)), ("Q", (x1, z0), (x1, z0 + k)),
                               ("L", (x1, z1 - k)), ("Q", (x1, z1), (x1 - k, z1)),
                               ("L", (x0 + k, z1)), ("Q", (x0, z1), (x0, z1 - k)),
                               ("L", (x0, z0 + k)), ("Q", (x0, z0), (x0 + k, z0))]) + " Z"


def ellipse(x, z, rx, rz):
    """An ellipse path centred on (x, z) with radii in station units."""
    return "M%s A%.1f %.1f 0 1 0 %s A%.1f %.1f 0 1 0 %s Z" % (
        xy((x - rx, z)), rx * UNIT, rz * UNIT, xy((x + rx, z)), rx * UNIT, rz * UNIT, xy((x - rx, z)))


# --- central core -----------------------------------------------------------------------------

def core_half():
    """Right half of the core outline as (start, segments), from the top of Ops to the exhaust."""
    segs = catmull(OPS, before=flip_x(OPS[1]))
    segs.append(("L", CORE_BODY[0]))
    segs += catmull(CORE_BODY, after=flip_x(CORE_BODY[-2]))
    return OPS[0], segs


def core_radius(profile, z):
    """Half-width of the core at height z."""
    best = 0.0
    for (x0, z0), (x1, z1) in zip(profile, profile[1:]):
        if z0 != z1 and min(z0, z1) <= z <= max(z0, z1):
            best = max(best, x0 + (x1 - x0) * (z - z0) / (z1 - z0))
    return best


# --- docking pylons ---------------------------------------------------------------------------

def arm_frame(s):
    """Centreline point, unit tangent, and outward unit normal of the upper arm at s (0 base, 1 tip)."""
    c = bezier(ARM, s)
    a, b = bezier(ARM, max(s - 1e-3, 0)), bezier(ARM, min(s + 1e-3, 1))
    length = math.hypot(b[0] - a[0], b[1] - a[1])
    t = ((b[0] - a[0]) / length, (b[1] - a[1]) / length)
    return c, t, (t[1], -t[0])


def arm_point(s, k):
    """Side-pylon arm point at fraction k of the half-depth off the centreline (+1 outer edge, -1 inner).

    The arm is turned 30 degrees off the picture plane, so its radial profile is foreshortened and
    its tangential width shows as a sideways pad on whichever edge faces left or right.
    """
    c, _, n = arm_frame(s)
    half = interp(ARM_DEPTH, s) / 2 * k
    pad = interp(ARM_WIDTH, s) / 4 * max(-1.0, min(1.0, 2 * n[0])) * k
    return ((c[0] + n[0] * half) * COS30 + pad, c[1] + n[1] * half)


def arm_line(k, s0=0.0, s1=1.0):
    return [arm_point(s, k) for s in STATIONS if s0 <= s <= s1]


def arm_end():
    """Inner x of the square end face, and its bottom and top heights."""
    c = arm_frame(1.0)[0]
    x = (c[0] - ARM_TIP) * COS30 - interp(ARM_WIDTH, 1.0) / 4
    return x, arm_point(1.0, -1)[1], arm_point(1.0, +1)[1]


def side_pylon(side):
    """Outline of one side pylon pair (side=+1 right, -1 left): both arms and the foot they share.

    Each arm flows into the docking ring through a fillet; the two arms are joined by straight
    lines through the ring band, which only ever show as interior crossings.
    """
    base_i, base_o = arm_point(0.0, -1), arm_point(0.0, +1)
    inner = [p for p in arm_line(-1) if p[1] >= DOCK_H + ARM_FILLET]
    outer = [p for p in arm_line(+1) if p[1] >= DOCK_H + ARM_FILLET]
    foot_i, foot_o = (base_i[0] - ARM_FILLET, DOCK_H), (base_o[0] + ARM_FILLET, DOCK_H)
    x_end, z_lo, z_hi = arm_end()
    r = END_ROUND
    upper = [("Q", (base_i[0], DOCK_H), inner[0])] + catmull(inner)
    upper += [("L", (x_end + r, z_lo)), ("Q", (x_end, z_lo), (x_end, z_lo + r)),     # square end face
              ("L", (x_end, z_hi - r)), ("Q", (x_end, z_hi), (x_end + r, z_hi)),
              ("L", outer[-1])]
    upper += catmull(outer[::-1]) + [("Q", (base_o[0], DOCK_H), foot_o)]
    start, lower = reverse(foot_i, upper)
    segs = upper + [("L", flip_z(start))] + mapped(lower, flip_z)

    def view(p):
        return (side * p[0], p[1])
    return path(view(foot_i), mapped(segs, view)) + " Z"


def rear_pylon():
    """Outline of the pylon pair directly behind the core, seen face-on.

    Each arm is a strip of its tangential width, widest at the ring; its hooked tip points at the
    viewer, so only the end face shows at the top, as a blunt cap.
    """
    hw, cap_lo, cap_hi = rear_cap()
    strip = [(-interp(ARM_WIDTH, s) / 2, bezier(ARM, s)[1]) for s in STATIONS]
    strip = [p for p in strip if p[1] < cap_lo - 0.012]
    r = END_ROUND
    segs = [("L", (strip[0][0], 0.0)), ("L", strip[0])] + catmull(strip)
    segs += [("Q", (strip[-1][0], cap_lo), (-hw + r, cap_lo)), ("Q", (-hw, cap_lo), (-hw, cap_lo + r)),
             ("L", (-hw, cap_hi - r)), ("Q", (-hw, cap_hi), (-hw + r, cap_hi)), ("L", (0.0, cap_hi))]
    return [outline((0.0, 0.0), segs, flip_x), outline((0.0, 0.0), mapped(segs, flip_z), flip_x)]


def rear_cap():
    """Half-width and the bottom and top heights of the rear pylon's end face."""
    c = arm_frame(1.0)[0]
    d = interp(ARM_DEPTH, 1.0)
    return interp(ARM_WIDTH, 1.0) / 2 * REAR_CAP, c[1] - d / 2, c[1] + d / 2


# --- interior detail --------------------------------------------------------------------------

def core_lines(profile):
    """Deck lines, section edges, meridians, and internal volumes of the core (clipped to it)."""
    decks = [polyline([(-0.3, z / 1000), (0.3, z / 1000)])  # every 0.025 radii
             for z in range(-425, 262, 25)]
    edges = [polyline([(-0.3, z), (0.3, z)])                 # major bulkhead decks
             for z in (0.197, 0.188, 0.125, 0.068, -0.040, -0.110, -0.258, -0.340)]
    for k in (0.45, 0.80):                                  # meridian panel lines
        edges.append(polyline([(r * k, z) for r, z in profile if z < 0.188]))
        edges.append(polyline([(-r * k, z) for r, z in profile if z < 0.188]))
    volumes = [
        rect(-0.012, -0.400, 0.012, 0.188),                 # central turbolift shaft
        rect(-0.046, 0.206, 0.046, 0.236, 0.008),           # Ops
        rect(-0.120, 0.136, 0.120, 0.170, 0.006),           # upper core habitat levels
        rect(0.140, 0.072, 0.236, 0.122, 0.006),            # Promenade, two levels
        rect(-0.236, 0.072, -0.140, 0.122, 0.006),
        polyline([(0.140, 0.097), (0.236, 0.097)]),
        polyline([(-0.236, 0.097), (-0.140, 0.097)]),
        rect(-0.150, -0.150, 0.150, -0.118, 0.004),         # ore processing and cargo
        rect(-0.130, -0.240, 0.130, -0.172, 0.016),         # fusion reactor chamber
        rect(-0.070, -0.330, 0.070, -0.272, 0.010),         # lower core: reactor support
    ]
    return decks, edges, volumes


def band_lines():
    """Ring edges, decks, bulkheads, and airlock bays inside the ring band."""
    out = []
    for side in (1, -1):
        out.append(polyline([(side * HABITAT_IN, -HABITAT_H), (side * HABITAT_IN, HABITAT_H)]))
        for z in (-0.017, 0.017):                           # habitat ring decks
            out.append(polyline([(side * 0.24, z), (side * HABITAT_OUT, z)]))
        for deg in (20, 42, 56):                            # habitat ring section bulkheads
            x = side * HABITAT_OUT * math.cos(math.radians(deg))
            out.append(polyline([(x, -HABITAT_H), (x, HABITAT_H)]))
        out.append(polyline([(side * HABITAT_OUT, 0.0), (side * 0.975, 0.0)]))   # docking ring deck
        for deg in DOCK_PORTS:                              # docking ring airlock bays and ports
            a = math.radians(deg)
            x, w = side * DOCK_OUT * math.cos(a), 0.034 * math.sin(a)
            out.append(rect(x - w, -0.027, x + w, 0.027, 0.004))
            out.append(ellipse(x, 0.0, 0.018 * math.sin(a), 0.018))
            out.append(ellipse(x, 0.0, 0.011 * math.sin(a), 0.011))
    return out


def side_pylon_lines(side):
    """Spine, trunk, frames, and docking-clamp housing of a side pylon pair."""
    def view(p):
        return (side * p[0], p[1])

    out = []
    for flip in (lambda p: p, flip_z):
        def line(points):
            return polyline([flip(view(p)) for p in points])
        out.append(line(arm_line(0.0, 0.03)))                               # spine
        for k in (-0.45, 0.45):                                             # turbolift trunk
            out.append(line(arm_line(k, 0.05, 0.84)))
        for s in (0.10, 0.22, 0.34, 0.46, 0.58, 0.70, 0.84):                # frames
            out.append(line([arm_point(s, -1), arm_point(s, 1)]))
        clamp = arm_line(0.55, 0.88) + arm_line(-0.55, 0.88)[::-1]          # docking clamp housing
        out.append(line(clamp) + " Z")
    return out


def rear_pylon_lines():
    """Spine, frames, and end-face clamp of the rear pylon pair."""
    hw, cap_lo, cap_hi = rear_cap()
    out = []
    for flip in (lambda p: p, flip_z):
        out.append(polyline([flip((0.0, 0.2)), flip((0.0, cap_lo))]))             # spine
        for s in (0.3, 0.4, 0.5, 0.6, 0.7, 0.76):              # frames, closing up as the arm turns
            half = interp(ARM_WIDTH, s) / 2
            z = bezier(ARM, s)[1]
            out.append(polyline([flip((-half, z)), flip((half, z))]))
        lo, hi = flip((0, cap_lo + 0.012))[1], flip((0, cap_hi - 0.012))[1]
        out.append(rect(-hw + 0.012, lo, hw - 0.012, hi, 0.004))                  # end face
    return out


def rear_clamps():
    """Docking clamps on the rear pylons' end faces, which face the viewer."""
    _, cap_lo, cap_hi = rear_cap()
    mid, h = (cap_lo + cap_hi) / 2, (cap_hi - cap_lo) * 0.28
    return [rect(-0.014, f * mid - h, 0.014, f * mid + h, 0.003) for f in (1, -1)]


# --- lit features -----------------------------------------------------------------------------

def dash(x, z, length, height=0.0045):
    return rect(x - length / 2, z - height / 2, x + length / 2, z + height / 2)


def ring_windows(radius, rows, x_min, x_max, step_deg, length, height=0.0045):
    """Window dashes on a ring's front face, foreshortened toward its ends."""
    out = []
    for deg in range(step_deg // 2, 180, step_deg):
        a = math.radians(deg)
        x, foreshort = radius * math.cos(a), math.sin(a)
        if x_min <= abs(x) <= x_max:
            out.extend(dash(x, z, length * foreshort, height) for z in rows)
    return out


def accent_features(profile):
    """Windows, docking-port lights, and the pylon docking clamps."""
    out = []
    z = 0.097
    out += ring_windows(core_radius(profile, z) - 0.006, (z,), 0.0, 0.25, 20, 0.024, 0.009)  # Promenade
    out += ring_windows(0.060, (0.223,), 0.0, 0.06, 30, 0.010)                  # Ops windows
    out += ring_windows(HABITAT_OUT, (0.026, -0.008), 0.27, 0.488, 5, 0.014)    # habitat ring windows
    for side in (1, -1):
        for deg in DOCK_PORTS:                                                  # docking port lights
            a = math.radians(deg)
            out.append(ellipse(side * DOCK_OUT * math.cos(a), 0.0, 0.005 * math.sin(a), 0.005))
        x_end, z_lo, z_hi = arm_end()
        for flip in (1, -1):
            for s in [0.14 + 0.06 * i for i in range(12)]:                      # pylon windows
                a, b = arm_point(s - 0.008, 0.4), arm_point(s + 0.008, 0.4)
                out.append(polyline([(side * a[0], flip * a[1]), (side * b[0], flip * b[1])]))
            out.append(rect(side * x_end, flip * (z_lo + 0.014),                # docking clamp
                            side * (x_end + 0.009), flip * (z_hi - 0.014), 0.003))
    return out


def quiet_features():
    """Accent outlines drawn without bloom: the fusion reactor and the lower sensor."""
    return [rect(-0.075, -0.214, 0.075, -0.198, 0.008),                        # fusion reactor
            rect(-0.012, -0.434, 0.012, -0.424, 0.004)]                         # lower sensor


def beacons():
    """Small pale points at the side pylon tips."""
    x_end, z_lo, z_hi = arm_end()
    pts = []
    for side in (1, -1):
        pts += [(side * (x_end + 0.004), z_hi - 0.004), (side * (x_end + 0.004), -z_hi + 0.004)]
    return pts


# --- output -----------------------------------------------------------------------------------

def group(paths, **attrs):
    attr = " ".join('%s="%s"' % (k.replace("_", "-"), v) for k, v in attrs.items())
    return "<g %s>%s</g>" % (attr, "".join('<path d="%s"/>' % d for d in paths))


def mask(name, paths, stroke=0):
    """A mask that hides the inside of `paths` (and `stroke` px around them)."""
    return ('<mask id="%s" maskUnits="userSpaceOnUse" x="0" y="0" width="%d" height="%d">'
            '<rect width="%d" height="%d" fill="#fff"/>%s</mask>'
            % (name, SIZE, SIZE, SIZE, SIZE,
               group(paths, fill="#000", stroke="#000", stroke_width=stroke, stroke_linejoin="round")))


def main():
    args = parse_args()
    line, accent, pale = args.line, args.accent, args.pale

    start, half = core_half()
    core = outline(start, half, flip_x)
    profile = sampled(start, half)
    band_r = outline(BAND_START, BAND, flip_z)
    band_l = outline(flip_x(BAND_START), mapped(BAND, flip_x), flip_z)
    bands = [band_r, band_l]
    pylons = [side_pylon(1), side_pylon(-1)]
    hull = bands + [core] + pylons
    rear = rear_pylon()

    decks, edges, volumes = core_lines(profile)
    detail = band_lines() + side_pylon_lines(1) + side_pylon_lines(-1)

    full = 'filterUnits="userSpaceOnUse" x="0" y="0" width="%d" height="%d"' % (SIZE, SIZE)
    out = ['<svg xmlns="http://www.w3.org/2000/svg" width="%d" height="%d" viewBox="0 0 %d %d">'
           % (SIZE, SIZE, SIZE, SIZE)]
    out.append("<defs>")
    out.append('<filter id="glow" %s><feGaussianBlur stdDeviation="7"/></filter>' % full)
    out.append('<filter id="bloom" %s><feGaussianBlur stdDeviation="5"/></filter>' % full)
    out.append('<clipPath id="core-clip"><path d="%s"/></clipPath>' % core)
    out.append(mask("outside-hull", hull))
    out.append(mask("outside-core", [core], 1))
    out.append(mask("behind-hull", hull, 12))
    out.append("</defs>")

    # Union outline: the outer half of a doubled stroke, so overlapping parts share one contour.
    union = group(hull, fill="none", stroke=line, stroke_width="5", stroke_linejoin="round")
    union = '<g mask="url(#outside-hull)">%s</g>' % union

    # Soft glow of the whole outline, behind everything.
    out.append('<g filter="url(#glow)" opacity="0.5">%s</g>' % union)
    # The rear pylon pair, behind the core with a gap around it.
    out.append('<g mask="url(#behind-hull)">')
    out.append(group(rear, fill=line, fill_opacity="0.06", stroke=line, stroke_width="1.6",
                     stroke_opacity="0.42", stroke_linejoin="round"))
    out.append(group(rear_pylon_lines(), fill="none", stroke=line, stroke_width="1", stroke_opacity="0.2"))
    out.append(group(rear_clamps(), fill=accent, fill_opacity="0.3", stroke=accent, stroke_width="1",
                     stroke_opacity="0.45"))
    out.append("</g>")
    # Hull fill as one flat layer, so overlapping parts do not stack.
    out.append(group(hull, fill=line, opacity="0.13"))
    # Cutaway structure.
    out.append('<g clip-path="url(#core-clip)">')
    out.append(group(decks, fill="none", stroke=line, stroke_width="1", stroke_opacity="0.13"))
    out.append(group(edges, fill="none", stroke=line, stroke_width="1", stroke_opacity="0.24"))
    out.append(group(volumes, fill="none", stroke=line, stroke_width="1", stroke_opacity="0.28"))
    out.append("</g>")
    out.append(group(detail, fill="none", stroke=line, stroke_width="1", stroke_opacity="0.3"))
    # Where hull parts cross inside the union: interior weight only.
    out.append(group(pylons + [core], fill="none", stroke=line, stroke_width="1", stroke_opacity="0.4"))
    out.append('<g mask="url(#outside-core)">%s</g>'
               % group(bands, fill="none", stroke=line, stroke_width="1", stroke_opacity="0.4"))
    out.append(union)
    # Lit features: a strong blur under the crisp shapes.
    lit = accent_features(profile)
    out.append(group(lit, fill=accent, stroke=accent, stroke_width="1.4", opacity="0.7",
                     filter="url(#bloom)"))
    out.append(group(lit, fill=accent, stroke=accent, stroke_width="1", stroke_opacity="0.75",
                     fill_opacity="0.65"))
    out.append(group(quiet_features(), fill="none", stroke=accent, stroke_width="1", stroke_opacity="0.45"))
    out.append("<g fill=\"%s\">%s</g>" % (pale, "".join(
        '<circle cx="%.1f" cy="%.1f" r="2.5"/>' % (CX + x * UNIT, CY - z * UNIT) for x, z in beacons())))
    out.append("</svg>")
    print("\n".join(out))


if __name__ == "__main__":
    main()
