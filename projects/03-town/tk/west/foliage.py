"""Hardwood street trees, banks of bare alder and patchy autumn undergrowth."""

import math
import random

from .. import mill_road, street_kit as sk, yards
from ..core import instance, mul
from .kit import Block, Parts, MORTAR, PAVING, SAGE, SOIL, TIMBER, point
from .terrain import crest, footpath


def _mat(seed):
    """One clump covers roughly 1.5 m. No per-blade scene nodes."""
    rng = random.Random(381 + seed)
    m = Parts()
    for j in range(10):
        x = rng.gauss(0, 0.43)
        z = rng.gauss(0, 0.33)
        h = rng.uniform(0.14, 0.43)
        w = rng.uniform(0.25, 0.67)
        key = ("grass_card", "grass_blade_card", "weed_card")[j % 3]
        orient = rng.uniform(0, math.pi)
        tint = mul((TIMBER, MORTAR, SAGE)[seed % 3], rng.uniform(0.80, 1.13))
        for a in (orient, orient + 1.42):
            m.card(point(x, z, -0.04), w, h, a, key, color=tint)
    return m


def _carpet(copies, rng, x, z, y, spread=1.0):
    seed = rng.randrange(3)
    copies.put(f"stand_{seed}", lambda: _mat(seed), (x, z, y), rng.uniform(0, math.tau),
               rng.uniform(0.65, 1.32) * spread, category="tuft")


def _alder(copies, rng, x, z, y, scale):
    # Reuse the valley's own twig pattern and trunk heft across the cutting.
    seed = rng.randrange(3)
    copies.put(f"alder_{seed}", lambda: mill_road.valley_tree(seed + 20), (x, z, y - 0.07),
               rng.uniform(0, math.tau), scale, category="copse")


def _fringe(copies, rng, a, c, normal):
    size = math.dist(a, c)
    n = math.ceil(size / 1.65)
    for j in range(n):
        u = (j + rng.uniform(0.1, 0.9)) / n
        x = a[0] + u * (c[0] - a[0])
        z = a[1] + u * (c[1] - a[1])
        offset = rng.uniform(0.7, 1.39)
        px, pz = x + normal[0] * offset, z + normal[1] * offset
        _carpet(copies, rng, px, pz, SOIL, 1.19)
        if rng.random() > 0.45:
            _alder(copies, rng, px, pz, SOIL, rng.uniform(0.80, 1.43))
        elif rng.random() > 0.5:
            copies.put("thorns", lambda: yards._shrub(124), (px, pz, SOIL), rng.uniform(0, 6.28),
                       rng.uniform(0.82, 1.27), category="tuft")
        if rng.random() > 0.35:
            # Oak and alder layering above the crest. Their root disks enter
            # the bank. A second, more distant tree line is supplied by Godot.
            _alder(copies, rng, x - normal[0] * 1.45, z - normal[1] * 1.45, SOIL + 1.39,
                    rng.uniform(1.03, 1.54))


def _grove(copies, rng):
    """Leave a route for the shoulder camera too, particularly on the bend."""
    trees = []
    for _ in range(460):
        x, z = rng.uniform(-53.25, -15.05), rng.uniform(62.6, 118.77)
        if abs(x - footpath(z)) < 2.48:
            continue
        if any((x - u) ** 2 + (z - v) ** 2 < 5.95 for u, v in trees):
            continue
        # A break in the wood on the approach gives a glimpse of the mill.
        if 99 < z < 118 and x > footpath(z) and rng.random() < 0.72:
            continue
        trees.append((x, z))
        # Between -22 and -10 the old road triangles take a straight line
        # through the hillside. Follow those triangles, not the design curve.
        t = max(x + 22, 0) / 12.0
        y = crest(z) + (mill_road.surface(-10, -z) - crest(z)) * t
        _alder(copies, rng, x, z, y, rng.uniform(0.67, 1.36))
        _carpet(copies, rng, x, z, y)
    # Stagger the understorey on the west of the path. In the bend it is
    # too narrow for trees but there is room below shoulder height.
    for j in range(65):
        z = rng.uniform(63.5, 118.4)
        x = rng.uniform(-53.35, min(-50.4, footpath(z) - 2.7))
        _carpet(copies, rng, x, z, crest(z), 1.27)
        if j % 4 == 0:
            copies.put("thorns", lambda: yards._shrub(124), (x, z, crest(z) - 0.05),
                       rng.uniform(0, 6.28), rng.uniform(0.74, 1.45), category="tuft")
    for j in range(66):
        z = 63 + 55 * (j / 66)
        x = footpath(z) + rng.choice((-1, 1)) * rng.uniform(1.51, 2.67)
        _carpet(copies, rng, x, z, crest(z), 1.03)
        if rng.random() > 0.67:
            copies.put("thorns", lambda: yards._shrub(124), (x, z, crest(z) - 0.04),
                       rng.uniform(0, math.tau), rng.uniform(0.7, 1.17), category="tuft")


