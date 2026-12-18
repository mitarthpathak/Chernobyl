"""Service garages, repair shop, timber store and freight handling equipment."""

import math
import random

from .. import yards
from ..core import light, mul
from .kit import (
    APRON, BONE, BRICK, IRON, MORTAR, OCHRE, OXIDE, PAVING, RUST, SAGE, SLATE, SOIL, TIMBER,
    Block, Front, Parts, fence, point, rect,
)
from .market import _apple_box

SHUTTERS = (SAGE, SLATE, RUST, IRON, OXIDE)


def _shutter(b, s, u, width, y, height, tint, split=False):
    """Closed corrugated rollup. Keep the folds on the vertical guides."""
    b.frame.block(s.bounds(u, 0.032, width, 0.10), y, y + height, "roof_tin", tint, rot=True)
    for sign in (-1, 1):
        v = u + sign * width / 2
        b.frame.block(s.bounds(v, 0.10, 0.16, 0.16), y, y + height, "metal_rust", IRON)
        if split:
            b.trim.beam(s.p(v, 0.16, y + 0.22), s.p(u, 0.16, y + height - 0.07),
                        0.068, 0.078, "metal_painted", tint)
    if split:
        b.frame.block(s.bounds(u, 0.133, 0.12, 0.12), y, y + height, "metal_painted", tint)
    else:
        for i in range(1, round(height / 0.32)):
            b.trim.block(s.bounds(u, 0.098, width - 0.12, 0.04),
                         y + i * 0.32, y + i * 0.32 + 0.026, "metal_rust", IRON)
    for h in (0.03, height - 0.18):
        b.frame.block(s.bounds(u, 0.125, width - 0.08, 0.091), y + h, y + h + 0.13, "metal_rust", RUST)
    for v in (u - 0.29, u + 0.29):
        b.trim.rod(s.p(v, 0.09, y + 0.72), s.p(v, 0.23, y + 0.72), 0.026, "metal_rust", RUST)
    b.trim.rod(s.p(u - 0.33, 0.22, y + 0.72), s.p(u + 0.33, 0.22, y + 0.72),
               0.036, "metal_painted", BONE)
    b.trim.block(s.bounds(u, 0.15, 0.19, 0.12), y + 0.45, y + 0.64, "metal_rust", OCHRE)


def _supply(b, copies, x, z, y, kind="drum", angle=0):
    if kind == "drum":
        copies.put("drum", yards._drum, (x, z, y), angle)
        b.solid.rod((x, z, y), (x, z, y + 0.89), 0.294, "concrete", sides=10)
    elif kind == "tyres":
        copies.put("tyres", lambda: yards._tyres(4, 70), (x, z, y), angle)
        b.solid.rod((x, z, y), (x, z, y + 0.76), 0.34, "concrete", sides=10)
    elif kind == "timber":
        copies.put("cord", lambda: yards._woodpile(49), (x, z, y), angle)
        b.solid.obox(point(x, z, y + 0.42), (0.57, 1.76, 0.87), angle, "concrete")
    elif kind == "slats":
        copies.put("slats", _apple_box, (x, z, y), angle)
        b.solid.obox(point(x, z, y + 0.17), (0.72, 0.5, 0.34), angle, "concrete")


