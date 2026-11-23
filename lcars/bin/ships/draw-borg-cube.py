#!/usr/bin/env python3
"""Draw a Borg cube as an SVG on stdout: three faces of dark machinery with green light in the gaps.

Usage: draw-borg-cube.py [--line COLOR] [--accent COLOR] [--pale COLOR] [--size PX]
--accent is the light in the hull's gaps and --pale, lightened, the hottest lamps. --line is taken
so every ship drawing accepts the same options; the hull is bare metal and does not use it.
The 1400 px square SVG (or --size) has a transparent background and is the same on every run.
"""
import argparse
import math
import random
import re


def colour(value):
    if not re.fullmatch(r"#[0-9a-fA-F]{6}", value):
        raise argparse.ArgumentTypeError("expected #rrggbb, got %r" % value)
    return value.lower()


def lighten(value, share):
    """`value` moved `share` of the way to white."""
    return "#" + "".join("%02x" % round(c + (255 - c) * share) for c in bytes.fromhex(value[1:]))


parser = argparse.ArgumentParser(description="Draw a Borg cube as an SVG on stdout.")
parser.add_argument("--line", type=colour, default="#33cc66", help="unused: the hull is bare metal")
parser.add_argument("--accent", type=colour, default="#66ff99", help="the light in the hull's gaps")
parser.add_argument("--pale", type=colour, default="#b6ffb0", help="the hottest lamps, lightened")
parser.add_argument("--size", type=int, default=1400, help="canvas edge in px")
options = parser.parse_args()

SIZE = options.size
YAW, PITCH = math.radians(-37), math.radians(21)
CAMERA = 7.0                       # distance from the cube's centre, in half-edges
LIGHT = options.accent
HOT = lighten(options.pale, 0.4)
rng = random.Random(5618)


def rotate(p):
    x, y, z = p
    x, z = x * math.cos(YAW) + z * math.sin(YAW), -x * math.sin(YAW) + z * math.cos(YAW)
    y, z = y * math.cos(PITCH) - z * math.sin(PITCH), y * math.sin(PITCH) + z * math.cos(PITCH)
    return x, y, z


def project(p):
    x, y, z = rotate(p)
    k = CAMERA / (CAMERA - z) * SIZE * 0.265
    return SIZE / 2 + x * k, SIZE / 2 - y * k


def grey(level, tint=0.0):
    """A metal tone at `level` (0..1), leaning green by `tint`."""
    r = level * (1 - 0.35 * tint)
    g = level * (1 + 0.10 * tint)
    b = level * (1 - 0.25 * tint)
    return "#%02x%02x%02x" % tuple(max(0, min(255, round(255 * c))) for c in (r, g, b))


class Face:
    """One face: (u, v) in 0..1 maps onto origin + u*across + v*down."""

    def __init__(self, origin, across, down, light):
        self.origin, self.across, self.down, self.light = origin, across, down, light
        self.metal, self.lights = [], []

    def at(self, u, v):
        return project(tuple(o + u * a + v * d for o, a, d in zip(self.origin, self.across, self.down)))

    def quad(self, u, v, w, h):
        return " ".join("%.1f,%.1f" % self.at(*c) for c in ((u, v), (u + w, v), (u + w, v + h), (u, v + h)))

    def plate(self, u, v, w, h, level, tint=0.25):
        self.metal.append('<polygon points="%s" fill="%s"/>' % (self.quad(u, v, w, h), grey(level * self.light, tint)))

    def lamp(self, u, v, w, h, strength, hot=False):
        self.lights.append('<polygon points="%s" fill="%s" fill-opacity="%.2f"/>'
                           % (self.quad(u, v, w, h), HOT if hot else LIGHT, strength))

    def build(self, u, v, w, h, depth):
        """Split the area into ever smaller machinery, leaving seams, voids, pipes, and lamps."""
        small = min(w, h)
        if depth > 0 and small > 0.035 and (max(w, h) > 0.22 or rng.random() < 0.9):
            if (w > h) == (rng.random() < 0.8):
                cut = w * rng.choice((0.3, 0.38, 0.5, 0.62, 0.7))
                self.build(u, v, cut, h, depth - 1)
                self.build(u + cut, v, w - cut, h, depth - 1)
            else:
                cut = h * rng.choice((0.3, 0.38, 0.5, 0.62, 0.7))
                self.build(u, v, w, cut, depth - 1)
                self.build(u, v + cut, w, h - cut, depth - 1)
            return
        seam = min(0.004, small * 0.12)
        u, v, w, h = u + seam, v + seam, w - 2 * seam, h - 2 * seam
        kind = rng.random()
        if kind < 0.16:                 # a void: the cube's lit interior shows through
            self.plate(u, v, w, h, 0.03)
            self.lamp(u, v, w, h, rng.uniform(0.05, 0.22))
            if rng.random() < 0.5:
                a = rng.uniform(0.2, 0.6)
                self.lamp(u + w * a, v + h * 0.3, w * 0.12, h * 0.4, rng.uniform(0.5, 0.95), hot=rng.random() < 0.3)
        elif kind < 0.42:               # a bank of pipes
            self.plate(u, v, w, h, 0.07)
            lengthwise = w > h
            count = max(2, int((h if lengthwise else w) / 0.011))
            for i in range(count):
                if rng.random() < 0.2:
                    continue
                level = rng.uniform(0.16, 0.42)
                if lengthwise:
                    step = h / count
                    self.plate(u, v + i * step, w, step * 0.6, level)
                else:
                    step = w / count
                    self.plate(u + i * step, v, step * 0.6, h, level)
        elif kind < 0.6:                # a raised block with a smaller block on it
            self.plate(u, v, w, h, rng.uniform(0.14, 0.26))
            self.plate(u + w * 0.15, v + h * 0.15, w * 0.7, h * 0.7, rng.uniform(0.24, 0.4))
            if rng.random() < 0.25:
                self.lamp(u + w * 0.42, v + h * 0.42, w * 0.16, h * 0.16, 0.9, hot=True)
        else:                           # plain plating
            self.plate(u, v, w, h, rng.uniform(0.08, 0.3))
            if rng.random() < 0.07:
                self.lamp(u + w * rng.uniform(0.1, 0.8), v + h * rng.uniform(0.1, 0.8), 0.006, 0.006, 1, hot=True)

    def conduits(self, count):
        """Long runs laid over the plating, the way the frame's ducts cross the desk."""
        for _ in range(count):
            thick = rng.uniform(0.006, 0.014)
            start, length, where = rng.uniform(0, 0.5), rng.uniform(0.25, 0.5), rng.uniform(0.03, 0.95)
            level = rng.uniform(0.3, 0.5)
            if rng.random() < 0.5:
                self.plate(start, where, length, thick, level)
                self.plate(start, where + thick * 0.55, length, thick * 0.45, level * 0.5)
            else:
                self.plate(where, start, thick, length, level)
                self.plate(where + thick * 0.55, start, thick * 0.45, length, level * 0.5)


