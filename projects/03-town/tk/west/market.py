"""Street-facing shops, a former produce market and the cast-iron town pump."""

import math
import random

from ..core import mul
from .kit import (
    BONE, BRICK, IRON, MORTAR, OCHRE, OXIDE, PAVING as Y, RUST, SAGE, SLATE, SOIL, TIMBER,
    Block, Front, Parts, point, rect,
)
from .school import sash

GREEN = (0.23, 0.40, 0.33)
RED = (0.54, 0.28, 0.19)
BLUE = (0.26, 0.36, 0.40)
CLOTH = (0.78, 0.73, 0.55)


def _awning(b, x, z, h, w, colour):
    """Retractable canvas on folding arms. The end scallops have real profiles."""
    n = round(w / 0.385)
    for i in range(n):
        u, v = x - w / 2 + i * w / n, x - w / 2 + (i + 1) * w / n
        tint = colour if i % 2 == 0 else CLOTH
        shade = mul(tint, 0.92 + 0.06 * math.cos(i * 5.25))
        a = 1.49 + 0.012 * math.sin(i * 3.3)
        c = 1.49 + 0.012 * math.sin((i + 1) * 3.3)
        b.frame.panel(((u, z, h), (v, z, h), (v, z + c, h - 0.62), (u, z + a, h - 0.62)),
                      (0, 1, 1), "fabric", shade)
        b.frame.panel(((u, z + a, h - 0.62), (v, z + c, h - 0.62), (v, z + c, h - 0.77),
                       (v - 0.064, z + c, h - 0.84), (u + 0.064, z + a, h - 0.84), (u, z + a, h - 0.77)),
                      (0, 1, 0), "fabric", shade)
    for s in (-1, 1):
        u = x + s * (w * 0.5 - 0.06)
        for d in (0.09, 0.96):
            b.trim.rod((u, z - 0.06, h - d), (u, z + 1.47, h - 0.66),
                       0.033, "metal_rust", RUST)
        b.trim.block(rect(u, z - 0.04, 0.18, 0.25), h - 1.04, h - 0.9, "metal_painted", IRON)
    b.frame.rod((x - w / 2, z + 1.42, h - 0.66), (x + w / 2, z + 1.42, h - 0.66),
                0.038, "metal_painted", IRON)


