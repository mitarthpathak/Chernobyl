"""The siding on the old mill slab. Standard gauge, with a 45-foot boxcar."""

import math
import random

from ..core import light, mul
from ..mill_road import surface
from .kit import (
    APRON as Y, BONE, BRICK, IRON, MORTAR, OCHRE, OXIDE, RUST, SAGE, SLATE, TIMBER,
    Block, Parts, fence, point, rect,
)
from .terrain import STAIR_HALF, STAIR_X, crest

RAIL = 133.85
GAUGE = 1.435
CARRIAGE = -29.5
WHEEL = 0.414
HEAD = Y + 0.152
AXLE = HEAD + WHEEL


def _rim(x):
    """Match the three intervals of the road mesh, including its final taper."""
    if x <= -22:
        return crest(120)
    a, b = (-22, -10) if x <= -10 else (-10, -5)
    return surface(a, -120) + (surface(b, -120) - surface(a, -120)) * (x - a) / (b - a)


def back_wall():
    # Where the ridge drops into the apron the retaining wall shows a rough
    # concrete apron on the yard side. The stairs occupy the gap in the middle.
    b = Block("freight_wall", -29, 121, Y)
    for start, stop in ((-54, STAIR_X - STAIR_HALF), (STAIR_X + STAIR_HALF, -22),
                        (-22, -10), (-10, -8.94)):
        h0, h1 = _rim(start), _rim(stop)
        cap = ((start, 120, h0), (stop, 120, h1), (stop, 121.38, h1), (start, 121.38, h0))
        face = ((start, 121.38, Y - 0.1), (stop, 121.38, Y - 0.1), cap[2], cap[3])
        for dest in (b.frame, b.solid):
            dest.panel(face, (0, 1, 0), "brick_mill", (0.64, 0.6, 0.55))
            dest.panel(cap, (0, 0, 1), "concrete", MORTAR)
        b.frame.beam((start, 121.38, h0), (stop, 121.38, h1), 0.2, 0.2, "barrier_concrete", MORTAR)
        # A continuous protection fence along the crest. Match the wire to the
        # top rail even over the tapered return at the gate.
        n = math.ceil((stop - start) / 3.0)
        for i in range(n):
            a = start + (stop - start) * i / n
            c = start + (stop - start) * (i + 1) / n
            h, k = _rim(a), _rim(c)
            b.frame.rod((a, 120.15, h - 0.2), (a, 120.15, h + 2.2), 0.045, "metal_rust", IRON)
            b.frame.rod((a, 120.15, h + 2.09), (c, 120.15, k + 2.09), 0.035, "metal_rust", IRON)
            q = ((a, 120.15, h), (c, 120.15, k), (c, 120.15, k + 2.1), (a, 120.15, h + 2.1))
            for sign in (-1, 1):
                b.frame.panel(q, (0, sign, 0), "chainlink", MORTAR)
                b.solid.panel(q, (0, sign, 0), "concrete")
            if i > 0:
                b.wall(rect(a, 121.49, 0.28, 0.30), Y - 0.16, h - 0.06, "barrier_concrete", MORTAR)
    # Close the exposed return facing the old ramp.
    for x, sign in ((-8.94, 1), (STAIR_X + STAIR_HALF, -1), (STAIR_X - STAIR_HALF, 1)):
        high = _rim(x)
        q = ((x, 120, Y), (x, 121.38, Y), (x, 121.38, high), (x, 120, high))
        b.frame.panel(q, (sign, 0, 0), "brick_mill", MORTAR)
        b.solid.panel(q, (sign, 0, 0), "concrete")
    b.finish()


