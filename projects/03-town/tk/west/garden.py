"""The eight allotments, coal shed, glasshouse and three new Garden Lane plots."""

import math
import random

from mathutils import Vector

import plan
from .. import street_kit as sk
from ..core import instance, mul
from .kit import (
    BONE, BRICK, IRON, MORTAR, OCHRE, OXIDE, PAVING, RUST, SAGE, SLATE, SOIL as Y, TIMBER,
    Block, Front, Parts, fence, point, rect,
)
from .market import pump
from .works import _supply, _truss


def _wash(b, x, z):
    for dx in (-2.0, 2.0):
        b.frame.rod((x + dx, z, Y), (x + dx, z, Y + 2.31), 0.049, "metal_painted", MORTAR)
        b.frame.rod((x + dx, z - 0.71, Y + 2.19), (x + dx, z + 0.71, Y + 2.19),
                    0.034, "metal_rust", RUST)
        b.solid.rod((x + dx, z, Y), (x + dx, z, Y + 2.32), 0.08, "concrete")
    for dz in (-0.58, 0.0, 0.58):
        pts = [point(x + t * 0.25, z + dz, Y + 2.02 + 0.17 * (t / 8) ** 2) for t in range(-8, 9)]
        b.trim.tube(pts, 0.008, "wire", 3)
        for i in (3, 7, 8, 13):
            b.near.box(pts[i] - Vector((0.012, 0.012, 0.056)), pts[i] + Vector((0.012, 0.012, 0.028)),
                       "wood_weathered", color=TIMBER)


def _homes(copies, houses):
    rng = random.Random(89)
    for lot in plan.GARDEN_LOTS:
        a, _, c, _ = lot.rect
        x, z = lot.gate_at, -30.12
        b = Block("garden_" + lot.key, x, -36)
        _, m, _, (left, right, toe) = houses[lot.key]
        steps = m @ Vector(((left + right) / 2, toe, 0))
        if abs(steps.x - x) > 0.01:
            raise ValueError(f"{lot.key} steps are not on the gate axis")
        b.wall((x - 0.67, -steps.y, x + 0.67, -29.5), Y - 0.05, Y + 0.026, "concrete", MORTAR)
        b.near.stain(x, -30.13, Y + 0.034, 1.32, 1.47, 0, "decal_crack")
        if lot.fence == "picket":
            sk.picket_run(b.frame, (a, -z), (c, -z), rng, gap=(x, -z), wear=lot.house.wear, colour=BONE)
            for u, v in ((a, x - 0.85), (x + 0.85, c)):
                b.solid.block((u, z - 0.032, v, z + 0.055), Y - 0.04, Y + 0.94)
        else:
            for u, v in ((a, x - 0.99), (x + 0.99, c)):
                fence(b, (u, z), (v, z), Y, 1.21, RUST)
        fence(b, (a, z - 0.06), (a, -38.66), Y, 1.29, SAGE)
        fence(b, (a, -40.48), (a, -44.3), Y, 1.29, SAGE)
        if lot.key == "L13":
            fence(b, (c, z), (c, -41.91), Y, 1.43, SAGE)
        # A genuine second entrance to each garden, including the shared side gate.
        post = sk.shared("mailbox", sk._mailbox)
        instance(post, "mailbox_" + lot.key, "west_end", point(x + 1.36, -29.76, 0))
        # Service feeders, attached below the eaves.
        pole, wall = {"L11": (-26, -27.7), "L12": (-9.5, -7.2), "L13": (8.3, 13.6)}[lot.key]
        start = point(pole, -29.1, PAVING + 7.17)
        end = point(wall, -lot.house.origin[1] + 0.05, 5.28)
        b.trim.tube([start.lerp(end, j / 8) - Vector((0, 0, 0.61 * math.sin(math.pi * j / 8)))
                     for j in range(9)], 0.018, "wire", 4)
        b.trim.cylinder(end, (0, 0, -1.26), 0.04, "metal_painted", segments=6, color=RUST)
        b.finish()
    b = Block("garden_back", -5, -39)
    _wash(b, 8.4, -39.72)
    _wash(b, -18.1, -35.76)
    for x, z, prop in ((-10.1, -38.0, "timber"), (-10.1, -40.18, "timber"),
                       (-9.92, -36.51, "tyres"), (1.51, -40.21, "drum"), (2.25, -40.21, "drum"),
                       (21.22, -38.50, "slats"), (-30.13, -37.06, "drum")):
        _supply(b, copies, x, z, Y, prop)
    _bed(b, copies, -31.53, -38.48, 4.76, 2)
    _bed(b, copies, 21.48, -34.71, 4.79, 1)
    b.finish()


