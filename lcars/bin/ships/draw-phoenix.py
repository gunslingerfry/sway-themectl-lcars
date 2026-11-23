#!/usr/bin/env python3
"""Draw Zefram Cochrane's Phoenix as an LCARS cutaway schematic, SVG on stdout.

Dorsal plan view, nose to the left, with both warp nacelles swung out on their
pylons. The nacelles deploy sideways, so this is the one orthographic view that
shows both of them; a side elevation would hide one behind the other. The hull
is the Titan II second stage with the command capsule on its nose; the cockpit,
warp core, and engine cluster are drawn inside it. Proportions are measured
from the Official Starships Collection plan view. The background is transparent
and the output is the same on every run.

Usage: draw-phoenix.py [--line COLOR] [--accent COLOR] [--pale COLOR] > phoenix.svg
"""
import argparse
import math
import re

WIDTH, HEIGHT = 2200, 800
MARGIN = 0.05

# Proportions, in units of the ship's length L (nose tip to nozzle exit).
# u runs aft from the nose, y runs out from the centreline (negative is up).
CAPSULE_R = 0.0812              # command capsule, wider than the Titan body
CAPSULE_END = 0.2375
RING_R, RING = 0.0605, (0.2375, 0.2835)     # adapter ring behind the capsule
EQUIP_R, EQUIP = 0.0663, (0.2835, 0.358)    # equipment section
BODY_R, BODY = 0.0613, (0.358, 0.6795)      # Titan II second stage, 3.05 m across
FLANGE_R, FLANGE = 0.0661, (0.6795, 0.708)  # aft flange
NECK_R = 0.0326                             # thrust structure neck
EXIT_R = 0.067                              # nozzle exit

NAC_Y = 0.2235                  # nacelle axis distance from the hull axis
NAC_R = 0.0224                  # nacelle tube radius
NAC_FRONT, NAC_DOME, NAC_RING = 0.4325, 0.452, 0.459   # dome tip, dome base, collar
NAC_HOUSING = 0.495             # aft end of the forward housing
NAC_BLOCK, NAC_TIP, NAC_CHISEL = 0.803, 0.866, 0.818   # tail block, outer tip, inner corner
DOME_R, COLLAR_R, BLOCK_R = 0.0205, 0.0245, 0.027

PYLON_U = 0.565                 # pylon centreline where it meets the hull
PYLON_W = 0.028                 # pylon width, measured along the hull
PYLON_SWEEP = 0.537             # forward travel per unit of outward travel
ROOT_FILLET, TIP_FILLET = 0.008, 0.016

EXTENT_X = 1.0
EXTENT_Y = 2 * (NAC_Y + BLOCK_R)
S = min(WIDTH * (1 - 2 * MARGIN) / EXTENT_X, HEIGHT * (1 - 2 * MARGIN) / EXTENT_Y)
X0 = (WIDTH - EXTENT_X * S) / 2
Y0 = HEIGHT / 2

layers = {name: [] for name in
          ("silhouette", "outline", "major", "minor", "accent", "accent_fill", "windows", "pale")}


# ---------------------------------------------------------------- geometry
# A path is a list of commands in ship units: ("M", p), ("L", p), ("Q", c, p),
# ("C", c1, c2, p), ("A", rx, ry, sweep, p), ("Z",).

def fmt(p):
    return "%.1f,%.1f" % (X0 + p[0] * S, Y0 + p[1] * S)


def path_d(cmds):
    out = []
    for cmd in cmds:
        op = cmd[0]
        if op == "Z":
            out.append("Z")
        elif op == "A":
            _, rx, ry, sweep, p = cmd
            out.append("A%.1f,%.1f 0 0 %d %s" % (rx * S, ry * S, sweep, fmt(p)))
        else:
            out.append(op + " ".join(fmt(p) for p in cmd[1:]))
    return " ".join(out)


def flip(cmds):
    """The path mirrored about the hull axis."""
    out = []
    for cmd in cmds:
        if cmd[0] == "Z":
            out.append(cmd)
        elif cmd[0] == "A":
            _, rx, ry, sweep, (x, y) = cmd
            out.append(("A", rx, ry, 1 - sweep, (x, -y)))
        else:
            out.append((cmd[0],) + tuple((x, -y) for x, y in cmd[1:]))
    return out