def facade():
    b = Block("freight_shed", -33, 137.35, Y)
    # All the way to the existing dock house. These massing blocks are closed,
    # so a slightly inset proxy hides the weaving machinery behind them.
    b.wall((-54.4, 136.98, -44.0, 145.0), Y - 0.26, Y + 5.5, "brick_mill", BRICK, hide=True)
    b.wall((-44.0, 136.88, -12.0, 137.58), Y - 0.22, Y + 7.87, "brick_mill", BRICK, hide=True)
    b.frame.block((-54.5, 136.81, -43.88, 145.1), Y + 5.45, Y + 5.68, "roof_tin", RUST)
    b.frame.block((-44.1, 136.68, -11.99, 137.6), Y + 7.76, Y + 8.04, "concrete", MORTAR)
    b.wall((-54.2, 136.71, -12.1, 136.99), Y - 0.1, Y + 0.65, "barrier_concrete", MORTAR)
    for i in range(10):
        x = -53.3 + i * 4.48
        top = 5.5 if x < -44 else 7.76
        b.wall(rect(x, 136.78, 0.34, 0.34), Y, Y + top, "brick_mill", MORTAR)
        if i >= 2:
            b.trim.block(rect(x, 136.65, 0.47, 0.25), Y + top - 0.3, Y + top, "concrete", MORTAR)
        x += 2.24
        if i >= 9:
            continue
        if i in (0, 2, 5, 8):
            b.frame.block(rect(x, 136.75, 3.63, 0.13), Y + 0.65, Y + 3.88,
                          "roof_tin", SLATE if i % 2 else SAGE)
            for h in (0.7, 2.15, 3.88):
                b.trim.block(rect(x, 136.63, 3.89, 0.12), Y + h, Y + h + 0.13, "metal_rust", IRON)
            b.trim.rod((x - 1.66, 136.52, Y + 1.59), (x - 1.66, 136.52, Y + 2.14),
                       0.031, "metal_painted", OCHRE)
        if i < 2:
            continue
        _factory_window(b, x, 136.85, Y + 4.85, i)
        if i in (3, 6, 7):
            _factory_window(b, x, 136.85, Y + 1.6, i + 1)
    for x in (-43.96, -30.61, -17.1):
        b.trim.rod((x, 136.46, Y + 0.15), (x, 136.46, Y + 7.8), 0.092, "metal_rust", RUST)
        for i in range(5):
            h = Y + 0.8 + i * 1.63
            b.near.rod((x, 136.46, h), (x, 136.46, h + 0.12), 0.109, "metal_painted", IRON)
        b.trim.rod((x, 136.46, Y + 0.24), (x, 136.11, Y + 0.04), 0.092, "metal_rust", RUST)
        b.near.stain(x, 135.85, Y + 0.011, 1.3, 1.8, 0.0, "decal_grime")
    b.finish()


def _factory_window(b, x, z, y, i):
    b.frame.block(rect(x, z, 3.38, 0.055), y, y + 1.83, "glass_dirty", (0.31, 0.35, 0.37))
    b.trim.block(rect(x, z - 0.10, 3.64, 0.26), y - 0.1, y, "concrete", MORTAR)
    for h in (0, 0.6, 1.2, 1.8):
        b.trim.block(rect(x, z - 0.046, 3.42, 0.058), y + h, y + h + 0.04, "metal_painted", IRON)
    for j in range(7):
        b.trim.block(rect(x - 1.68 + j * 0.56, z - 0.035, 0.04, 0.05),
                     y, y + 1.83, "metal_rust", IRON)
    if i % 3 == 1:
        b.trim.block(rect(x - 0.83, z - 0.11, 1.18, 0.04), y + 0.61, y + 1.8, "plywood", MORTAR)
        b.near.block(rect(x + 1.41, z - 0.035, 0.52, 0.012), y + 0.04, y + 0.60, "interior_dark")


def _tie():
    p = Parts()
    p.block(rect(0, 0, 0.23, 2.58), -0.016, 0.059, "wood_weathered", (0.44, 0.36, 0.32), "-z", True)
    for sign in (-1, 1):
        p.block(rect(0, sign * GAUGE / 2, 0.235, 0.29), 0.058, 0.074, "metal_rust", RUST)
    return p


