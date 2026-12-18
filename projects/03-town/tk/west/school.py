"""A two-storey red-brick school facing the market across Ashgrove."""

import math
import random

from ..core import mul
from .kit import (
    BONE, BRICK, IRON, MORTAR, OCHRE, OXIDE, PAVING, RUST, SAGE, SLATE, SOIL, TIMBER,
    Block, Front, Parts, fence, point, rect,
)

X = -58
FRONT = 26.0
PAINT = (0.54, 0.54, 0.43)
COPPER = (0.31, 0.48, 0.42)


def sash(b, side, u, y, shade, boarded=False):
    """Deep reveal, six-over-three classroom sash, stone hood and stool."""
    frame, glass = (0.36, 0.40, 0.36), (0.42 * shade, 0.48 * shade, 0.5 * shade)
    side.panel(b.frame, u, 0.012, 1.57, y, 2.24, "interior_dark")
    side.panel(b.frame, u, 0.03, 1.45, y + 0.04, 2.16, "glass_dirty", glass)
    for h, d, w, t in ((-0.12, 0.14, 1.8, 0.14), (2.22, 0.09, 1.74, 0.18)):
        b.frame.block(side.bounds(u, d * 0.42, w, d * 1.85), y + h, y + h + t,
                      "concrete", mul(BONE, shade * 0.22 + 0.7))
    for x in (-0.748, 0.748):
        b.trim.block(side.bounds(u + x, 0.074, 0.089, 0.13), y, y + 2.24, "trim", PAINT)
    for h in (0.06, 0.87, 2.16):
        b.trim.block(side.bounds(u, 0.085, 1.44, 0.12), y + h, y + h + 0.066, "trim", PAINT)
    for x in (-0.24, 0.24):
        b.trim.block(side.bounds(u + x, 0.057, 0.038, 0.041), y + 0.07, y + 2.16, "trim", frame)
    b.trim.block(side.bounds(u, 0.068, 1.42, 0.048), y + 1.48, y + 1.52, "trim", frame)
    if shade > 1.15:
        side.panel(b.trim, u, 0.039, 1.38, y + 1.38, 0.75, "fabric", SAGE)
    if boarded:
        for j, (h, skew) in enumerate(((0.36, -0.09), (0.85, -0.14), (1.31, 0.49))):
            a, c = side.p(u - 0.87, 0.20, y + h), side.p(u + 0.88, 0.20, y + h + skew)
            b.trim.beam(a, c, 0.054, 0.20 if j else 0.24, "wood_weathered", mul(TIMBER, 0.73 + j * 0.12))
    if shade < 0.96 or boarded:
        side.panel(b.near, u, 0.024, 1.62, y - 0.78, 0.65, "decal_streaks", MORTAR,
                   [(0, 0), (1, 0), (1, 1), (0, 1)])