def _storefront(b, key, x, width, z, tint):
    s = Front((x, z), (0, 1))
    a, c = x - width / 2, x + width / 2
    # Divide the run into a plate-glass display, a shallow entry and a pier.
    w = width - 2.69
    u = a + 0.46 + w / 2
    door = c - 1.37
    for edge in (a + 0.23, c - 0.23, a + w + 0.63):
        b.wall(rect(edge, z - 0.21, 0.46, 0.82), Y - 0.11, 3.53, "brick", BRICK)
        b.frame.block(rect(edge, z - 0.14, 0.55, 0.82), Y - 0.06, 0.30, "concrete", MORTAR)
        b.trim.block(rect(edge, z + 0.05, 0.56, 0.53), 2.42, 2.55, "concrete", BONE)
    b.wall(rect(u, z - 0.23, w, 0.62), Y - 0.16, 0.23, "trim", tint)
    b.solid.block(rect(u, z - 0.19, w, 0.45), 0.20, 2.64)
    b.frame.block(rect(u, z + 0.02, w + 0.09, 0.26), 0.23, 0.31, "trim", BONE)
    b.frame.block(rect(u, z - 0.19, w, 0.48), 2.39, 2.81, "trim", tint)
    s.panel(b.frame, u - x, -0.43, w, 0.27, 2.18, "interior_dark")
    if key == "shoes":
        b.frame.block(rect(u, z, w, 0.065), 0.31, 2.41, "roof_tin", SLATE)
        for i in range(12):
            h = 0.36 + 0.17 * i
            b.trim.block(rect(u, z + 0.055, w, 0.045), h, h + 0.026, "metal_rust", MORTAR)
        b.trim.rod((u - 0.34, z + 0.18, 0.51), (u + 0.34, z + 0.18, 0.51), 0.035, "metal_rust", OCHRE)
    else:
        # Empty shelves, some boxes and a few tins behind dirty plate glass.
        for i in range(3):
            h = 0.36 + i * 0.55
            b.trim.block(rect(u, z - 0.24, w, 0.29), h, h + 0.05, "wood_weathered", TIMBER)
            for j in range(int(w * 3.3)):
                if (j * 29 + i * 71) % 13 >= 6:
                    continue
                px = u - w / 2 + 0.20 + j * 0.28
                if j % 4 == 1:
                    b.near.block(rect(px, z - 0.26, 0.23, 0.17), h, h + 0.37, "plywood", OCHRE)
                elif key == "bakery":
                    b.near.rod((px, z - 0.22, h), (px, z - 0.22, h + 0.18), 0.11, "pumpkin", TIMBER)
                else:
                    b.near.rod((px, z - 0.26, h), (px, z - 0.26, h + 0.22), 0.085, "metal_painted", OXIDE)
        s.panel(b.frame, u - x, 0.00, w, 0.31, 2.08, "window_glass", MORTAR,
                [(0, 0), (1, 0), (1, 1), (0, 1)])
        n = round(w / 0.92)
        for j in range(n + 1):
            px = u - w * 0.5 + w * j / n
            b.frame.block(rect(px, z + 0.038, 0.067, 0.105), 0.30, 2.49, "trim", tint)
        b.frame.block(rect(u, z + 0.04, w, 0.12), 1.77, 1.84, "trim", BONE)
        if key == "grocer":
            s.board(b.trim, "milk", u - x - 1.42, 0.17, 1.74, 0.63, 0.58)
        else:
            for i in range(3):
                b.trim.beam((u - w / 2, z + 0.17, 0.45 + i * 0.44),
                            (u + w / 2, z + 0.17, 0.87 + i * 0.41),
                            0.07, 0.23, "wood_weathered", TIMBER)
    b.wall(rect(door, z - 0.18, 1.73, 0.61), Y - 0.15, Y + 0.12, "concrete", TIMBER)
    b.frame.block(rect(door, z - 0.40, 1.76, 0.07), Y + 0.12, 2.6, "trim", tint)
    b.frame.block(rect(door, z - 0.32, 1.13, 0.12), Y + 0.12, Y + 2.41, "door", tint, rot=True)
    b.solid.block(rect(door, z - 0.42, 1.78, 0.31), Y, 2.69)
    for du in (-0.59, 0.59):
        b.trim.block(rect(door + du, z - 0.21, 0.103, 0.24), Y, 2.44, "trim", BONE)
    s.panel(b.frame, door - x, -0.21, 0.83, 0.49, 1.35, "glass_dirty", SLATE)
    s.panel(b.trim, door - x, -0.175, 0.47, 0.98, 0.29, "sign_closed_store",
            uv=[(0, 0), (1, 0), (1, 1), (0, 1)])
    b.trim.rod((door + 0.47, z - 0.15, 0.43), (door + 0.47, z - 0.15, 0.90),
               0.026, "chrome_dull", RUST)
    for h in (0.27, 1.81):
        b.trim.block(rect(door + 0.47, z - 0.20, 0.076, 0.12), h, h + 0.18, "metal_rust", OCHRE)
    b.wall(rect(x, z - 0.16, width, 0.82), 2.53, 3.78, "trim", tint)
    b.frame.block(rect(x, z + 0.21, width + 0.04, 0.29), 3.70, 3.88, "concrete", MORTAR)
    s.board(b.frame, key, 0, 0.317, width - 0.59, 2.77, 0.87)
    if key != "shoes":
        _awning(b, x, z + 0.15, 2.69, width - 0.41, tint)
    for u in (-width * 0.27, width * 0.27):
        b.trim.rod(s.p(u, 0.31, 3.64), s.p(u, 0.94, 3.89), 0.029, "metal_painted", IRON)
        b.trim.rod(s.p(u, 0.94, 3.89), s.p(u, 0.94, 3.79), 0.066, "metal_painted", tint, 10, 0.19)
        b.trim.rod(s.p(u, 0.94, 3.79), s.p(u, 0.94, 3.70), 0.072, "lamp_clear", BONE, 8, 0.04)