faces = [
    Face((-1, 1, -1), (2, 0, 0), (0, 0, 2), 1.0),       # top
    Face((-1, 1, 1), (2, 0, 0), (0, -2, 0), 0.62),      # front
    Face((1, 1, 1), (0, 0, -2), (0, -2, 0), 0.34),      # right, in shadow
]
for face in faces:
    face.plate(0, 0, 1, 1, 0.04)
    face.build(0, 0, 1, 1, 9)
    face.conduits(14)

hull = " ".join("%.1f,%.1f" % p for p in (faces[0].at(0, 0), faces[0].at(1, 0), faces[2].at(1, 1), faces[2].at(0, 1),
                                           faces[1].at(0, 1), faces[1].at(0, 0)))
edges = [(faces[0].at(0, 1), faces[0].at(1, 1)), (faces[1].at(1, 0), faces[1].at(1, 1)), (faces[0].at(1, 1), faces[0].at(1, 0))]

print('<svg xmlns="http://www.w3.org/2000/svg" width="%d" height="%d" viewBox="0 0 %d %d">' % (SIZE, SIZE, SIZE, SIZE))
print('<defs>')
print('<radialGradient id="halo"><stop offset="0" stop-color="%s" stop-opacity="0.2"/>'
      '<stop offset="0.55" stop-color="%s" stop-opacity="0.07"/><stop offset="1" stop-color="%s" stop-opacity="0"/></radialGradient>'
      % (LIGHT, LIGHT, LIGHT))
print('<filter id="bloom" x="-20%%" y="-20%%" width="140%%" height="140%%"><feGaussianBlur stdDeviation="%.1f"/></filter>' % (SIZE / 180))
print('<filter id="haze" x="-20%%" y="-20%%" width="140%%" height="140%%"><feGaussianBlur stdDeviation="%.1f"/></filter>' % (SIZE / 45))
print('</defs>')
print('<circle cx="%d" cy="%d" r="%d" fill="url(#halo)"/>' % (SIZE / 2, SIZE / 2, SIZE * 0.5))
print('<polygon points="%s" fill="#020403"/>' % hull)
for face in faces:
    print('<g>%s</g>' % "".join(face.metal))
lights = "".join("".join(face.lights) for face in faces)
print('<g filter="url(#haze)" opacity="0.55">%s</g>' % lights)
print('<g filter="url(#bloom)">%s</g>' % lights)
print('<g>%s</g>' % lights)
for a, b in edges:      # the three edges that meet at the near corner catch the light
    print('<line x1="%.1f" y1="%.1f" x2="%.1f" y2="%.1f" stroke="%s" stroke-opacity="0.35" stroke-width="%.1f"/>'
          % (a[0], a[1], b[0], b[1], LIGHT, SIZE / 700))
print('</svg>')