def reverse(cmds):
    """The same open path traced from its end back to its start."""
    segments, current = [], cmds[0][1]
    for cmd in cmds[1:]:
        segments.append((current, cmd))
        current = cmd[-1]
    out = [("M", current)]
    for begin, cmd in reversed(segments):
        op = cmd[0]
        if op == "L":
            out.append(("L", begin))
        elif op == "Q":
            out.append(("Q", cmd[1], begin))
        elif op == "C":
            out.append(("C", cmd[2], cmd[1], begin))
        elif op == "A":
            out.append(("A", cmd[1], cmd[2], 1 - cmd[3], begin))
    return out


def symmetric(top):
    """Close an upper profile into a shape that is symmetric about the axis."""
    bottom = reverse(flip(top))
    return top + [("L", bottom[0][1])] + bottom[1:] + [("Z",)]


def bezier(ctrl, t):
    pts = list(ctrl)
    while len(pts) > 1:
        pts = [((1 - t) * a[0] + t * b[0], (1 - t) * a[1] + t * b[1])
               for a, b in zip(pts, pts[1:])]
    return pts[0]


def sample(cmds, steps=32):
    """Points along a path of lines and curves, for measuring it."""
    current = cmds[0][1]
    pts = [current]
    for cmd in cmds[1:]:
        if cmd[0] in "QC":
            ctrl = (current,) + cmd[1:]
            pts.extend(bezier(ctrl, i / steps) for i in range(1, steps + 1))
        else:
            pts.append(cmd[-1])
        current = cmd[-1]
    return pts


def radius_at(pts, x):
    """Half-width of an upper hull profile at station x."""
    for (x0, y0), (x1, y1) in zip(pts, pts[1:]):
        if x0 <= x <= x1 and x1 > x0:
            return -(y0 + (y1 - y0) * (x - x0) / (x1 - x0))
    return 0.0


def lerp(a, b, t):
    return (a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t)


def toward(p, q, d):
    """The point a distance d from p in the direction of q."""
    length = math.hypot(q[0] - p[0], q[1] - p[1])
    return lerp(p, q, d / length)


def rounded_corner(before, corner, after, d):
    """Commands that turn the corner between two straight edges with a fillet of size d."""
    return [("L", toward(corner, before, d)), ("Q", corner, toward(corner, after, d))]


def rounded_rect(x0, y0, x1, y1, r):
    return [("M", (x0 + r, y0)), ("L", (x1 - r, y0)), ("A", r, r, 1, (x1, y0 + r)),
            ("L", (x1, y1 - r)), ("A", r, r, 1, (x1 - r, y1)),
            ("L", (x0 + r, y1)), ("A", r, r, 1, (x0, y1 - r)),
            ("L", (x0, y0 + r)), ("A", r, r, 1, (x0 + r, y0)), ("Z",)]


def circle(c, r):
    x, y = c
    return [("M", (x - r, y)), ("A", r, r, 1, (x + r, y)), ("A", r, r, 1, (x - r, y)), ("Z",)]


# ---------------------------------------------------------------- drawing

def shape(cmds):
    layers["silhouette"].append('<path d="%s"/>' % path_d(cmds))
    layers["outline"].append('<path d="%s"/>' % path_d(cmds))


def stroke(layer, cmds):
    layers[layer].append('<path d="%s"/>' % path_d(cmds))


def line(layer, p, q):
    stroke(layer, [("M", p), ("L", q)])


def both(layer, cmds):
    """Stroke a path and its mirror image below the axis."""
    stroke(layer, cmds)
    stroke(layer, flip(cmds))


def accent_shape(cmds):
    """A filled and outlined accent feature, and its mirror image."""
    for c in (cmds, flip(cmds)):
        layers["accent_fill"].append('<path d="%s"/>' % path_d(c))
        stroke("accent", c)


def dot(layer, p, radius):
    x, y = fmt(p).split(",")
    layers[layer].append('<circle cx="%s" cy="%s" r="%.1f"/>' % (x, y, radius))