def _fallow(variant):
    """A linked clump of bent, papery leaves, rooted at the origin."""
    m = Parts()
    rng = random.Random(260 + variant)
    for i in range(12):
        a = math.tau * i / 12
        u, v = math.sin(a), math.cos(a)
        length = rng.uniform(0.09, 0.29)
        w = rng.uniform(0.041, 0.079)
        h = rng.uniform(0.08, 0.21)
        c = mul((SAGE, TIMBER, OCHRE)[variant], rng.uniform(0.66, 1))
        tip = (u * length, v * length, rng.uniform(0.035, 0.16))
        l = (u * length * 0.64 + v * w, v * length * 0.64 - u * w, h)
        r = (u * length * 0.64 - v * w, v * length * 0.64 + u * w, h)
        m.panel(((0, 0, 0), l, r), (0, 0, 1), "lawn_dead", c)
        m.panel((r, l, tip), (0, 0, 1), "lawn_leafy", mul(c, 1.27))
    return m


def _bed(b, copies, x, z, length, variant):
    # Narrow boards are low enough to step across without a jump.
    b.frame.block(rect(x, z, 1.11, length), Y - 0.01, Y + 0.096, "lawn_leafy", BRICK)
    b.solid.block(rect(x, z, 1.19, length + 0.07), Y - 0.06, Y + 0.12)
    for side in (-1, 1):
        b.trim.block(rect(x + 0.57 * side, z, 0.046, length + 0.04), Y - 0.05, Y + 0.14,
                     "wood_weathered", TIMBER)
        b.trim.block(rect(x, z + length * side / 2, 1.1, 0.046), Y, Y + 0.14, "wood_weathered", TIMBER)
        for j in range(round(length / 0.52)):
            v = z - length / 2 + 0.32 + j * 0.49
            if variant == 0 or (j + variant) % 4 == 0:
                continue
            kind = (j + variant) % 3
            copies.put(f"fallow_{kind}", lambda: _fallow(kind), (x + side * 0.24, v, Y + 0.091),
                       j * 1.17, size=0.73 + (j % 4) * 0.09, category="tuft")


def _trellis(b, x, z):
    for side in (-1, 1):
        for direction in (-1, 1):
            b.frame.rod((x + direction * 0.64, z + side * 1.50, Y),
                        (x, z + side * 1.50, Y + 1.86), 0.042, "wood_weathered", TIMBER, 5)
            b.solid.rod((x + direction * 0.64, z + side * 1.50, Y),
                        (x, z + side * 1.50, Y + 1.86), 0.049, "concrete")
        for i in range(4):
            b.trim.rod((x + side * 0.15 * (4 - i), z - 1.52, Y + 0.25 + i * 0.378),
                       (x + side * 0.15 * (4 - i), z + 1.52, Y + 0.25 + i * 0.378),
                       0.016, "wood_weathered", MORTAR, 4)
    b.frame.rod((x, z - 1.76, Y + 1.77), (x, z + 1.76, Y + 1.77), 0.059, "wood_weathered", TIMBER)
    b.solid.block(rect(x, z, 0.68, 3.03), Y + 0.18, Y + 1.77)