def track(copies):
    rng = random.Random(367)
    b = Block("siding", -32, RAIL, Y)
    b.frame.top((-54, RAIL - 1.48, -10, RAIL + 1.48), Y + 0.013, "lawn_leafy", (0.67, 0.61, 0.55))
    for i in range(71):
        x = -53.75 + i * 0.62
        copies.put("tie", _tie, (x, RAIL + rng.uniform(-0.04, 0.04), Y), rng.uniform(-0.016, 0.016))
    # A shallow bed under the closely spaced sleepers keeps a foot or a rolling
    # can off the concrete in the 39 cm gaps. The heads of the rails stand proud.
    b.solid.block((-54, RAIL - 1.28, -10.2, RAIL + 1.28), Y - 0.02, Y + 0.059)
    for side in (-1, 1):
        z = RAIL + side * GAUGE / 2
        for h, w, key in ((0.074, 0.15, "metal_rust"), (0.092, 0.04, "metal_rust"), (0.125, 0.073, "manhole")):
            b.frame.block((-54.1, z - w / 2, -10.35, z + w / 2), Y + h,
                          Y + (0.092 if h < 0.08 else 0.126 if h < 0.1 else 0.152), key, RUST)
        b.solid.block((-54.1, z - 0.044, -10.35, z + 0.044), Y, HEAD)
        for anchor in (-12.0, -10.5):
            b.frame.beam((anchor, z, HEAD), (-11.24, z, HEAD + 0.99), 0.14, 0.15, "metal_rust", RUST)
    b.wall(rect(-11.21, RAIL, 0.25, 2.34), HEAD + 0.78, HEAD + 1.13, "wood_weathered", OXIDE)
    b.solid.block(rect(-11.24, RAIL, 1.02, 1.6), Y, HEAD + 0.9)
    for i in range(5):
        b.trim.block(rect(-11.35, RAIL - 1 + i * 0.5, 0.08, 0.21), HEAD + 0.83, HEAD + 1.1,
                     "metal_painted", BONE)
    # A sealed works gate at the cut, rails vanishing into its dark recess.
    b.wall((-54.3, 131.63, -53.52, 136.08), Y - 0.1, Y + 5.83, "barrier_concrete", MORTAR)
    b.wall((-53.6, 131.90, -53.42, 135.84), Y + 0.03, Y + 5.53, "roof_tin", IRON)
    for z in (131.83, 133.85, 135.91):
        b.frame.block(rect(-53.32, z, 0.16, 0.17), Y + 0.06, Y + 5.57, "metal_rust", RUST)
    b.finish()


def boxcar():
    rng = random.Random(47)
    b = Block("boxcar", CARRIAGE, RAIL, Y)
    x, z, floor = CARRIAGE, RAIL, Y + 1.16
    # Four axles. Put the tyre treads exactly on top of the 1,435 mm track.
    for bogie in (-4.86, 4.86):
        for offset in (-0.87, 0.87):
            a = x + bogie + offset
            b.trim.rod((a, z - 0.98, AXLE), (a, z + 0.98, AXLE), 0.105, "metal_rust", IRON, 10)
            for side in (-1, 1):
                r = z + GAUGE * side / 2
                for width, thickness, radius, tint in ((-0.06, 0.14, WHEEL, IRON),
                                                       (-0.08, 0.035, WHEEL + 0.026, RUST),
                                                       (0.09, 0.13, 0.17, RUST)):
                    b.trim.rod((a, r + side * width, AXLE), (a, r + side * (width + thickness), AXLE),
                               radius, "metal_rust", tint, 18)
        for side in (-1, 1):
            b.frame.block(rect(x + bogie, z + side * 0.98, 2.39, 0.23),
                          AXLE - 0.085, AXLE + 0.14, "metal_rust", IRON)
            for spring in (-0.15, 0.15):
                u = x + bogie + spring
                b.near.rod((u, z + side, AXLE), (u, z + side, floor), 0.13, "metal_rust", RUST)
    b.frame.block(rect(x, z, 13.78, 2.88), floor - 0.27, floor, "metal_painted", IRON)
    b.solid.block(rect(x, z, 13.78, 2.88), Y + 0.06, floor)
    b.wall(rect(x, z, 13.67, 2.78), floor, floor + 3.33, "metal_painted", OXIDE, hide=True)
    b.frame.block(rect(x, z, 13.86, 2.92), floor + 3.27, floor + 3.50, "roof_tin", MORTAR)
    for side in (-1, 1):
        v = z + 1.42 * side
        for i in range(17):
            dx = -6.72 + 0.84 * i
            if abs(dx) < 1.78:
                continue
            b.trim.block(rect(x + dx, v, 0.102, 0.12), floor - 0.05, floor + 3.33,
                         "metal_painted", mul(OXIDE, rng.uniform(0.69, 1.02)))
            for h in (0.2, 1.09, 2.98):
                b.near.rod((x + dx, v, floor + h), (x + dx, v + side * 0.081, floor + h),
                           0.021, "metal_rust", RUST)
        b.frame.block(rect(x, v, 3.66, 0.13), floor, floor + 3.04, "roof_tin", OXIDE)
        for h in (0, 0.25, 2.98):
            b.trim.block(rect(x, v + side * 0.10, 4.03, 0.088), floor + h, floor + h + 0.115,
                         "metal_rust", IRON)
        for s in (-1, 1):
            b.trim.block(rect(x + 1.82 * s, v + side * 0.084, 0.081, 0.08),
                         floor - 0.04, floor + 3.1, "metal_rust", RUST)
        b.trim.rod((x + 1.32, v + side * 0.125, floor + 0.32),
                   (x + 1.32, v + side * 0.125, floor + 1.66), 0.036, "metal_painted", OCHRE)
        for dx in (-5.46, -2.96, 2.96, 5.46):
            b.near.block(rect(x + dx, v + side * 0.035, 0.41, 0.014),
                         floor - 0.17, floor - 0.095, "metal_painted", BONE)
        end = x + 6.86 * side
        # Coupler and recessed end ladder.
        b.trim.block(rect(end + side * 0.28, z, 0.63, 0.22), floor - 0.41, floor - 0.19,
                     "metal_rust", RUST)
        b.trim.rod((end + side * 0.39, z, floor - 0.44),
                   (end + side * 0.39, z, floor - 0.175), 0.181, "metal_rust", IRON)
        b.solid.block(rect(end + side * 0.3, z, 0.56, 0.25), floor - 0.42, floor - 0.19)
        for step in (-1, 1):
            b.trim.rod((end + side * 0.088, z + 0.7 + step * 0.23, floor - 0.37),
                       (end + side * 0.088, z + 0.7 + step * 0.23, floor + 3.36),
                       0.025, "metal_rust", RUST)
        for i in range(12):
            h = floor - 0.27 + i * 0.30
            b.trim.rod((end + side * 0.085, z + 0.46, h), (end + side * 0.085, z + 0.94, h),
                       0.022, "metal_rust", RUST)
    b.finish()