def frame(layer, pts, x, inset=0.97):
    """A bulkhead across the hull at station x."""
    r = radius_at(pts, x) * inset
    line(layer, (x, -r), (x, r))


# ---------------------------------------------------------------- ship parts

def pylon_corners():
    """Leading and trailing edge of the upper pylon, each as (hull root, nacelle tip)."""
    inner = NAC_Y - NAC_R
    run = PYLON_SWEEP * (inner - BODY_R)
    lead = ((PYLON_U - PYLON_W / 2, -BODY_R), (PYLON_U - PYLON_W / 2 - run, -inner))
    trail = ((PYLON_U + PYLON_W / 2, -BODY_R), (PYLON_U + PYLON_W / 2 - run, -inner))
    return lead, trail


def hull_fore():
    """Upper profile from the nose tip to the pylon: capsule, adapter ring, equipment section."""
    return [("M", (0.0, 0.0)),
            ("C", (0.0, -0.015), (0.029, -0.029), (0.049, -0.0385)),      # nose cap
            ("C", (0.089, -0.0565), (0.160, -CAPSULE_R), (0.190, -CAPSULE_R)),   # capsule
            ("L", (CAPSULE_END, -CAPSULE_R)),
            ("L", (CAPSULE_END, -RING_R)),                                  # adapter ring
            ("L", (RING[1] - 0.001, -RING_R)),
            ("L", (EQUIP[0] + 0.001, -EQUIP_R)),                            # equipment section
            ("L", (EQUIP[1] - 0.002, -EQUIP_R)),
            ("L", (BODY[0], -BODY_R))]                                      # Titan body


def hull_aft():
    """Upper profile from the pylon to the nozzle exit: flange, engine cluster, nozzle."""
    waist = (0.917, -0.0355)
    return [("L", (BODY[1], -BODY_R)),
            ("L", (FLANGE[0] + 0.002, -FLANGE_R)),                          # aft flange
            ("L", (FLANGE[1], -FLANGE_R)),
            ("L", (FLANGE[1], -NECK_R)),                                    # neck
            ("L", (0.721, -NECK_R)),
            ("L", (0.757, -0.0722)),                                        # cluster fairing
            ("L", (0.795, -0.0615)),
            ("L", (0.812, -0.0615)),
            ("L", (0.815, -0.053)),                                         # feed manifolds
            ("L", (0.846, -0.053)),
            ("Q", (0.846, -0.068), (0.851, -0.068)),                        # gimbal ring
            ("L", (0.862, -0.068)),
            ("Q", (0.867, -0.068), (0.867, -0.059)),
            ("L", (0.902, -0.059)),                                         # turbopump housing
            ("C", (0.911, -0.059), (0.909, waist[1]), waist),               # rounded throat
            ("C", (0.924, waist[1]), (0.955, -0.050), (1.0, -EXIT_R))]      # bell


def nacelle_outline():
    """Upper pylon and nacelle, traced from the leading-edge root round to the trailing edge."""
    (lead_root, lead_tip), (trail_root, trail_tip) = pylon_corners()
    inner, outer = -(NAC_Y - NAC_R), -(NAC_Y + NAC_R)
    return (rounded_corner((BODY[0], -BODY_R), lead_root, lead_tip, ROOT_FILLET)
            + rounded_corner(lead_root, lead_tip, (NAC_RING, inner), TIP_FILLET)
            + [("L", (NAC_RING, inner)),                                    # collar
               ("L", (NAC_RING, -(NAC_Y - COLLAR_R))),
               ("L", (NAC_DOME, -(NAC_Y - COLLAR_R))),
               ("L", (NAC_DOME, -(NAC_Y - DOME_R))),
               ("A", NAC_DOME - NAC_FRONT, DOME_R, 1, (NAC_DOME, -(NAC_Y + DOME_R))),  # dome
               ("L", (NAC_DOME, -(NAC_Y + COLLAR_R))),
               ("L", (NAC_RING, -(NAC_Y + COLLAR_R))),
               ("L", (NAC_RING, outer)),
               ("L", (NAC_BLOCK, outer)),                                   # coil tube
               ("L", (NAC_BLOCK, -(NAC_Y + BLOCK_R))),                      # tail block
               ("L", (NAC_TIP, -(NAC_Y + BLOCK_R))),
               ("L", (NAC_CHISEL, inner))]                                  # chisel tail
            + rounded_corner((NAC_CHISEL, inner), trail_tip, trail_root, TIP_FILLET)
            + rounded_corner(trail_tip, trail_root, (BODY[1], -BODY_R), ROOT_FILLET))


