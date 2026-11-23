#!/usr/bin/env python3
"""Draw a Starfleet Type 6 shuttlecraft (TNG era) as an LCARS cutaway schematic SVG on stdout.

Port side elevation, bow to the left, on a transparent 2000x900 canvas with no text: a flat
filled hull with a glowing outline, faint internal decks and compartments, and accent-coloured
nacelle, engine, and window features. The port nacelle is nearest the viewer, so it hides the
hull outline and interior behind it.

Usage: draw-shuttlecraft.py [--line COLOR] [--accent COLOR] [--pale COLOR]
       (colours are #rrggbb; defaults #5588ee, #88eeff, #f3f3fc)
"""
import argparse
import math
import re

WIDTH, HEIGHT = 2000, 900
MARGIN = 0.05

# Ship extent in metres: x runs bow (0) to stern, y runs up from the belly.
SHIP_X = (-0.02, 6.00)
SHIP_Y = (-0.08, 2.70)

# Bow slope: from the nose point up and aft to the top of the windscreen.
NOSE = (-0.02, 0.78)
SCREEN_TOP = (2.02, 2.70)

# Hull silhouette: (x, y, fillet radius) corners, bow chin first, going aft along the belly.
HULL = [
    (0.12, 0.00, 0.50),     # chin, rounding up from the belly into the nose
    (6.00, 0.00, 0.06),     # stern, bottom corner (hidden behind the nacelle)
    (6.00, 2.70, 0.18),     # stern, top corner: a near-square box end
    SCREEN_TOP + (0.30,),   # top of the windscreen, roof level from here aft
    NOSE + (0.16,),         # nose, where the windscreen slope meets the lower bow
]

# Port warp nacelle along the lower flank, flush with the belly and the aft face:
# raked bow end, square stern end.
NAC_FRONT = ((0.74, 0.00), (1.10, 1.00))
NAC_TOP = NAC_FRONT[1][1]
NACELLE = [
    NAC_FRONT[0] + (0.0,),
    (6.00, 0.00, 0.06),
    (6.00, NAC_TOP, 0.0),
    NAC_FRONT[1] + (0.20,),
]


def scale():
    """Pixels per metre, fitting the ship inside the canvas margins."""
    span_x = SHIP_X[1] - SHIP_X[0]
    span_y = SHIP_Y[1] - SHIP_Y[0]
    return min(WIDTH * (1 - 2 * MARGIN) / span_x, HEIGHT * (1 - 2 * MARGIN) / span_y)


K = scale()
X_OFF = (WIDTH - (SHIP_X[1] - SHIP_X[0]) * K) / 2 - SHIP_X[0] * K
Y_OFF = (HEIGHT + (SHIP_Y[1] - SHIP_Y[0]) * K) / 2 + SHIP_Y[0] * K


def along(a, b, t, inset=0.0):
    """Point a fraction t from a to b, moved inset metres to the right of the a->b direction."""
    dx, dy = b[0] - a[0], b[1] - a[1]
    n = math.hypot(dx, dy)
    return a[0] + dx * t + dy / n * inset, a[1] + dy * t - dx / n * inset


def on_slope(t, inset=0.0):
    """Point a fraction t up the bow slope, moved inset metres into the hull."""
    return along(NOSE, SCREEN_TOP, t, inset)


def px(x, y):
    """Map ship metres to canvas pixels."""
    return X_OFF + x * K, Y_OFF - y * K


def pt(x, y):
    """Canvas coordinate string for a point in metres."""
    return "%.1f,%.1f" % px(x, y)


def rounded(points, closed=True):
    """Path through (x, y, r) corners, each corner filleted by a quadratic curve of radius r."""
    n = len(points)
    trims = []
    for i, (x, y, r) in enumerate(points):
        if not closed and i in (0, n - 1):
            trims.append(((x, y), (x, y), (x, y)))
            continue
        ax, ay, _ = points[i - 1]
        bx, by, _ = points[(i + 1) % n]
        la, lb = math.hypot(ax - x, ay - y), math.hypot(bx - x, by - y)
        d = min(r, la / 2, lb / 2)
        start = (x + (ax - x) / la * d, y + (ay - y) / la * d)
        end = (x + (bx - x) / lb * d, y + (by - y) / lb * d)
        trims.append((start, (x, y), end))
    order = list(range(1, n)) + ([0] if closed else [])
    out = ["M" + pt(*trims[0][2])]
    for i in order:
        start, corner, end = trims[i]
        out.append("L" + pt(*start))
        if start != end:
            out.append("Q%s %s" % (pt(*corner), pt(*end)))
    return " ".join(out) + (" Z" if closed else "")


def line(points):
    """Open polyline through (x, y) points."""
    return "M" + " L".join(pt(x, y) for x, y in points)