def overhead():
    """Riveted steel portal with pipe rack, slung block and chain."""
    b = Block("pipe_bridge", -18, 130, Y)
    for x in (-19.6, -16.7):
        for z in (122.42, 135.97):
            b.wall(rect(x, z, 0.73, 0.73), Y, Y + 0.52, "barrier_concrete", MORTAR)
            b.wall(rect(x, z, 0.36, 0.36), Y + 0.52, Y + 6.44, "metal_rust", RUST)
            for side in (-0.2, 0.2):
                b.trim.block(rect(x + side, z, 0.045, 0.44), Y + 0.52, Y + 6.32, "metal_painted", SAGE)
            b.frame.beam((x, z, Y + 4.49), (x, z + (1.75 if z < 128 else -1.75), Y + 6.01),
                         0.20, 0.22, "metal_rust", RUST)
        b.frame.block(rect(x, 129.3, 0.25, 14.6), Y + 5.94, Y + 6.54, "metal_painted", SAGE)
        for i in range(12):
            z = 122.32 + 1.22 * i
            b.trim.block(rect(x, z, 0.39, 0.08), Y + 5.91, Y + 6.57, "metal_rust", MORTAR)
            b.trim.block(rect(-18.15, z, 3.10, 0.15), Y + 6.36, Y + 6.53, "metal_painted", IRON)
    for x in (-18.81, -17.78):
        y = Y + 6.89
        b.frame.rod((x, 121.92, y), (x, 137.03, y), 0.36, "metal_painted", MORTAR, 12)
        b.frame.rod((x, 121.92, y), (x, 121.92, Y + 2.61), 0.36, "metal_painted", MORTAR, 12)
        for z in (122.5, 126.36, 130.45, 135.35):
            b.trim.rod((x, z, y), (x, z + 0.18, y), 0.404, "metal_rust", RUST, 12)
    # A steel bell over a single lamp, hung to one side of the travelling block.
    x, z = -19.6, 131.84
    b.frame.rod((x, z, Y + 5.45), (x, z, Y + 6), 0.055, "metal_rust", RUST, 8)
    b.frame.rod((x, z, Y + 5.33), (x, z, Y + 5.64), 0.36, "metal_painted", SAGE, 12, 0.14)
    b.frame.rod((x, z, Y + 5.28), (x, z, Y + 5.34), 0.31, "sodium_on", BONE, 12)
    light("street_sodium_freight", point(x, z, Y + 5.1), "point", 166.0, (1.0, 0.56, 0.23))
    for x in (-18.48, -17.92):
        b.trim.rod((x, 129, Y + 6.48), (x, 129, Y + 3.84), 0.027, "wire", BONE)
    b.frame.block(rect(-18.20, 129, 0.74, 0.32), Y + 3.51, Y + 4.0, "metal_painted", OCHRE)
    b.trim.tube([point(-18.20 + 0.165 * math.cos(i * 0.43), 129, Y + 3.19 + 0.24 * math.sin(i * 0.43))
                 for i in range(4, 15)], 0.047, "metal_rust", 7)
    b.finish()


def build(copies):
    back_wall()
    facade()
    track(copies)
    boxcar()
    overhead()