def hull():
    """The whole silhouette as one outline, so no edge runs across a pylon root."""
    shape(symmetric(hull_fore() + nacelle_outline() + hull_aft()))
    return sample(hull_fore() + hull_aft())


def nacelles():
    """Bussard domes, collars, coil panels, and the warp field grille on the outboard edge."""
    y, r = -NAC_Y, NAC_R
    rx = NAC_DOME - NAC_FRONT
    dome = [("M", (NAC_DOME, y - DOME_R)), ("A", rx, DOME_R, 0, (NAC_FRONT, y)),
            ("A", rx, DOME_R, 0, (NAC_DOME, y + DOME_R)), ("Z",)]
    accent_shape(dome)
    both("accent", [("M", (NAC_DOME, y - 0.55 * DOME_R)),
                    ("A", 0.55 * rx, 0.55 * DOME_R, 0, (NAC_DOME, y + 0.55 * DOME_R))])
    both("minor", [("M", (NAC_RING, y - COLLAR_R * 0.96)), ("L", (NAC_RING, y + COLLAR_R * 0.96))])
    both("major", [("M", (NAC_HOUSING, y - r * 0.96)), ("L", (NAC_HOUSING, y + r * 0.96))])
    both("minor", [("M", (NAC_BLOCK, y - r * 0.96)), ("L", (NAC_BLOCK, y + r * 0.96))])
    # grille channel, then the coil panel seams that stop at it
    channel = y - 0.35 * r
    both("minor", [("M", (0.521, channel)), ("L", (0.790, channel))])
    for x in (0.551, 0.578, 0.620, 0.666, 0.709, 0.754):
        both("minor", [("M", (x, channel)), ("L", (x, y + r * 0.92))])
    # warp field grille along the outboard edge
    accent_shape(rounded_rect(0.542, y - 0.94 * r, 0.788, y - 0.62 * r, 0.16 * r))
    # louvre panel on the chisel tail, parallel to its cut
    both("minor", [("M", (NAC_CHISEL - 0.012, y + r * 0.92)),
                   ("L", (NAC_TIP - 0.012, y - BLOCK_R * 0.92))])


def pylons():
    """Swing-out arms: centre spar, lightening slot, root hinge, and the power conduit."""
    (lead_root, lead_tip), (trail_root, trail_tip) = pylon_corners()
    root, tip = lerp(lead_root, trail_root, 0.5), lerp(lead_tip, trail_tip, 0.5)
    slot = [lerp(root, tip, 0.30), lerp(root, tip, 0.78)]
    nx, ny = (tip[1] - root[1]), -(tip[0] - root[0])          # normal to the spar
    n = math.hypot(nx, ny)
    w = 0.0045
    off = (nx / n * w, ny / n * w)
    outline_slot = [("M", (slot[0][0] + off[0], slot[0][1] + off[1])),
                    ("L", (slot[1][0] + off[0], slot[1][1] + off[1])),
                    ("A", w, w, 1, (slot[1][0] - off[0], slot[1][1] - off[1])),
                    ("L", (slot[0][0] - off[0], slot[0][1] - off[1])),
                    ("A", w, w, 1, (slot[0][0] + off[0], slot[0][1] + off[1])), ("Z",)]
    both("minor", outline_slot)
    hinge = lerp(root, tip, 0.07)
    both("major", circle(hinge, 0.0065))
    both("minor", circle(lerp(root, tip, 0.93), 0.0055))
    # power conduit: core, out through the hull, up the arm, into the nacelle
    both("major", [("M", (PYLON_U, -0.024)), ("L", (PYLON_U, -BODY_R)),
                   ("L", lerp(root, tip, 0.30))])
    both("major", [("M", lerp(root, tip, 0.78)), ("L", lerp(root, tip, 0.93))])