def _garage_inside(b, copies, x, z):
    y = PAVING
    # Open bay. A genuine lintel and a ceiling tall enough for a shoulder camera.
    b.wall(rect(x, z + 5.86, 3.9, 0.28), y - 0.11, y + 3.14, "brick_mill", BRICK)
    b.wall(rect(x, z + 0.11, 3.9, 0.32), y + 2.64, y + 3.12, "brick_mill", BRICK)
    b.frame.rod((x - 1.74, z + 0.38, y + 2.76), (x + 1.74, z + 0.38, y + 2.76),
                0.226, "roof_tin", SAGE, 12)
    for side in (-1, 1):
        a = x + side * 1.75
        b.trim.block(rect(a, z + 0.29, 0.14, 0.13), y, y + 2.82, "metal_rust", RUST)
        b.wall(rect(x + side * 1.92, z + 3.06, 0.27, 5.82), y - 0.11, y + 3.12, "brick", BRICK)
        for h in (0.45, 0.96, 1.46, 1.96):
            b.trim.block(rect(a, z + 0.23, 0.158, 0.06), y + h, y + h + 0.26, "metal_painted", OCHRE)
    # Larch worktop, drawers, pegboard, tools, cans, and a clamp.
    b.wall(rect(x + 0.37, z + 5.32, 2.58, 0.78), y, y + 0.85, "metal_painted", (0.29, 0.31, 0.29))
    b.frame.block(rect(x + 0.37, z + 5.32, 2.70, 0.93), y + 0.85, y + 0.96, "wood_weathered", TIMBER)
    for j in range(3):
        for i in range(3):
            u = x - 0.46 + j * 0.83
            h = y + 0.08 + i * 0.25
            b.trim.block(rect(u, z + 4.923, 0.77, 0.044), h, h + 0.22, "metal_painted", SAGE)
            b.near.block(rect(u, z + 4.864, 0.26, 0.081), h + 0.13, h + 0.18, "metal_rust", RUST)
    b.frame.block(rect(x, z + 5.63, 2.88, 0.10), y + 1.01, y + 2.51, "plywood", TIMBER)
    for i in range(9):
        u = x - 1.11 + i * 0.205
        h = y + 1.41 + 0.075 * math.sin(i * 0.8)
        b.near.rod((u, z + 5.53, h), (u, z + 5.53, h + 0.53 - 0.02 * i),
                   0.025, "metal_rust", IRON, 6, 0.021)
        for side in (-1, 1):
            b.near.rod((u, z + 5.53, h), (u + 0.05 * side, z + 5.53, h - 0.08),
                       0.028, "metal_rust", IRON)
    for i in range(3):
        h = y + 0.96
        u = x + 0.66 + 0.32 * i
        b.trim.rod((u, z + 5.27, h), (u, z + 5.27, h + 0.31), 0.108, "metal_rust", OCHRE)
        b.near.rod((u, z + 5.27, h + 0.25), (u, z + 5.27, h + 0.315), 0.117, "metal_painted", IRON)
    for h, w in ((0.0, 0.41), (0.076, 0.24), (0.15, 0.47)):
        b.trim.block(rect(x - 0.31, z + 5.12, w, 0.21), y + 0.96 + h,
                     y + 1.05 + h, "metal_painted", OXIDE)
    b.near.rod((x - 0.6, z + 5.12, y + 1.07), (x - 0.6, z + 5.12, y + 1.39),
               0.023, "metal_rust", RUST)
    b.frame.block(rect(x, z + 2.77, 1.54, 0.27), y + 2.91, y + 3.07, "metal_rust", BONE)
    b.trim.rod((x - 0.7, z + 2.77, y + 2.91), (x + 0.7, z + 2.77, y + 2.91),
               0.049, "tube_on", BONE)
    # A narrow downward cone falls short of both walls, even without shadows.
    light("street_workbench", point(x, z + 2.77, y + 2.81), "spot", 104.0, (0.69, 0.88, 0.77),
          spot_size=math.radians(66), spot_blend=0.5)
    for dx, dz, prop in ((-1.32, 4.25, "drum"), (-1.31, 3.58, "drum"), (1.32, 2.91, "tyres")):
        _supply(b, copies, x + dx, z + dz, y, prop)
    b.near.stain(x, z + 2.01, y + 0.012, 2.27, 3.32, 0.14, "decal_oil")