def _shops():
    b = Block("market_hall", -58, -14)
    for key, x, w, front, h, paint in (
            ("bakery", -65.30, 6.14, -10.29, 4.46, RED),
            ("grocer", -57.94, 8.57, -10.12, 7.62, GREEN),
            ("shoes", -50.59, 6.08, -10.35, 4.06, BLUE)):
        a, c = x - w / 2, x + w / 2
        b.wall((a, -18.78, c, front - 0.44), SOIL - 0.2, h, "brick_mill" if key != "grocer" else "brick",
               MORTAR if key != "shoes" else BRICK, True)
        b.frame.block((a - 0.06, -18.90, c + 0.06, front - 0.05), h - 0.14, h + 0.07, "concrete", BONE)
        b.frame.block((a - 0.10, -18.98, c + 0.10, front + 0.07), h + 0.07, h + 0.17, "metal_painted", paint)
        _storefront(b, key, x, w, front, paint)
        if key == "grocer":
            b.wall((a, front - 0.46, c, front), 3.87, h - 0.14, "brick", BRICK)
            for i in range(4):
                u = i * 2.09 - 3.135
                sash(b, Front((x, front), (0, 1)), u, 4.40, 0.9 + 0.09 * i, i == 2)
                sash(b, Front((x, -18.78), (0, -1)), u, 4.40, 0.82, i == 0)
            for u in (-2.41, 2.42):
                b.frame.block(rect(x + u, -15.93, 0.83, 0.75), h, h + 1.25, "brick", BRICK)
                b.frame.block(rect(x + u, -15.93, 0.94, 0.85), h + 1.24, h + 1.42, "concrete", MORTAR)
        else:
            outside = -1 if key == "bakery" else 1
            f = Front((x + outside * w / 2, -14.76), (outside, 0))
            for i in range(3):
                sash(b, f, (i - 1) * 2.42, 0.51, 0.94, i != 0)
            b.frame.rod((x, -14, h), (x, -14, h + 0.71), 0.29, "metal_rust", RUST)
            b.trim.rod((x, -14, h + 0.70), (x, -14, h + 0.89), 0.43, "metal_painted", SLATE, 10, 0.23)
        # Suppliers' entrance and downspout along the back lane.
        b.wall(rect(x, -18.81, 2.45, 0.17), SOIL, 2.36, "roof_tin", paint)
        for u in (-1.26, 0.0, 1.26):
            b.trim.block(rect(x + u, -18.97, 0.12, 0.16), SOIL, 2.45, "metal_rust", IRON)
        b.frame.block(rect(x, -19.01, 2.83, 0.6), 2.32, 2.53, "concrete", MORTAR)
        b.frame.rod((a + 0.31, -18.9, SOIL), (a + 0.31, -18.9, h + 0.1), 0.081, "metal_rust", RUST)
    b.finish()


def _apple_box(full=False):
    m = Parts()
    for x in (-0.32, 0.32):
        for z in (-0.205, 0.205):
            m.block(rect(x, z, 0.057, 0.052), 0.01, 0.365, "wood_weathered", TIMBER)
    for j in range(3):
        for x in (-0.355, 0.355):
            m.block(rect(x, 0, 0.02, 0.49), 0.12 * j, 0.12 * j + 0.088,
                    "wood_weathered", MORTAR if j == 0 else BONE)
        for z in (-0.243, 0.243):
            m.block(rect(0, z, 0.73, 0.018), 0.12 * j, 0.12 * j + 0.088,
                    "wood_weathered", TIMBER)
    m.block(rect(0, 0, 0.70, 0.48), 0, 0.053, "wood_weathered", BRICK)
    if full:
        rng = random.Random(313)
        m.top(rect(0, 0, 0.67, 0.46), 0.20, "wood_weathered", (0.18, 0.15, 0.1))
        for i in range(5):
            for j in range(3):
                x = -0.24 + i * 0.12 + rng.uniform(-0.013, 0.013)
                z = -0.12 + j * 0.12 + rng.uniform(-0.013, 0.013)
                h = rng.uniform(0.24, 0.29)
                c = rng.choice([OXIDE, OCHRE, (0.5, 0.53, 0.16)])
                m.rod((x, z, 0.19), (x, z, h), 0.041, "pumpkin", c, 6, 0.066)
                m.rod((x, z, h), (x, z, h + 0.05), 0.066, "pumpkin", c, 6, 0.026)
    return m