def cockpit():
    """Pressure shell, instrument console, three crew seats, and the aft locker."""
    shell = [("M", (0.228, -0.068)), ("L", (0.190, -0.068)),
             ("C", (0.160, -0.068), (0.110, -0.054), (0.082, -0.042)),
             ("Q", (0.058, -0.030), (0.058, 0.0)),
             ("Q", (0.058, 0.030), (0.082, 0.042)),
             ("C", (0.110, 0.054), (0.160, 0.068), (0.190, 0.068)),
             ("L", (0.228, 0.068)), ("Z",)]
    stroke("major", shell)
    console = [("M", (0.124, -0.044)), ("Q", (0.116, 0.0), (0.124, 0.044)),
               ("L", (0.134, 0.046)), ("Q", (0.126, 0.0), (0.134, -0.046)), ("Z",)]
    stroke("minor", console)
    for c in (-0.034, 0.0, 0.034):                                      # three crew seats
        stroke("minor", rounded_rect(0.148, c - 0.012, 0.184, c + 0.012, 0.005))
        line("minor", (0.171, c - 0.012), (0.171, c + 0.012))
    stroke("minor", rounded_rect(0.198, -0.050, 0.222, 0.050, 0.006))  # aft locker
    line("minor", (0.049, -0.0385), (0.049, 0.0385))                   # nose cap seam


def windows(pts):
    """Canopy panes as short dashes: two over the crew, one on each flank of the capsule."""
    both("windows", [("M", (0.092, -0.021)), ("L", (0.122, -0.021))])
    x0, x1 = 0.101, 0.128
    both("windows", [("M", (x0, -(radius_at(pts, x0) - 0.0055))),
                     ("L", (x1, -(radius_at(pts, x1) - 0.0055)))])


def equipment(pts):
    """Bulkheads behind the capsule and the pressurant spheres in the equipment section."""
    frame("major", pts, CAPSULE_END + 0.004)
    frame("minor", pts, RING[1] + 0.003)
    frame("major", pts, EQUIP[1] - 0.004)
    for c in (-0.031, 0.031):
        stroke("minor", circle((0.334, c), 0.019))
    line("minor", (0.300, 0.0), (0.352, 0.0))


def warp_core(pts):
    """Second stage: bay bulkheads, deuterium tanks, the reactor, and its intermix chamber."""
    x0, x1, h = 0.405, 0.612, 0.024
    frame("major", pts, 0.386)
    frame("major", pts, 0.632)
    frame("minor", pts, 0.660)
    frame("major", pts, BODY[1] - 0.004)
    both("minor", [("M", (0.386, -0.055)), ("L", (0.632, -0.055))])     # stringers
    for c in (-1, 1):                                                   # deuterium tanks
        stroke("minor", rounded_rect(0.412, c * 0.0295 - 0.0085, 0.538, c * 0.0295 + 0.0085,
                                     0.0085))
    stroke("major", rounded_rect(x0, -h, x1, h, h))
    for x in (0.428, 0.440, 0.452, 0.476, 0.538, 0.552, 0.580, 0.592):  # reaction rings
        line("minor", (x, -h * 0.92), (x, h * 0.92))
    cx, ry = 0.507, 0.036
    stroke("major", [("M", (cx - 0.018, 0.0)), ("Q", (cx, -ry * 2), (cx + 0.018, 0.0)),
                     ("Q", (cx, ry * 2), (cx - 0.018, 0.0)), ("Z",)])
    dot("pale", (cx, 0.0), 2.2)
    line("minor", (0.390, 0.0), (x0, 0.0))                              # feed line