def garage(copies):
    rng = random.Random(312)
    b = Block("garage_court", -71, 52, PAVING)
    for run, count, start, z, floor, height in (
            (0, 6, -78.96, 48.92, PAVING, 3.1), (1, 3, -91.03, 50.31, SOIL, 2.82)):
        f = Front((0, z), (0, -1))
        for i in range(count):
            x = start + 1.92 + 3.84 * i
            tint = SHUTTERS[(i + run * 3) % 5]
            if run == 0 and i == 4:
                _garage_inside(b, copies, x, z)
            else:
                b.wall(rect(x, z + 3.02, 3.84, 6.0), floor - 0.14, floor + height,
                       "brick_mill", BRICK, True)
                _shutter(b, f, -x, 3.03, floor, height - 0.49, tint, run == 1 or i == 2)
            b.wall(rect(x - 1.92, z + 0.04, 0.42, 0.53), floor - 0.12, floor + height, "brick", MORTAR)
            b.frame.block(rect(x, z + 2.92, 3.84, 6.46), floor + height, floor + height + 0.17,
                          "roof_tin", mul(RUST, rng.uniform(0.7, 1.05)))
            if not run and i == 4:
                b.solid.block(rect(x, z + 3.0, 3.84, 6.38), floor + height, floor + height + 0.17)
            b.frame.block(rect(x, z - 0.28, 3.84, 0.16), floor + height - 0.15, floor + height + 0.09,
                          "metal_painted", SLATE)
            b.trim.block(rect(x, z - 0.06, 0.46, 0.19), floor + height - 0.40,
                         floor + height - 0.21, "metal_rust", OCHRE)
            b.trim.rod((x, z - 0.12, floor + height - 0.31), (x, z - 0.29, floor + height - 0.31),
                       0.10, "lamp_clear", MORTAR, sides=8)
            if run == 0:
                b.near.stain(x, z - 1.39, floor + 0.010, 3.14, 2.7, 0.018,
                             "decal_oil" if i % 3 else "decal_tyre")
        b.frame.block(rect(start + 3.84 * count, z + 0.04, 0.31, 0.53), floor - 0.01,
                      floor + height, "brick", BRICK)
    for i in range(3):
        _supply(b, copies, -90.39 + i * 0.84, 49.45, SOIL, "tyres" if i == 2 else "drum")
    b.finish()


def _truss(b, bounds, bottom, height, paint):
    """Pitched sheets and gable infills, including an open-sided shed."""
    a, z, c, back = bounds
    x = (a + c) / 2
    for side, u in ((-1, a - 0.21), (1, c + 0.21)):
        roof = ((u, z - 0.28, bottom), (x, z - 0.28, bottom + height),
                (x, back + 0.28, bottom + height), (u, back + 0.28, bottom))
        for sign in (-1, 1):
            b.frame.panel(roof, (0, 0, sign), "roof_tin", paint if sign > 0 else IRON)
        b.frame.rod((u, z - 0.34, bottom), (u, back + 0.34, bottom), 0.116,
                    "metal_painted", RUST, sides=8)
    for sign, v in ((-1, z), (1, back)):
        b.frame.panel(((a, v, bottom - 0.05), (c, v, bottom - 0.05), (x, v, bottom + height)),
                      (0, sign, 0), "roof_tin", paint)
        b.frame.block(rect(x, v, c - a + 0.49, 0.16), bottom - 0.22, bottom, "metal_painted", IRON)
        for u in (a - 0.27, c + 0.27):
            b.frame.beam((u, v + sign * 0.28, bottom), (x, v + sign * 0.28, bottom + height),
                         0.17, 0.19, "metal_painted", SLATE)


