"""Wooded cuts, retaining masonry and both ends of the high path."""

import math
import random

from .. import mill_road
from ..core import mul
from .kit import (
    APRON, BONE, BRICK, IRON, MORTAR, RUST, SOIL, TIMBER, Block, Parts, fence, point, rect,
)

STAIR_X = -45
STAIR_HALF = 1.68


def crest(z):
    """The plateau west of x = -22, sampled on the old road's actual profile."""
    return mill_road.surface(-45, -z)


def footpath(z):
    t = (z - 62) / 57
    return STAIR_X - 4.9 * math.sin(t * math.tau) * math.sin(t * math.pi)


def _cut(name, a, b, normal, floor, seed, overhang=3.7):
    """The same steep broken rock faces are used for drawing and collision.

    The crest is irregular, but always above mantle height. It rolls back
    down into the existing wooded terrain. The end profiles share corners.
    """
    rng = random.Random(seed)
    block = Block(name, *a)
    n = math.ceil(math.dist(a, b) / 2.4)
    previous = None
    for j in range(n + 1):
        t = j / n
        x, z = a[0] + t * (b[0] - a[0]), a[1] + t * (b[1] - a[1])
        y = floor(x, z)
        u = rng.uniform(-0.5, 0.5) if j not in (0, n) else 0
        high = overhang + math.sin(j * 0.7) * 0.38 + rng.uniform(-0.32, 0.57)
        ring = []
        for d, h in ((u - 0.10, -0.38), (u + 0.12, 0.84), (u + 0.22, high * 0.67),
                     (u + 0.70, high), (u + 2.7, high + 0.28), (u + 6.5, -0.5)):
            if j == 0 or j == n:
                d = 0 if h < 0 else max(0, d - 0.72)
            ring.append((x - normal[0] * d, z - normal[1] * d, y + h))
        if previous:
            for i in range(len(ring) - 1):
                c = rng.uniform(0.85, 1.07)
                tint = [(0.29, 0.29, 0.21), (0.55, 0.48, 0.37), (0.42, 0.41, 0.34),
                        (0.54, 0.49, 0.42), (0.60, 0.60, 0.55)][i]
                key = ("lawn_leafy", "barrier_concrete", "barrier_concrete", "lawn_dead", "lawn_dead")[i]
                quad = (previous[i], ring[i], ring[i + 1], previous[i + 1])
                facing = (*normal, 0) if i < 3 else (0, 0, 1)
                for tri in ((quad[0], quad[1], quad[2]), (quad[2], quad[3], quad[0])):
                    block.frame.panel(tri, facing, key, mul(tint, c))
                    if i < 4:
                        block.solid.panel(tri, facing, "concrete")
            if j > 1:
                # Patches of dead growth hanging in the damp bends of the rock.
                s = rng.uniform(0.65, 1.5)
                pos = point(x + normal[0] * (0.2 - u), z + normal[1] * (0.2 - u), y - 0.09)
                for h in (0.0, 1.2, 2.1):
                    block.trim.card(pos, s, s * 0.79, h, "weed_card", color=(0.60, 0.53, 0.43))
        previous = ring
    block.finish()


def perimeter():
    def ground(x, z):
        return SOIL

    _cut("orchard_cut", (-96, -46), (-96, 57.35), (1, 0), ground, 284)
    _cut("north_cut", (-96, -46), (38.45, -46), (0, 1), ground, 312)
    _cut("garden_turn", (38.45, -46), (38.45, -18.3), (-1, 0), ground, 77)
    _cut("garage_bank", (-96, 57.35), (-54, 57.35), (0, -1), ground, 28, 4.15)
    _cut("ridge_cut", (-54, 57.35), (-54, 120), (1, 0), lambda x, z: crest(max(z, 62)) if z > 60 else SOIL, 953)
    _cut("works_cut", (-54, 120), (-54, 137.1), (1, 0), lambda x, z: APRON, 144, 4.4)
    # Continue the old fence round the service station where the garden fence stops.
    yard = Block("back_lot", 35, 52)
    fence(yard, (38.45, 39.94), (38.45, 57.35), SOIL, 2.27)
    fence(yard, (38.45, 57.35), (30.4, 57.35), SOIL, 2.27)
    # Close the little sliver above the old board corner.
    fence(yard, (38.45, -18.45), (38.45, -17.9), SOIL, 2.27)
    yard.finish()