def _building(b):
    rng = random.Random(1923)
    b.wall((X - 10.4, FRONT, X + 10.4, 36.9), SOIL - 0.16, 7.82, "brick", BRICK, True)
    b.wall((X - 10.51, 25.89, X + 10.51, 37.01), SOIL - 0.15, 0.35,
           "barrier_concrete", (0.54, 0.48, 0.39))
    b.frame.block((X - 10.56, 25.84, X + 10.56, 37.06), 0.31, 0.49, "concrete", BONE)
    for y, inset, m, colour in (
            (3.94, 0.09, "brick_mill", BRICK), (4.11, 0.13, "concrete", MORTAR),
            (7.38, 0.13, "concrete", MORTAR), (7.58, 0.25, "brick", BRICK),
            (7.76, 0.34, "concrete", BONE), (7.91, 0.37, "metal_painted", COPPER)):
        b.frame.block((X - 10.4 - inset, 26 - inset, X + 10.4 + inset, 36.9 + inset),
                      y, y + 0.19, m, colour)
    for side, us in (
            (Front((X, FRONT), (0, -1)), (-8.74, -6.55, -4.36, 4.36, 6.55, 8.74)),
            (Front((X, 36.9), (0, 1)), tuple(i * 2.19 for i in range(-4, 5))),
            (Front((X + 10.4, 31.45), (1, 0)), (-3.3, -1.1, 1.1, 3.3)),
            (Front((X - 10.4, 31.45), (-1, 0)), (-3.3, -1.1, 1.1, 3.3))):
        for u in us:
            for y in (1.04, 4.64):
                sash(b, side, u, y, rng.uniform(0.64, 1.45), y < 2 and rng.random() < 0.19)
            side.panel(b.trim, u, 0.14, 0.94, -0.29, 0.40, "interior_dark")
            for h in (-0.21, -0.09, 0.03):
                b.near.block(side.bounds(u, 0.16, 0.98, 0.042), h, h + 0.035, "metal_rust", IRON)
        for u in (us[0] - 1.15, us[-1] + 1.15):
            b.wall(side.bounds(u, 0.08, 0.42, 0.30), SOIL - 0.02, 7.39, "brick", MORTAR)
            for h in (0.3, 4.0, 7.1):
                b.trim.block(side.bounds(u, 0.14, 0.57, 0.31), h, h + 0.2, "concrete", BONE)
            v = u * 0.965
            b.frame.rod(side.p(v, 0.23, -0.13), side.p(v, 0.23, 7.72), 0.077, "metal_painted", COPPER)
            b.trim.rod(side.p(v, 0.23, -0.13), side.p(v, 0.57, SOIL + 0.08), 0.077, "metal_rust", COPPER)
            for h in (0.5, 3.3, 5.0, 7.18):
                b.trim.rod(side.p(v, 0.23, h), side.p(v, 0.23, h + 0.08), 0.089, "metal_painted", IRON)
    # A high square flue on the boiler room parapet.
    x, z = X + 7.7, 35
    b.frame.block(rect(x, z, 1.3, 1.38), 7.2, 10.56, "brick_mill", BRICK)
    b.frame.block(rect(x, z, 1.52, 1.55), 10.49, 10.80, "brick", MORTAR)
    for i in (-0.3, 0.3):
        b.trim.rod((x + i, z, 10.66), (x + i, z, 11.4), 0.24, "metal_rust", OXIDE, 12, caps="none")