def workshop(copies):
    b = Block("repair_shop", -86, -3)
    bounds = (-91.8, -12.06, -81.62, 6.68)
    b.wall(bounds, SOIL - 0.28, 4.18, "brick_mill", BRICK, True)
    _truss(b, bounds, 4.14, 1.91, RUST)
    # A group of four glazed service bays, looking east across Orchard Road.
    s = Front((-81.62, 0), (1, 0))
    for i, z in enumerate((-9.68, -5.39, -1.1, 3.23)):
        _shutter(b, s, -z, 3.57, SOIL, 3.56, SAGE if i != 2 else SLATE)
        for j in range(4):
            v = z - 1.16 + j * 0.77
            s.panel(b.frame, -v, 0.14, 0.62, 1.47, 0.53, "glass_dirty", (0.27, 0.27, 0.22))
            b.trim.block(s.bounds(-v, 0.15, 0.67, 0.079), 1.41, 1.47, "metal_painted", BONE)
        b.wall(s.bounds(-z - 1.99, 0.14, 0.32, 0.41), SOIL - 0.1, 3.95, "brick", MORTAR)
        for u in (-1.54, 1.54):
            b.wall(s.bounds(u - z, 0.84, 0.21, 0.21), SOIL, SOIL + 0.98, "metal_painted", OCHRE)
            b.trim.block(s.bounds(u - z, 0.84, 0.22, 0.22), SOIL + 0.67, SOIL + 0.87,
                         "metal_painted", IRON)
    for sign, z in ((1, 6.68), (-1, -12.06)):
        face = Front((-86.71, z), (0, sign))
        for u in (-2.42, 0, 2.42):
            face.panel(b.frame, u, 0.015, 2.02, 0.98, 1.84, "glass_dirty", SLATE)
            for j in range(5):
                b.trim.block(face.bounds(u - 1 + j * 0.5, 0.042, 0.056, 0.08),
                             0.94, 2.93, "metal_painted", SAGE)
            for j in range(4):
                y = 0.95 + j * 0.63
                b.trim.block(face.bounds(u, 0.08, 2.09, 0.096), y, y + 0.058, "metal_rust", RUST)
        face.board(b.frame, "repair", 0, 0.083, 5.72, 3.18, 1.42)
    for u in (-4.6, -0.6):
        b.frame.block(s.bounds(u, 0.07, 0.15, 0.20), 3.64, 5.38, "metal_rust", RUST)
    s.board(b.frame, "repair", -2.58, 0.29, 5.93, 4.34, 1.30)
    for i in range(3):
        _supply(b, copies, -82.6 - i * 0.79, 7.46, SOIL, "drum" if i == 1 else "tyres")
    for z in (-8.7, -1.62, 4.06):
        b.frame.rod((-88.2, z, 4.5), (-88.2, z, 6.93), 0.27, "metal_rust", RUST, 10)
        b.frame.rod((-88.2, z, 6.87), (-88.2, z, 7.13), 0.44, "metal_painted", BONE, 12, 0.16)
    for z in (-0.04, 2.09, 3.27):
        b.wall(rect(-92.22, z, 0.71, 0.96), SOIL, 1.58, "metal_painted", SLATE)
        b.frame.rod((-92.43, z, 1.52), (-92.43, z, 3.66), 0.101, "metal_rust", RUST)
        b.frame.rod((-92.43, z, 3.66), (-91.77, z, 3.66), 0.101, "metal_rust", RUST)
    b.finish()


def _store(copies):
    b = Block("wood_shed", -86, 29)
    a, c = -90.45, -82.47
    x = (a + c) / 2
    b.wall((a, 22.63, a + 0.18, 34.9), SOIL - 0.22, 3.1, "wood_weathered", TIMBER)
    b.wall((a, 22.66, c, 22.87), SOIL - 0.22, 3.1, "siding", SAGE)
    _truss(b, (a, 22.61, c, 34.90), 3.08, 1.76, MORTAR)
    for z in (22.82, 26.77, 30.82, 34.77):
        for sign, u in ((-1, a), (1, c)):
            b.wall(rect(u, z, 0.26, 0.26), SOIL, 3.07, "wood_weathered", BRICK)
            b.trim.beam((u, z, 2.03), (u - sign * 1.34, z, 3.01), 0.17, 0.14,
                        "wood_weathered", TIMBER)
            b.frame.beam((u, z, 3.04), (x, z, 4.80), 0.16, 0.18, "wood_weathered", TIMBER)
        b.frame.block(rect(x, z, c - a, 0.21), 2.84, 3.09, "wood_weathered", BRICK)
        b.trim.block(rect(x, z, 0.18, 0.19), 3.09, 4.82, "wood_weathered", TIMBER)
    for i in range(5):
        _supply(b, copies, a + 0.62, 24.21 + i * 2.1, SOIL, "timber")
    for i in range(3):
        _supply(b, copies, c - 1.22 - i * 1.91, 23.53, SOIL, "timber", math.pi / 2)
    for dx, dz, h in ((-86.32, 27.7, 7), (-85.19, 27.82, 4), (-83.99, 27.64, 6)):
        for i in range(h):
            for j in (-1, 1):
                b.frame.block(rect(dx + j * 0.23, dz + i % 3 * 0.054, 0.44, 3.67),
                              SOIL + i * 0.156, SOIL + i * 0.156 + 0.14,
                              "wood_weathered", mul(TIMBER, 0.72 + i * 0.055))
        b.solid.block(rect(dx, dz, 0.89, 3.73), SOIL, SOIL + h * 0.156)
    b.finish()