def _retaining():
    """Return walls to the old plateau. The centre is left for the stair."""
    yard = Block("school_retaining", -35, 59)
    for a, b in ((-54.2, STAIR_X - STAIR_HALF), (STAIR_X + STAIR_HALF, -22)):
        yard.wall((a, 57.55, b, 62.02), SOIL - 0.12, crest(62), "brick_mill",
                  (0.57, 0.56, 0.51), hide=True)
        yard.frame.block((a, 57.46, b, 57.90), crest(62) - 0.15, crest(62) + 0.02, "concrete", MORTAR)
        fence(yard, (a, 57.78), (b, 57.78), crest(62), 2.15)
        for i in range(1, math.ceil((b - a) / 3.8)):
            x = a + (b - a) * i / math.ceil((b - a) / 3.8)
            yard.wall(rect(x, 57.43, 0.36, 0.35), SOIL - 0.1, crest(62) - 0.15, "brick_mill")
            yard.trim.block(rect(x, 57.43, 0.43, 0.42), crest(62) - 0.18, crest(62),
                            "barrier_concrete", BONE)
    # The shelf falls away toward the county road. Carry the same profile across
    # the otherwise open 4.5 m drop at z = 62 behind the Ashgrove yards.
    for a, b in ((-22, -10), (-10, -5), (-5, -2.5), (-2.5, -1.6), (-1.6, -0.7), (-0.7, 0)):
        ya, yb = mill_road.surface(a, -62), mill_road.surface(b, -62)
        cornice = ((a, 57.55, max(ya, SOIL)), (b, 57.55, max(yb, SOIL)),
                   (b, 62, yb), (a, 62, ya))
        face = ((a, 57.55, -1.15), (b, 57.55, -1.15), cornice[1], cornice[0])
        for mb in (yard.frame, yard.solid):
            mb.panel(cornice, (0, 0, 1), "lawn_leafy", MORTAR)
            mb.panel(face, (0, -1, 0), "brick_mill", (0.48, 0.46, 0.42))
        if a < -5:
            for h in (0.07, 1.05, 2.18):
                yard.frame.rod((a, 57.78, ya + h), (b, 57.78, yb + h), 0.038, "metal_rust", RUST)
            q = ((a, 57.78, ya), (b, 57.78, yb), (b, 57.78, yb + 2.18), (a, 57.78, ya + 2.18))
            for sign in (1, -1):
                yard.frame.panel(q, (0, sign, 0), "chainlink", IRON)
                yard.solid.panel(q, (0, sign, 0), "concrete")
    yard.finish()


def _steps(name, z0, z1, low, high):
    """Two flights of thirteen 17–18 cm risers, a flat landing and handrails.

    The sloping collision follows the tread noses. Side plates and returns
    keep a player beside the run from stepping under the stair.
    """
    block = Block(name, STAIR_X, (z0 + z1) / 2, low)
    left, right = STAIR_X - STAIR_HALF, STAIR_X + STAIR_HALF
    landing = 1.55
    tread = (abs(z1 - z0) - landing) / 26
    rise = (high - low) / 26
    direction = 1 if z1 > z0 else -1
    spans = []
    z = z0
    for flight in (0, 1):
        a = z
        y0 = low + flight * 13 * rise
        for i in range(13):
            top = y0 + (i + 1) * rise
            lo, hi = sorted((z, z + direction * tread))
            block.frame.block((left, lo, right, hi), top - rise - 0.01, top, "concrete_yard",
                              (0.73, 0.71, 0.67), skip="-z")
            # Painted cast-iron nose strips. Only upper and lower ones retain much paint.
            nose = z + direction * 0.024
            block.trim.block((left + 0.04, nose - 0.026, right - 0.04, nose + 0.026),
                             top - 0.032, top + 0.006, "metal_painted",
                             (0.69, 0.49, 0.21) if i in (0, 12) else IRON, skip="-z")
            z += direction * tread
        y1 = y0 + rise * 13
        spans.append((a, z, y0, y1))
        if not flight:
            lo, hi = sorted((z, z + landing * direction))
            block.frame.block((left, lo, right, hi), y1 - 0.18, y1, "concrete", MORTAR)
            spans.append((z, z + direction * landing, y1, y1))
            z += direction * landing
    for a, b, ya, yb in spans:
        block.solid.panel(((left, a, ya), (left, b, yb), (right, b, yb), (right, a, ya)),
                          (0, 0, 1), "concrete")
        for sign, edge in ((-1, left), (1, right)):
            # Board-formed concrete cheeks. The rail has a solid kick plate and
            # uprights at each landing, plus a thinner return at knee height.
            x = edge - sign * 0.095
            wall = ((edge, a, low - 0.2), (edge, b, low - 0.2),
                    (edge, b, yb + 0.10), (edge, a, ya + 0.10))
            block.frame.panel(wall, (sign, 0, 0), "brick_mill", BRICK)
            block.solid.panel(wall, (sign, 0, 0), "concrete")
            block.frame.beam((x, a, ya + 0.11), (x, b, yb + 0.11), 0.22, 0.22, "concrete", MORTAR)
            for level in (0.60, 1.11):
                block.frame.rod((x, a, ya + level), (x, b, yb + level), 0.036, "metal_painted", RUST)
            n = math.ceil(abs(b - a) / 1.15)
            for i in range(n + (b == spans[-1][1])):
                f = i / n
                u, y = a + (b - a) * f, ya + (yb - ya) * f
                block.frame.rod((x, u, y + 0.12), (x, u, y + 1.13), 0.039, "metal_rust", RUST)
                block.trim.block(rect(x, u, 0.16, 0.12), y + 0.20, y + 0.23, "metal_rust", BONE)
            rail = ((x, a, ya - 0.1), (x, b, yb - 0.1), (x, b, yb + 1.12), (x, a, ya + 1.12))
            for side in (1, -1):
                block.solid.panel(rail, (side, 0, 0), "concrete")
    block.finish()