def _stand(b, copies, x, z, seed):
    rng = random.Random(1950 + seed)
    colour = (GREEN, RED, BLUE, OCHRE)[seed]
    b.wall(rect(x, z, 3.62, 0.94), Y, Y + 0.82, "porch_deck", mul(colour, 0.78))
    b.frame.block(rect(x, z, 3.78, 1.11), Y + 0.82, Y + 0.91, "plywood", TIMBER)
    for sign in (-1, 1):
        u = x + sign * 1.76
        for dz in (-0.46, 0.46):
            b.frame.block(rect(u, z + dz, 0.10, 0.11), Y, Y + 2.51, "wood_weathered", TIMBER)
            b.trim.beam((u, z + dz, Y + 1.89), (x + sign * 1.21, z + dz, Y + 2.44),
                        0.07, 0.075, "wood_weathered", MORTAR)
        for d in (-1, 1):
            b.frame.beam((u, z + d * 0.99, Y + 2.31), (u, z, Y + 2.82), 0.095, 0.09,
                         "wood_weathered", TIMBER)
    for d, h in ((0, 2.82), (-0.91, 2.32), (0.91, 2.32)):
        b.frame.block(rect(x, z + d, 4.36, 0.08), Y + h - 0.064, Y + h + 0.018, "wood_weathered", TIMBER)
    # One frame has lost its cover. On the others the corner ribbons have torn.
    if seed != 2:
        for j in range(10):
            u = x - 2.13 + j * 0.426
            c = (colour if j % 2 == 0 else CLOTH) if seed == 0 else colour
            for d in (-1, 1):
                for a, elevation, depth in ((0, 2.86, 0.46), (0.46, 2.55, 0.53)):
                    if seed == 3 and j <= 1 and a > 0.1:
                        continue
                    b.frame.panel(((u, z + d * a, Y + elevation),
                                   (u + 0.426, z + d * a, Y + elevation),
                                   (u + 0.426, z + d * (a + depth), Y + elevation - (0.31 if a == 0 else 0.20)),
                                   (u, z + d * (a + depth), Y + elevation - (0.31 if a == 0 else 0.20))),
                                  (0, d, 1), "fabric", mul(c, rng.uniform(0.89, 1.0)))
                if j > 1 or seed != 3:
                    zz = z + d * 0.99
                    b.frame.panel(((u, zz, Y + 2.35), (u + 0.426, zz, Y + 2.35),
                                   (u + 0.426, zz, Y + 2.14), (u, zz, Y + 2.14)),
                                  (0, d, 0), "fabric", c)
        b.solid.block(rect(x, z, 4.21, 1.96), Y + 2.22, Y + 2.48)
    # Centre of the square is kept clear even when the covers go past the counter.
    for j in range(4):
        if j == (seed + 2) % 4 or (seed == 2 and j != 3):
            continue
        px = x - 1.19 + 0.79 * j
        filled = seed == 0 and j == 0
        copies.put("apples" if filled else "slats", lambda: _apple_box(filled),
                   (px, z + rng.uniform(-0.09, 0.09), Y + 0.91), rng.uniform(-0.14, 0.14))
        b.solid.block(rect(px, z, 0.71, 0.5), Y + 0.91, Y + 1.26)
    if seed == 0:
        s = Front((x, z), (0, 1))
        s.board(b.trim, "fruit", -0.47, 0.56, 1.57, Y + 0.31, 0.40)
    for j in (0, 1):
        b.trim.block(rect(x, z + (0.475 if j else -0.475), 3.61, 0.07),
                     Y + 0.06, Y + 0.18, "wood_weathered", TIMBER)
    b.near.stain(x, z + 0.4, Y + 0.012, 4.2, 2.64, 0.02, "decal_grime", IRON)


def _park_seat():
    m = Parts()
    for x in (-0.76, 0.76):
        for z in (-0.21, 0.21):
            m.beam((x, z, 0), (x, z * 0.72, 0.45), 0.062, 0.061, "metal_painted", IRON)
            m.block(rect(x, z, 0.14, 0.11), 0, 0.029, "metal_rust", SAGE)
        m.beam((x, -0.16, 0.4), (x, -0.29, 0.90), 0.048, 0.047, "metal_painted", IRON)
        m.block(rect(x, 0, 0.085, 0.57), 0.38, 0.43, "metal_rust", SAGE)
        m.rod((x, -0.20, 0.65), (x, 0.19, 0.65), 0.028, "metal_painted", IRON)
        m.rod((x, 0.19, 0.42), (x, 0.19, 0.65), 0.028, "metal_painted", IRON)
    for i in range(4):
        m.block(rect(0, (i - 1.5) * 0.126, 2.08, 0.113), 0.426, 0.48,
                "wood_weathered", mul(TIMBER, 0.68 + i * 0.08))
    for i in range(3):
        m.block(rect(0, -0.15 - 0.034 * i, 2.08, 0.042), 0.55 + 0.13 * i, 0.66 + 0.13 * i,
                "wood_weathered", mul(GREEN if i == 0 else TIMBER, 0.62 + i * 0.09))
    return m