def box(x0, y0, x1, y1, r=0.0):
    """Rounded rectangle between two corners, in metres."""
    return rounded([(x0, y0, r), (x1, y0, r), (x1, y1, r), (x0, y1, r)])


# --- interior: decks, bulkheads, compartments (thin, faint) ---------------------------------

# The cabin deck sits just above the nacelle so nothing inside is cut by it.
FLOOR, CEILING = 1.12, 2.48
COCKPIT_AFT, ENGINEERING_FWD = 2.40, 4.62


def hull_interior():
    """Cutaway lines inside the hull, in metres."""
    d = []
    # decks: cabin floor and ceiling
    d.append(line([(0.0, FLOOR), (6.0, FLOOR)]))
    d.append(line([(0.0, CEILING), (6.0, CEILING)]))
    # bulkheads: cockpit and aft engineering (double frames), with roof seams above them
    for x in (COCKPIT_AFT, ENGINEERING_FWD):
        d.append(line([(x, FLOOR), (x, CEILING)]))
        d.append(line([(x + 0.08, FLOOR), (x + 0.08, CEILING)]))
        d.append(line([(x, CEILING), (x, 2.75)]))
    # cockpit: flight console tucked under the windscreen, its face parallel to the glass
    low, high = on_slope(0.22, 0.12), on_slope(0.36, 0.12)
    d.append(rounded([low + (0.02,), high + (0.04,), (high[0] + 0.28, high[1] - 0.08, 0.04),
                      (high[0] + 0.20, FLOOR, 0.0), (low[0], FLOOR, 0.0)]))
    d.extend(seat(1.30))
    # cabin: three rows of forward-facing seats
    for sx in (2.70, 3.30, 3.90):
        d.extend(seat(sx))
    # aft engineering: warp reactor column and the impulse engine
    d.append(box(4.86, FLOOR + 0.06, 5.16, CEILING - 0.06, 0.15))
    d.append(line([(5.01, FLOOR + 0.06), (5.01, CEILING - 0.06)]))
    for ry in (1.48, 1.72, 1.96, 2.20):
        d.append(line([(4.86, ry), (5.16, ry)]))
    d.append(box(5.28, 1.55, 5.82, 2.30, 0.12))
    d.append(line([(5.28, 1.92), (5.82, 1.92)]))
    return d


def seat(x):
    """A forward-facing seat seen from the side, its front edge at x: shell and pedestal."""
    f = FLOOR
    shell = rounded([(x, f + 0.42, 0.04), (x + 0.40, f + 0.42, 0.04),
                     (x + 0.46, f + 1.02, 0.05), (x + 0.36, f + 1.02, 0.04),
                     (x + 0.32, f + 0.52, 0.0), (x, f + 0.52, 0.04)])
    return [shell, line([(x + 0.20, f), (x + 0.20, f + 0.42)])]


def nacelle_interior():
    """Panel lines on the nacelle flank."""
    return [
        line([(0.70, 0.12), (6.00, 0.12)]),
        line([(5.80, 0.0), (5.80, NAC_TOP)]),
    ]


# --- accent features ------------------------------------------------------------------------

def accents():
    """(path, filled) features in the accent colour."""
    a = []
    # bussard collector: a thin strip set inside the nacelle's raked bow face
    f0, f1 = NAC_FRONT
    a.append((rounded([along(f0, f1, 0.14, 0.07) + (0.02,), along(f0, f1, 0.80, 0.07) + (0.02,),
                       along(f0, f1, 0.80, 0.13) + (0.02,), along(f0, f1, 0.14, 0.13) + (0.02,)]),
              True))
    # warp field grille along the nacelle flank
    a.append((box(1.55, 0.38, 5.60, 0.62, 0.09), False))
    for i in range(1, 18):
        gx = 1.55 + i * 4.05 / 18
        a.append((line([(gx, 0.42), (gx, 0.58)]), False))
    # impulse exhaust on the aft face, inboard of the outline
    a.append((line([(5.95, 1.65), (5.95, 2.20)]), False))
    # windows: the long windscreen along the bow slope, and the cabin ports
    for t in (0.40, 0.53, 0.66, 0.79):
        a.append((line([on_slope(t, 0.05), on_slope(t + 0.10, 0.05)]), False))
    for wx in (2.62, 3.22, 3.82):
        a.append((line([(wx, 2.30), (wx + 0.30, 2.30)]), False))
    return a


def pale_marks():
    """Smallest highlights, the navigation lights only, as (x, y, radius)."""
    return [
        on_slope(0.03, 0.06) + (0.016,),    # bow
        (2.45, 2.67, 0.016),                # dorsal, forward
        (5.70, 2.67, 0.016),                # dorsal, aft
        (5.90, 0.80, 0.016),                # nacelle, aft
    ]