def engine(pts):
    """Thrust structure, combustion chamber cluster, gimbal ring, chamber, and nozzle bands."""
    line("minor", (FLANGE[1] - 0.010, 0.0), (0.770, 0.0))
    frame("major", pts, 0.770, 0.94)
    for y in (0.021, 0.042):                                            # six chamber modules
        both("minor", [("M", (0.770, -y)), ("L", (0.812, -y))])
    line("minor", (0.770, 0.0), (0.812, 0.0))
    frame("minor", pts, 0.812, 0.94)
    frame("minor", pts, 0.852, 0.94)
    frame("minor", pts, 0.861, 0.94)
    stroke("minor", rounded_rect(0.872, -0.024, 0.906, 0.024, 0.010))  # combustion chamber
    frame("minor", pts, 0.936, 0.95)                                    # nozzle cooling bands
    frame("minor", pts, 0.962, 0.95)
    line("accent", (1.0, -EXIT_R * 0.92), (1.0, EXIT_R * 0.92))         # exhaust plane
    layers["accent_fill"].append('<path d="%s"/>' % path_d(
        [("M", (0.996, -EXIT_R * 0.9)), ("L", (1.0, -EXIT_R * 0.9)),
         ("L", (1.0, EXIT_R * 0.9)), ("L", (0.996, EXIT_R * 0.9)), ("Z",)]))


# ---------------------------------------------------------------- output

def group(content, **attrs):
    """A <g> element around content; underscores in attribute names become hyphens."""
    attr = " ".join('%s="%s"' % (k.replace("_", "-"), v) for k, v in attrs.items())
    return "<g %s>%s</g>" % (attr, content)


def colour(value):
    if not re.fullmatch(r"#[0-9a-fA-F]{6}", value):
        raise argparse.ArgumentTypeError("expected #rrggbb, got %r" % value)
    return value


def main():
    parser = argparse.ArgumentParser(description="Draw the Phoenix as an LCARS cutaway SVG.")
    parser.add_argument("--line", type=colour, default="#C198B0")
    parser.add_argument("--accent", type=colour, default="#C2B74B")
    parser.add_argument("--pale", type=colour, default="#e8e5f2")
    args = parser.parse_args()

    pts = hull()
    nacelles()
    pylons()
    cockpit()
    windows(pts)
    equipment(pts)
    warp_core(pts)
    engine(pts)

    outline = "".join(layers["outline"])
    accents = "".join(layers["accent"])
    accent_fills = "".join(layers["accent_fill"])
    lit = "".join(layers["windows"])
    blur = ('<filter id="%s" filterUnits="userSpaceOnUse" x="0" y="0" width="%d" height="%d">'
            '<feGaussianBlur stdDeviation="%d"/></filter>')
    out = [
        '<svg xmlns="http://www.w3.org/2000/svg" width="%d" height="%d" viewBox="0 0 %d %d">'
        % (WIDTH, HEIGHT, WIDTH, HEIGHT),
        "<defs>%s%s</defs>" % (blur % ("glow", WIDTH, HEIGHT, 6),
                               blur % ("bloom", WIDTH, HEIGHT, 8)),
        # soft glow behind everything: one blurred copy of the outline
        group(outline, fill="none", stroke=args.line, stroke_width=7, stroke_linejoin="round",
              opacity=0.32, filter="url(#glow)"),
        group("".join(layers["silhouette"]), fill=args.line, opacity=0.13),
        group("".join(layers["minor"]), fill="none", stroke=args.line, stroke_width=1,
              opacity=0.24),
        group("".join(layers["major"]), fill="none", stroke=args.line, stroke_width=1,
              opacity=0.45),
        group(outline, fill="none", stroke=args.line, stroke_width=2.5, stroke_linejoin="round",
              stroke_linecap="round", opacity=0.95),
        # accent features: a stronger blur under the crisp lines
        group(group(accent_fills, fill=args.accent, opacity=0.2)
              + group(accents + lit, fill="none", stroke=args.accent, stroke_width=3,
                      stroke_linecap="round"),
              filter="url(#bloom)", opacity=0.55),
        group(accent_fills, fill=args.accent, opacity=0.18),
        group(accents, fill="none", stroke=args.accent, stroke_width=1.3,
              stroke_linecap="round", opacity=0.9),
        group(lit, fill="none", stroke=args.accent, stroke_width=2.4, stroke_linecap="round"),
        group("".join(layers["pale"]), fill=args.pale),
        "</svg>",
    ]
    print("\n".join(out))


if __name__ == "__main__":
    main()