def _street(copies, rng):
    # On the four market planters the root disks sit on the little square of
    # earth above the kerb. The other trees stand at the lawn's own height.
    variants = sk.tree_variants()
    trees = [(-69.04, -6.06), (-46.48, -6.06), (-69.04, 5.94), (-46.48, 5.94),
             (-69.74, 29.44), (-46.3, 35.23), (-65.23, 38), (-33.71, -11.39),
             (-33.19, 4.69), (-33.12, 24.75), (-36.04, 38.60), (-40.49, 55.61),
             (-18.96, -42.28), (-11.64, -32.24), (4.41, -35.35), (7.21, -42.02),
             (26.3, -39.79), (33.16, -40.01), (-32.85, -32.81), (-69, -20.24),
             (-45.36, -20.12), (-84.87, 20.53), (-92.01, 20.05), (-84.62, -22.2),
             (-90.69, -16.26), (-88.14, 42.23), (-62.4, -42.92)]
    for i, (x, z) in enumerate(trees):
        scale = rng.uniform(0.56, 0.72) if i < 4 else rng.uniform(0.69, 1.08)
        y = PAVING + 0.476 if i < 4 else SOIL
        instance(variants[i % len(variants)], f"copse_maple_{i}", "west_end",
                 point(x, z, y - 0.04), rng.uniform(0, math.tau), scale)
        _carpet(copies, rng, x, z, y, 0.77 if i < 4 else 1.08)
    # Narrow dirt verges between the old layout and the new one.
    for a, z, c, d in ((-36.9, -17.92, -36.9, 7.5), (-32.51, 20.11, -32.51, 40.19),
                       (-71.2, -30.69, -38, -30.69), (-33.25, -43.41, 22, -43.41),
                       (-75.5, -20.71, -31.14, -20.71), (-37.28, 53.95, -22.5, 53.95),
                       (-68.65, 37.49, -47.1, 37.49), (-91.1, 18.8, -81.3, 18.8),
                       (-80.28, 21.26, -80.28, 42.91), (-92.41, 17.91, -92.41, 48.3),
                       (-91.97, -25.58, -80.68, -25.58), (-65.76, -19.55, -47.77, -19.55)):
        length = math.hypot(c - a, d - z)
        for _ in range(round(length * 0.86)):
            t = rng.random()
            u, v = a + t * (c - a), z + t * (d - z)
            _carpet(copies, rng, u + rng.uniform(-0.23, 0.23), v + rng.uniform(-0.23, 0.23), SOIL)


def build(copies):
    rng = random.Random(1528)
    _street(copies, rng)
    _grove(copies, rng)
    _fringe(copies, rng, (-96, -46), (-96, 57.35), (1, 0))
    _fringe(copies, rng, (-96, -46), (38.45, -46), (0, 1))
    _fringe(copies, rng, (38.45, -46), (38.45, -18.47), (-1, 0))
    _fringe(copies, rng, (-96, 57.35), (-54, 57.35), (0, -1))