def _entrance(b):
    # A full return on either side of the entrance gives an actual shaded recess.
    s = Front((X, 25.04), (0, -1))
    b.wall((X - 3.0, 25.04, X + 3.0, 27.2), SOIL - 0.08, 8.99, "brick_mill", BRICK, True)
    for sign in (-1, 1):
        for x in (X + sign * 1.94, X + sign * 2.75):
            b.wall(rect(x, 24.84, 0.50, 0.74), SOIL, 8.92, "brick", BRICK)
            for h in (0.22, 3.45, 4.66, 8.2):
                b.frame.block(rect(x, 24.79, 0.61, 0.89), h, h + 0.2, "concrete", BONE)
        x = X + sign * 1.38
        b.trim.rod((x, 24.85, 2.31), (x, 24.42, 2.31), 0.042, "metal_rust", IRON)
        b.trim.rod((x, 24.42, 2.31), (x, 24.42, 2.21), 0.06, "metal_rust", IRON, 8, 0.26)
        b.trim.rod((x, 24.42, 2.21), (x, 24.42, 2.03), 0.098, "lamp_clear", BONE, 8, 0.05)
    b.frame.block(rect(X, 24.73, 6.47, 1.19), 3.55, 3.80, "concrete", BONE)
    b.frame.block(rect(X, 24.84, 6.30, 0.91), 3.8, 4.73, "brick", BRICK)
    b.frame.block(rect(X, 24.71, 6.50, 1.03), 4.74, 4.92, "concrete", BONE)
    s.board(b.frame, "school", 0, 0.74, 5.19, 3.86, 0.8)
    for u in (-1.08, 1.08):
        sash(b, s, u, 5.5, 1.2)
    b.frame.block(rect(X, 26.19, 6.44, 3.72), 8.67, 8.97, "concrete", BONE)
    b.frame.block(rect(X, 26.14, 6.61, 3.97), 8.94, 9.07, "metal_painted", COPPER)
    # Arched transom with radial muntins and cut stone voussoirs.
    for i in range(15):
        a, c = i * math.pi / 15, (i + 1) * math.pi / 15
        def p(t, radius, depth):
            return s.p(radius * math.cos(t), depth, 2.50 + radius * 0.85 * math.sin(t))
        b.frame.panel((s.p(0, 0.04, 2.50), p(a, 1.07, 0.04), p(c, 1.07, 0.04)),
                      (0, -1, 0), "glass_dirty", SLATE)
        radius = 1.36 if i == 7 else 1.22
        b.trim.panel((p(a, 1.01, 0.18), p(a, radius, 0.18), p(c, radius, 0.18), p(c, 1.01, 0.18)),
                     (0, -1, 0), "concrete", mul(BONE, 0.87 if i % 2 else 1.05))
        if i % 3 == 0:
            b.trim.rod(s.p(0, 0.12, 2.50), p(a, 1.05, 0.12), 0.024, "trim", BONE)
    for u in (-1.1, 1.1):
        b.frame.block(s.bounds(u, 0.10, 0.20, 0.22), 0.44, 2.54, "concrete", BONE)
    for sign in (-1, 1):
        u = sign * 0.50
        b.frame.block(s.bounds(u, 0.055, 0.993, 0.09), 0.44, 2.56, "door", SAGE, rot=True)
        s.panel(b.trim, u, 0.11, 0.74, 1.34, 1.05, "glass_dirty", SLATE)
        for du in (-0.37, 0, 0.37):
            b.trim.block(s.bounds(u + du, 0.13, 0.039, 0.058), 1.29, 2.44, "trim", SAGE)
        for h in (0.51, 1.26, 1.78, 2.37):
            b.trim.block(s.bounds(u, 0.14, 0.81, 0.052), h, h + 0.077, "trim", PAINT)
        b.trim.rod(s.p(sign * 0.084, 0.19, 1.24), s.p(sign * 0.084, 0.19, 1.64),
                   0.023, "metal_rust", OCHRE)
    for h, d in ((1.16, 0.23), (1.99, -0.23)):
        b.trim.beam(s.p(-1.23, 0.23, h), s.p(1.23, 0.23, h + d), 0.061, 0.165,
                    "wood_weathered", TIMBER)
    b.wall((X - 2.15, 23.54, X + 2.15, 25.14), PAVING - 0.09, 0.44, "concrete", MORTAR)
    for i in range(5):
        z = 21.74 + i * 0.36
        h = PAVING + (i + 1) * 0.168
        b.wall((X - 2.15, z, X + 2.15, z + 0.36), PAVING - 0.07, h, "concrete", MORTAR)
        b.trim.top(rect(X, z + 0.03, 4.24, 0.045), h + 0.005, "paint_marking", OCHRE)
    for u in (-2.09, 2.09):
        for z, h in ((21.78, -0.24), (22.49, 0.1), (23.52, 0.44), (24.34, 0.44)):
            b.frame.rod((X + u, z, h - 0.10), (X + u, z, h + 0.97), 0.039, "metal_rust", IRON)
        for h in (0.46, 0.95):
            b.frame.rod((X + u, 21.73, -0.26 + h), (X + u, 23.52, 0.44 + h),
                        0.044, "metal_painted", SAGE)
            b.frame.rod((X + u, 23.52, 0.44 + h), (X + u, 24.53, 0.44 + h),
                        0.044, "metal_painted", SAGE)
        b.solid.beam((X + u, 21.73, 0.20), (X + u, 23.52, 0.90), 0.085, 1.09)
        b.solid.block(rect(X + u, 24, 0.08, 0.96), 0.44, 1.37)