def _glasshouse(b, copies, x, z):
    """A narrow cold house with missing roof panes and both ends open."""
    rng = random.Random(352)
    for sign in (-1, 1):
        u = x + sign * 1.68
        b.wall(rect(u, z, 0.18, 7.23), Y - 0.09, Y + 0.54, "brick", MORTAR)
        b.solid.block(rect(u, z, 0.074, 7.23), Y + 0.54, Y + 2.10)
        for j in range(10):
            v = z - 3.6 + j * 0.8
            b.frame.block(rect(u, v, 0.063, 0.057), Y + 0.5, Y + 2.13, "metal_painted", SAGE)
            b.frame.beam((u, v, Y + 2.10), (x, v, Y + 2.87), 0.065, 0.06, "metal_painted", SAGE)
            if j == 9:
                continue
            uv = [(0, 0), (1, 0), (1, 1), (0, 1)]
            if rng.random() > 0.23:
                q = ((u, v, Y + 0.52), (u, v, Y + 2.10), (u, v + 0.8, Y + 2.10), (u, v + 0.8, Y + 0.52))
                b.trim.panel(q, (sign, 0, 0), "car_glass", MORTAR, uv)
            if rng.random() > 0.35:
                q = ((u, v, Y + 2.10), (x, v, Y + 2.87), (x, v + 0.8, Y + 2.87), (u, v + 0.8, Y + 2.10))
                b.trim.panel(q, (0, 0, 1), "car_glass", BONE, uv)
        b.frame.block(rect(u, z, 0.08, 7.27), Y + 2.08, Y + 2.17, "metal_painted", RUST)
        _bed(b, copies, x + sign * 0.95, z, 6.38, 2)
    b.frame.block(rect(x, z, 0.12, 7.32), Y + 2.81, Y + 2.94, "metal_painted", BONE)
    b.solid.block(rect(x, z, 3.36, 7.25), Y + 2.39, Y + 2.62)


def _plots(copies):
    b = Block("allotments", -65, -38)
    for i in range(8):
        a = -91.07 + i * 7.07
        x = a + 3.46
        fence(b, (a, -31.08), (x - 0.89, -31.08), Y, 1.21, SAGE)
        fence(b, (x + 0.85, -31.08), (a + 7.01, -31.08), Y, 1.21, RUST)
        if i in (0, 2, 3, 6):
            fence(b, (a, -31.08), (a, -39.08), Y, 1.36, IRON)
        if i == 1:
            _glasshouse(b, copies, x, -37.57)
            continue
        if i == 5:
            b.wall((a + 1, -42.31, a + 5.34, -38.71), Y - 0.12, Y + 2.46, "siding", SAGE, True)
            _truss(b, (a + 1, -42.31, a + 5.34, -38.71), Y + 2.45, 1.10, RUST)
            b.frame.block(rect(a + 2.9, -38.66, 1.19, 0.12), Y, Y + 2.09, "door", SLATE, rot=True)
            b.trim.beam((a + 2.32, -38.58, Y + 0.09), (a + 3.48, -38.58, Y + 1.83),
                        0.064, 0.12, "wood_weathered", TIMBER)
            pump(b, a + 4.8, -35.44, Y)
            _supply(b, copies, a + 1.62, -38.28, Y, "drum")
            _supply(b, copies, a + 1.21, -37.73, Y, "drum")
            continue
        for j in (-1, 1):
            u = x + j * 1.57
            _bed(b, copies, u, -35.11 + j * 0.56, 4.78, (i + j) % 3)
            _bed(b, copies, u, -40.54, 2.97, i % 3)
            if (i + j) % 3 == 0:
                _trellis(b, u, -35.11 + j * 0.56)
        _supply(b, copies, a + 0.69, -41.94, Y, "slats" if i % 2 else "drum")
    for x in (-46.94, -44.37):
        b.frame.block(rect(x, -31.04, 0.093, 0.092), Y, Y + 2.55, "wood_weathered", TIMBER)
        b.solid.block(rect(x, -31.04, 0.11, 0.13), Y, Y + 2.49)
    Front((-45.66, -31.04), (0, 1)).board(b.frame, "plots", 0, 0.10, 2.91, Y + 1.65, 0.76)
    b.finish()


def build(copies, houses):
    _homes(copies, houses)
    _plots(copies)