def _pallet():
    m = Parts()
    for x in (-0.51, 0, 0.51):
        m.block(rect(x, 0, 0.115, 0.98), 0.03, 0.11, "wood_weathered", BRICK)
    for i in range(6):
        h = -0.407 + i * 0.163
        m.block(rect(0, h, 1.23, 0.14), 0.11, 0.15, "wood_weathered", TIMBER)
        if i in (0, 2, 5):
            m.block(rect(0, h, 1.23, 0.14), 0.00, 0.03, "wood_weathered", BRICK)
    return m


def _freight(copies):
    b = Block("stores", -26, 126, APRON)
    y = APRON
    rng = random.Random(141)
    for x, z, n in ((-35.2, 123.17, 8), (-33.86, 123.13, 3), (-31.29, 123.32, 5),
                    (-15.66, 123.16, 4), (-49.33, 126.46, 5)):
        for i in range(n):
            copies.put("pallet", _pallet, (x, z, y + i * 0.15), rng.uniform(-0.083, 0.083))
        b.solid.block(rect(x, z, 1.22, 0.99), y, y + 0.15 * n)
    s = Front((0, 121.38), (0, 1))
    s.board(b.frame, "freight", -30.5, 0.35, 6.55, y + 2.44, 1.43)
    for x in (-32.8, -28.2):
        b.trim.block(rect(x, 121.53, 0.18, 0.36), y + 2.22, y + 4.02, "metal_rust", RUST)
    s = Front((-16.60, 129.29), (1, 0))
    s.board(b.trim, "rail", 0, 0.19, 2.30, y + 5.86, 0.62)
    s = Front((-19.71, 129.29), (-1, 0))
    s.board(b.trim, "rail", 0, 0.19, 2.30, y + 5.86, 0.62)
    for x, z in ((-50.85, 124.43), (-14.41, 123.73), (-37.55, 122.91)):
        for i in range(4):
            _supply(b, copies, x + i % 2 * 0.64, z + (i // 2) * 0.64, y, "drum", i * 1.23)
        b.near.stain(x, z, y + 0.014, 3.16, 3.18, 0.34, "decal_oil")
    # Bundled concrete drain pipes with hollow ends and timber chocks.
    for z in (124.92, 127.92):
        b.wall(rect(-26, z, 3.77, 0.33), y, y + 0.16, "wood_weathered", TIMBER)
    for x, h in ((-27.05, 0.68), (-26.0, 0.68), (-24.95, 0.68), (-26.53, 1.58), (-25.47, 1.58)):
        b.frame.rod((x, 124.45, y + h), (x, 128.5, y + h), 0.518,
                    "barrier_concrete", BONE, 16, caps="none")
        b.frame.rod((x, 124.63, y + h), (x, 128.32, y + h), 0.511,
                    "concrete", (0.21, 0.19, 0.17), 16)
        for z in (124.45, 128.5):
            rings = [(x + r * math.cos(i * math.tau / 16), z, y + h + r * math.sin(i * math.tau / 16))
                     for r in (0.52, 0.417) for i in range(16)]
            for i in range(16):
                j = (i + 1) % 16
                b.trim.panel((rings[i], rings[j], rings[16 + j], rings[16 + i]),
                             (0, 1 if z > 126 else -1, 0), "concrete", MORTAR)
        b.solid.rod((x, 124.45, y + h), (x, 128.5, y + h), 0.515, "concrete", sides=10)
    b.finish()


def build(copies):
    garage(copies)
    workshop(copies)
    _store(copies)
    _freight(copies)