def _trail():
    rng = random.Random(34)
    site = Block("high_path", -45, 92)
    last = None
    for i in range(59):
        z = 62 + i
        x = footpath(z)
        w = 1.29 + rng.uniform(-0.13, 0.18)
        y = crest(z)
        if last:
            lx, lz, ly, lw = last
            for f, g, mat, tint in ((-1, -0.70, "lawn_leafy", MORTAR), (-0.70, 0.7, "concrete_yard", TIMBER),
                                    (0.70, 1.0, "lawn_leafy", MORTAR)):
                strip = ((lx + f * lw, lz, ly + 0.02), (lx + g * lw, lz, ly + 0.02),
                         (x + g * w, z, y + 0.02), (x + f * w, z, y + 0.02))
                site.frame.panel(strip, (0, 0, 1), mat, mul(tint, rng.uniform(0.85, 0.98)))
        if i % 3 == 0 and 0 < i < 58:
            v = x + rng.choice((-1, 1)) * w * 0.9
            site.near.stain(v, z, y + 0.048, 1.5, 0.8, rng.uniform(0, 2.2), "decal_leaves")
        last = (x, z, y, w)
    site.finish()


def _ditch():
    # The old steel guardrail is still dented around the wreck. A second run of
    # safety mesh follows the actual fall beyond it, past the broken spans.
    bank = Block("lower_bank", 9.8, 89)
    x = 9.84
    start = 57.35
    for piece in range(32):
        a = start + (121 - start) * piece / 32
        b = start + (121 - start) * (piece + 1) / 32
        def height(z):
            if z < 62:
                return SOIL
            # x = 9 lies on the old ditch line. Interpolate the source triangles.
            def profile(v):
                lo, hi = mill_road.surface(9, -v), mill_road.surface(11, -v)
                return lo + (hi - lo) * (x - 9) / 2
            h = int(z)
            return profile(h) if h >= 121 else profile(h) + (z - h) * (profile(h + 1) - profile(h))
        ya, yb = height(a), height(b)
        bank.frame.rod((x, a, ya - 0.36), (x, a, ya + 2.20), 0.06, "metal_rust", RUST)
        bank.frame.rod((x, a, ya + 2.09), (x, b, yb + 2.09), 0.035, "metal_painted", IRON)
        q = ((x, a, ya - 0.38), (x, b, yb - 0.38), (x, b, yb + 2.09), (x, a, ya + 2.09))
        for sign in (-1, 1):
            bank.frame.panel(q, (sign, 0, 0), "chainlink", MORTAR)
            bank.solid.panel(q, (sign, 0, 0), "concrete")
    bank.finish()


def high_path():
    _retaining()
    _steps("school_stair", 49.75, 62.0, SOIL, crest(62))
    _steps("freight_stair", 132.25, 120.0, APRON, crest(120))
    _trail()
    _ditch()