def _clock(b):
    # A landmark readable from Garden Lane and the workers' path.
    z = 26.92
    b.frame.block(rect(X, z, 3.56, 3.36), 8.91, 11.88, "brick_mill", BRICK)
    for y, w in ((9.12, 3.76), (11.64, 3.84), (11.84, 4.12)):
        b.frame.block(rect(X, z, w, w), y, y + 0.20, "concrete", BONE)
    for sign in (1, -1):
        for normal in ((0, sign), (sign, 0)):
            s = Front((X, z), normal)
            d = 1.82
            h = 10.47
            for r, c in ((1.11, IRON), (1.03, OCHRE), (0.96, BONE)):
                b.frame.rod(s.p(0, d - 0.23, h), s.p(0, d, h), r,
                            "metal_painted" if c != BONE else "trim", c, 28)
                d += 0.034
            for i in range(12):
                t = math.tau * i / 12
                a, c, w = 0.74 if i % 3 == 0 else 0.80, 0.9, 0.042 if i % 3 else 0.065
                b.trim.beam(s.p(math.sin(t) * a, d, h + math.cos(t) * a),
                                s.p(math.sin(t) * c, d, h + math.cos(t) * c), w, w, "metal_painted", IRON)
            for t, r in ((4.88, 0.60), (1.99, 0.74)):
                b.frame.rod(s.p(0, d + 0.04, h), s.p(math.sin(t) * r, d + 0.04, h + math.cos(t) * r),
                            0.052, "metal_painted", (0.14, 0.14, 0.12), 6, 0.025)
    corners = [(X + u, z + v, 12.02) for u, v in ((-2.18, -2.18), (2.18, -2.18), (2.18, 2.18), (-2.18, 2.18))]
    for a, c in zip(corners, corners[1:] + corners[:1]):
        b.frame.panel((a, c, (X, z, 14.28)), (0, 0, 1), "roof_slate", SAGE)
        b.frame.rod(a, (X, z, 14.26), 0.062, "metal_painted", COPPER)
    b.frame.rod((X, z, 14.08), (X, z, 15.06), 0.091, "metal_rust", COPPER, 8, 0.016)
    b.trim.rod((X, z, 14.14), (X, z, 14.37), 0.16, "metal_painted", OCHRE, 10, 0.09)


def build(copies):
    b = Block("school", X, 31.5)
    _building(b)
    _entrance(b)
    _clock(b)
    b.finish()
    yard()


def _swings(b):
    x, z = X - 7.25, 22.89
    y = SOIL
    pipe = (0.37, 0.46, 0.44)
    b.frame.top(rect(x, z, 5.78, 3.86), SOIL + 0.008, "lawn_leafy", MORTAR)
    for dx in (-2.50, 0.0, 2.50):
        for d in (-1, 1):
            at = (x + dx, z + d * 1.28, y)
            b.frame.rod(at, (x + dx, z, y + 2.76), 0.053, "metal_painted", pipe)
            b.frame.rod(at, (at[0], at[1], y + 0.11), 0.148, "barrier_concrete", MORTAR, 8, 0.11)
            b.solid.rod((at[0], at[1], y - 0.09), (x + dx, z, y + 2.76), 0.065, "concrete")
        b.trim.rod((x + dx, z - 0.71, y + 1.25), (x + dx, z + 0.71, y + 1.25),
                   0.038, "metal_rust", RUST)
        b.solid.rod((x + dx, z - 0.71, y + 1.25), (x + dx, z + 0.71, y + 1.25),
                    0.06, "concrete")
    b.frame.rod((x - 2.72, z, y + 2.73), (x + 2.72, z, y + 2.73), 0.084, "metal_painted", pipe, 10)
    for dx in (-1.87, -0.64, 0.62, 1.86):
        for d in (-1, 1):
            px = x + dx + d * 0.24
            b.trim.rod((px - 0.04, z, y + 2.73), (px + 0.04, z, y + 2.73),
                       0.097, "metal_rust", RUST)
            if dx > 1:
                if d > 0:
                    b.trim.rod((px, z, y + 2.7), (px, z, y + 1.79), 0.016, "metal_rust", IRON)
                continue
            b.frame.rod((px, z, y + 2.72), (px, z, y + 0.54), 0.014, "metal_rust", IRON, 4)
        if dx < 1:
            b.frame.block(rect(x + dx, z, 0.56, 0.23), y + 0.46, y + 0.52, "tyre", IRON)
            b.solid.block(rect(x + dx, z, 0.56, 0.23), y + 0.43, y + 0.55)
            b.near.stain(x + dx, z, y + 0.019, 0.84, 1.69, 0.26)
    for j in range(2):
        b.near.stain(x + j, z + 1.56, y + 0.022 + j * 0.002, 1.54, 0.79, 0.06, "decal_leaves")