def landing_pads():
    """Landing pads under the belly."""
    return [box(x, -0.08, x + 0.30, 0.0, 0.03) for x in (0.95, 3.00, 5.10)]


# --- output -----------------------------------------------------------------------------------

def colour(text):
    """argparse type: a #rrggbb colour."""
    if not re.fullmatch(r"#[0-9a-fA-F]{6}", text):
        raise argparse.ArgumentTypeError("expected #rrggbb, got %r" % text)
    return text.lower()


def parse_args():
    p = argparse.ArgumentParser(
        description="Draw a Type 6 shuttlecraft schematic as SVG on stdout.")
    p.add_argument("--line", type=colour, default="#5588ee", help="hull and line colour")
    p.add_argument("--accent", type=colour, default="#88eeff", help="engine and window colour")
    p.add_argument("--pale", type=colour, default="#f3f3fc", help="smallest highlights")
    return p.parse_args()


def paths(ds, extra=""):
    """One <path> element per path string, each carrying the same extra attributes."""
    return "".join('<path d="%s"%s/>' % (d, extra) for d in ds)


def svg(line_c, accent_c, pale_c):
    """The whole drawing as an SVG document string."""
    hull, nacelle = rounded(HULL), rounded(NACELLE)
    thin = 'fill="none" stroke="%s" stroke-width="1" stroke-opacity="0.5"' % line_c
    outline = 'fill="none" stroke="%s" stroke-width="2.5" stroke-linejoin="round"' % line_c
    accent_fill = ' fill="%s" fill-opacity="0.2"' % accent_c
    accent = "".join(paths([d], accent_fill if filled else "") for d, filled in accents())
    pale = "".join('<circle cx="%.1f" cy="%.1f" r="%.1f"/>' % (*px(x, y), r * K)
                   for x, y, r in pale_marks())
    blur = '<filter id="%s" x="-10%%" y="-20%%" width="120%%" height="140%%">' \
           '<feGaussianBlur stdDeviation="%d"/></filter>'
    # the hull outline only where the nacelle does not cover it, so both read as one silhouette
    hull_seen = '<path d="%s" mask="url(#before-nacelle)"/>' % hull
    out = [
        '<svg xmlns="http://www.w3.org/2000/svg" width="%d" height="%d" viewBox="0 0 %d %d">'
        % (WIDTH, HEIGHT, WIDTH, HEIGHT),
        '<defs>',
        blur % ("glow", 6),
        blur % ("bloom", 10),
        '<clipPath id="hull-clip"><path d="%s"/></clipPath>' % hull,
        '<clipPath id="nacelle-clip"><path d="%s"/></clipPath>' % nacelle,
        '<mask id="before-nacelle" maskUnits="userSpaceOnUse" x="0" y="0" width="%d" height="%d">'
        '<rect width="%d" height="%d" fill="#fff"/><path d="%s" fill="#000"/></mask>'
        % (WIDTH, HEIGHT, WIDTH, HEIGHT, nacelle),
        '</defs>',
        # soft glow: one blurred copy of the combined outline
        '<g filter="url(#glow)" fill="none" stroke="%s" stroke-width="6" stroke-opacity="0.45">'
        '%s%s</g>' % (line_c, hull_seen, paths([nacelle])),
        # flat fill, composited once so the overlap is not doubled
        '<g fill="%s" opacity="0.13">%s</g>' % (line_c, paths([hull, nacelle])),
        '<g fill="none" stroke="%s" stroke-width="1.5" stroke-opacity="0.7">%s</g>'
        % (line_c, paths(landing_pads())),
        # cutaway interior and hull outline, hidden where the nacelle stands in front of them
        '<g mask="url(#before-nacelle)">',
        '<g clip-path="url(#hull-clip)" %s>%s</g>' % (thin, paths(hull_interior())),
        '<path d="%s" %s/>' % (hull, outline),
        '</g>',
        '<g clip-path="url(#nacelle-clip)" %s>%s</g>' % (thin, paths(nacelle_interior())),
        '<path d="%s" %s/>' % (nacelle, outline),
        # accent features over a stronger glow, then the pale highlights
        '<g filter="url(#bloom)" fill="none" stroke="%s" stroke-width="5" stroke-opacity="0.55" '
        'stroke-linecap="round">%s</g>' % (accent_c, accent),
        '<g fill="none" stroke="%s" stroke-width="2" stroke-linecap="round">%s</g>'
        % (accent_c, accent),
        '<g fill="%s">%s</g>' % (pale_c, pale),
        '</svg>',
    ]
    return "\n".join(out)


def main():
    args = parse_args()
    print(svg(args.line, args.accent, args.pale))


if __name__ == "__main__":
    main()