def seat(b, copies, x, z, y, rot):
    copies.put("park_seat", _park_seat, (x, z, y), rot)
    b.solid.obox(point(x, z, y + 0.24), (2.05, 0.5, 0.48), rot, "concrete")
    b.solid.obox(point(x, z, y + 0.68) + point(-0.22 * math.sin(rot), -0.22 * math.cos(rot), 0),
                 (2.05, 0.12, 0.40), rot, "concrete")


def pump(b, x, z, y):
    """Hand pump, heavy flared base and a small runoff grate."""
    for lo, hi, r, end in ((0, 0.11, 0.25, 0.24), (0.11, 0.29, 0.2, 0.135), (0.28, 1.27, 0.125, 0.119),
                           (0.42, 0.48, 0.158, 0.158), (0.89, 1.11, 0.14, 0.14), (1.25, 1.38, 0.16, 0.028)):
        b.frame.rod((x, z, y + lo), (x, z, y + hi), r, "metal_painted", SAGE, 10, end)
    b.solid.rod((x, z, y), (x, z, y + 1.37), 0.21, "concrete", sides=8, tip=0.13)
    for a, c in (((0, 1.28), (-0.21, 1.52)), ((-0.21, 1.52), (-0.75, 1.21)),
                 ((-0.75, 1.21), (-0.86, 1.04)), ((0, 1.01), (0.46, 0.91)),
                 ((0.46, 0.91), (0.47, 0.79))):
        b.frame.rod((x + a[0], z, y + a[1]), (x + c[0], z, y + c[1]), 0.036 if a[0] < 0 else 0.057,
                    "metal_rust", RUST)
    b.frame.block(rect(x + 0.48, z, 0.44, 0.33), y, y + 0.04, "manhole", IRON)
    for i in range(6):
        b.near.block(rect(x + 0.32 + i * 0.064, z, 0.035, 0.28), y + 0.039, y + 0.055,
                     "metal_rust", MORTAR)
    b.near.stain(x + 0.4, z, y + 0.016, 2.74, 1.35, 0.24, "decal_grime", SAGE)


def _square(copies):
    b = Block("market_square", -58, -1)
    # Expansion seams and the two pale brick courses follow the crosswalk.
    for i in range(6):
        x = -69 + 4.55 * i
        b.trim.top(rect(x, -0.64, 0.019, 18.42), Y + 0.005, "road_patch", IRON)
    for z in (-7.5, -4, -0.5, 3, 6.5):
        b.trim.top(rect(-57.75, z, 25.39, 0.018), Y + 0.004, "road_patch", IRON)
    for x in (-60.55, -55.45):
        b.frame.top(rect(x, -0.61, 0.44, 18.40), Y + 0.008, "brick", TIMBER)
    for seed, (x, z) in enumerate(((-64.0, -4.64), (-52.18, -3.51), (-64.51, 1.25), (-52, 1.78))):
        _stand(b, copies, x, z, seed)
    for x, z, angle in ((-68.6, 2.18, math.pi / 2), (-47.61, -3.78, -math.pi / 2),
                        (-61.74, 6.51, 0), (-54.19, 6.51, 0)):
        seat(b, copies, x, z, Y, angle)
    pump(b, -65.41, 5.76, Y)
    for x in (-69.04, -46.48):
        for z in (-6.06, 5.94):
            b.wall(rect(x, z, 1.89, 1.89), Y, Y + 0.36, "brick", MORTAR)
            b.frame.block(rect(x, z, 2.08, 2.08), Y + 0.32, Y + 0.47, "barrier_concrete", BONE)
            b.frame.top(rect(x, z, 1.68, 1.68), Y + 0.48, "lawn_leafy", IRON)
    for i in range(18):
        x = -69.13 + i * 1.35
        if i in (2, 3, 7, 8, 9, 10, 11, 15, 16):
            continue
        b.frame.rod((x, 8.12, Y), (x, 8.12, Y + 0.68), 0.095, "metal_painted", GREEN, 8, 0.079)
        b.trim.rod((x, 8.12, Y + 0.66), (x, 8.12, Y + 0.77), 0.103, "metal_rust", OCHRE, 8, 0.042)
        b.solid.rod((x, 8.12, Y), (x, 8.12, Y + 0.76), 0.101, "concrete")
    b.finish()


def build(copies):
    _shops()
    _square(copies)