def _slide(b):
    x, z, y = X + 7.42, 22.97, SOIL
    top = y + 1.92
    b.frame.top(rect(x, z, 5.42, 2.1), y + 0.007, "lawn_dead")
    b.frame.block(rect(x + 1.27, z, 0.88, 0.81), top - 0.1, top, "manhole", SAGE)
    b.solid.block(rect(x + 1.27, z, 0.88, 0.81), top - 0.12, top)
    for sign in (1, -1):
        v = z + sign * 0.39
        for dx, foot in ((0.9, 0.9), (1.66, 2.34)):
            a, c = (x + foot, v, y - 0.02), (x + dx, v, top + 0.56)
            b.frame.rod(a, c, 0.043, "metal_painted", OXIDE)
            b.solid.rod(a, c, 0.062, "concrete")
        b.frame.rod((x + 0.9, v, top + 0.56), (x + 1.69, v, top + 0.56),
                    0.046, "metal_painted", OXIDE)
    for j in range(7):
        h = top - j * 0.268
        u = x + 1.66 + (top + 0.56 - h) * 0.27
        b.frame.rod((u, z - 0.40, h), (u, z + 0.40, h), 0.040, "metal_rust", RUST)
    b.solid.beam((x + 2.34, z, y), (x + 1.76, z, top), 0.74, 0.11)
    sections = ((0.86, 1.92), (0.51, 1.82), (-1.57, 0.42), (-1.83, 0.31), (-2.53, 0.28))
    for (a, h), (c, k) in zip(sections, sections[1:]):
        start, end = (x + a, z, y + h), (x + c, z, y + k)
        b.frame.beam(start, end, 0.71, 0.057, "metal_painted", BONE)
        b.solid.beam(start, end, 0.82, 0.12, "concrete")
        for sign in (-1, 1):
            v = z + sign * 0.36
            b.frame.beam((x + a, v, y + h + 0.06), (x + c, v, y + k + 0.06),
                         0.056, 0.18, "metal_painted", OCHRE)
    for sign in (-1, 1):
        v = z + sign * 0.27
        b.trim.rod((x - 2.17, v, y), (x - 2.17, v, y + 0.30), 0.03, "metal_rust", IRON)


def yard():
    b = Block("schoolyard", X, 22.0)
    for sign in (-1, 1):
        ends = sorted((X + sign * 3.4, X + sign * 11.8))
        fence(b, (ends[0], 20.24), (ends[1], 20.24), SOIL, 1.25, RUST)
        fence(b, (X + sign * 11.8, 20.24), (X + sign * 11.8, 27.28), SOIL, 1.25, RUST)
        for u in ends:
            b.wall(rect(u, 20.24, 0.48, 0.48), SOIL - 0.08, 0.92, "brick", BRICK)
            b.frame.block(rect(u, 20.24, 0.6, 0.6), 0.92, 1.09, "concrete", BONE)
            b.trim.block(rect(u, 20.24, 0.5, 0.5), 1.09, 1.16, "concrete", MORTAR)
    _swings(b)
    _slide(b)
    # The front path is poured in sections, with two old saw cuts.
    for z in (20.63, 21.57):
        b.trim.top(rect(X, z, 6.78, 0.016), PAVING + 0.007, "road_patch", IRON)
    b.near.stain(X - 2.28, 21.12, PAVING + 0.012, 1.32, 1.63, 0.74, "decal_crack")
    b.near.stain(X + 2.84, 20.66, PAVING + 0.01, 1.46, 1.26, 0.37, "decal_leaves")
    b.finish()
