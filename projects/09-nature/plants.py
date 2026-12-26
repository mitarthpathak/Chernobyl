"""Draw the sheet of small plants: ferns, bracken, goldenrod, reeds, cattails.

    python3 projects/09-nature/plants.py             # needs numpy and Pillow

Writes game/assets/nature/plants.png (colour, cut out), 4 x 2 cells of 512 px,
every plant's foot in the middle of the cell's lower edge:

    bracken gone rusty (2)      wood fern, green through the winter (2)
    goldenrod gone to seed      wild aster and dry stalks      cattails      reeds

Drawn leaf by leaf at four times the size, with the helpers of foliage.py.
"""

import math
import random
import sys
from pathlib import Path

import numpy as np
from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent))
from foliage import CELL, OUT, Needles, _step, bleed, srgb     # noqa: E402

UP = (0, 0, 1)


def leaflet(nd, p, ang, length, width, col, rng):
    """A narrow pointed leaf with a pale rib."""
    n = 5
    left, right = [], []
    a, q = ang, p
    for i in range(n + 1):
        t = i / n
        w = width * math.sin(math.pi * min(1.0, 0.12 + 0.88 * t)) ** 0.8 * (1 - t * 0.25) if i < n else 0.0
        left.append(_step(q, a - math.pi / 2, w))
        right.append(_step(q, a + math.pi / 2, w))
        if i < n:
            q = _step(q, a, length / n)
            a += rng.uniform(-0.06, 0.06)
    poly = [(x * nd.k, y * nd.k) for x, y in left + right[::-1]]
    c = tuple(int(255 * float(v)) for v in srgb(np.array(col)))
    nd.d[0].polygon(poly, fill=c)
    nd.d[1].polygon(poly, fill=255)
    return q


def frond(rng, rusty):
    """A fern frond: leaflets in pairs down a stalk, each cut into teeth."""
    nd = Needles()
    p, ang = (0.5, 1.0), rng.uniform(-0.04, 0.04)
    n = 30
    pts = []
    bend = rng.uniform(-0.22, 0.22)
    for i in range(n):
        q = _step(p, ang, 0.94 / n)
        stalk = (0.16, 0.085, 0.035) if rusty else (0.10, 0.12, 0.035)
        nd.line(p, q, int(11 * (1 - i / n)) + 3, stalk, UP)
        pts.append((q, ang, (i + 1) / n))
        ang += bend / n
        p = q
    start = 0.20 if rusty else 0.10
    for q, a, t in pts:
        if t < start:
            continue
        s = (t - start) / (1 - start)
        reach = (0.34 if rusty else 0.23) * (math.sin(math.pi * (0.16 + 0.84 * s) ** 0.8) ** 0.7 + 0.02) * (1.15 - s * 0.5)
        for side in (-1, 1):
            if rusty and rng.random() < 0.10:
                continue                                  # broken off
            droop = rng.uniform(-0.10, 0.10)
            aa = a + side * (1.18 - 0.35 * s + droop)
            m = max(4, int(reach / 0.017))
            pp = q
            tone = rng.uniform(0.65, 1.15)
            for j in range(m):
                u = j / m
                nx = _step(pp, aa, reach / m)
                if rusty:
                    base = np.array((0.27, 0.115, 0.032)) * tone * rng.uniform(0.8, 1.2)
                    if rng.random() < 0.16:
                        base = np.array((0.36, 0.22, 0.07)) * tone
                else:
                    base = np.array((0.034, 0.062, 0.022)) * tone * rng.uniform(0.85, 1.2)
                size = 0.034 * (1 - u) ** 0.7 + 0.006
                for sd in (-1, 1):
                    leaflet(nd, pp, aa + sd * 1.15, size * rng.uniform(0.85, 1.1), 0.0075 * (1.1 - 0.5 * u), base, rng)
                nd.line(pp, nx, 3, base * 0.7, UP)
                pp = nx
                aa -= side * rng.uniform(0.0, 0.035)
    return nd.cell()


def goldenrod(rng):
    nd = Needles()
    for s in range(6):
        x = 0.5 + rng.uniform(-0.05, 0.05)
        ang = rng.uniform(-0.28, 0.28)
        high = rng.uniform(0.62, 0.93)
        p = (x, 1.0)
        n = 26
        for i in range(n):
            t = i / n
            q = _step(p, ang, high / n)
            nd.line(p, q, 6 if t < 0.6 else 4, (0.17, 0.10, 0.05), UP)
            if 0.10 < t < 0.72 and rng.random() < 0.85:
                sd = rng.choice((-1, 1))
                c = np.array((0.24, 0.155, 0.07)) * rng.uniform(0.6, 1.15)
                leaflet(nd, q, ang + sd * rng.uniform(1.1, 2.3), rng.uniform(0.05, 0.10), 0.006, c, rng)
            if t > 0.66:
                # arching plumes of grey-white seed
                sd = 1 if i % 2 else -1
                a2, pp = ang + sd * rng.uniform(0.6, 1.1), q
                long = 0.17 * (1 - t) / 0.34 + 0.03
                m = 9
                for j in range(m):
                    nx = _step(pp, a2, long / m)
                    nd.line(pp, nx, 3, (0.20, 0.13, 0.07), UP)
                    for k in range(7):
                        g = rng.uniform(0.75, 1.15)
                        tip = _step(nx, a2 + rng.uniform(-1.5, 1.5), rng.uniform(0.006, 0.013))
                        nd.line(nx, tip, 4, np.array((0.46, 0.40, 0.31)) * g, UP)
                    a2 += sd * 0.10
                    pp = nx
            ang += rng.uniform(-0.03, 0.03)
            p = q
    return nd.cell()


def asters(rng):
    nd = Needles()
    def twig(p, ang, long, width, depth):
        n = 8
        for i in range(n):
            q = _step(p, ang, long / n)
            nd.line(p, q, max(3, int(width * (1 - 0.5 * i / n))), (0.15, 0.095, 0.055), UP)
            if depth < 2 and i > 2 and rng.random() < 0.55:
                twig(q, ang + rng.choice((-1, 1)) * rng.uniform(0.4, 0.85), long * rng.uniform(0.35, 0.6), width * 0.6, depth + 1)
            if depth < 2 and rng.random() < 0.4:
                leaflet(nd, q, ang + rng.choice((-1, 1)) * rng.uniform(0.9, 2.2), rng.uniform(0.03, 0.06), 0.005,
                        np.array((0.20, 0.13, 0.06)) * rng.uniform(0.6, 1.2), rng)
            ang += rng.uniform(-0.09, 0.09)
            p = q
        # the flower: mostly dry stars, a few still violet
        fresh = rng.random() < 0.22
        c = np.array((0.24, 0.17, 0.36)) if fresh else np.array((0.42, 0.34, 0.24))
        for k in range(13):
            a = math.tau * k / 13 + rng.uniform(-0.1, 0.1)
            nd.line(p, _step(p, a, rng.uniform(0.011, 0.017)), 4, c * rng.uniform(0.8, 1.2), UP)
        nd.line(_step(p, 0, 0.003), _step(p, math.pi, 0.003), 12, (0.30, 0.19, 0.05), UP)
    for s in range(7):
        twig((0.5 + rng.uniform(-0.04, 0.04), 1.0), rng.uniform(-0.30, 0.30), rng.uniform(0.40, 0.62), 7, 0)
    return nd.cell()


def blades(nd, rng, count, low, high, width, colours, lean):
    for s in range(count):
        p = (0.5 + rng.gauss(0, 0.035), 1.0)
        ang = rng.gauss(0, lean)
        long = rng.uniform(low, high)
        c = np.array(rng.choice(colours)) * rng.uniform(0.7, 1.15)
        n = 14
        fold = rng.random() < 0.25
        for i in range(n):
            t = i / n
            q = _step(p, ang, long / n)
            nd.line(p, q, max(3, int(width * (1 - t ** 2.2))), c * (0.62 + 0.5 * t), (math.cos(ang) * 0.3, 0.1, 0.9))
            ang += rng.gauss(0.0, 0.02) + (math.copysign(0.05, ang) * t)
            if fold and i == int(n * 0.6):
                ang += rng.choice((-1, 1)) * rng.uniform(0.8, 1.6)
            p = q


def cattails(rng):
    nd = Needles()
    dry = [(0.34, 0.25, 0.12), (0.27, 0.19, 0.09), (0.40, 0.31, 0.17), (0.20, 0.17, 0.07)]
    blades(nd, rng, 26, 0.55, 0.92, 17, dry, 0.17)
    for s in range(5):
        p, ang = (0.5 + rng.uniform(-0.07, 0.07), 1.0), rng.uniform(-0.12, 0.12)
        long = rng.uniform(0.66, 0.84)
        for i in range(12):
            q = _step(p, ang, long / 12)
            nd.line(p, q, 7, (0.30, 0.22, 0.11), UP)
            p = q
        q = _step(p, ang, 0.115)
        nd.line(p, q, 40, (0.105, 0.052, 0.022), UP)
        for k in range(130):                              # its velvet, and where it has burst
            u = rng.random()
            m = (p[0] + (q[0] - p[0]) * u, p[1] + (q[1] - p[1]) * u)
            side = rng.uniform(-1, 1)
            e = _step(m, ang + math.pi / 2, side * 0.0095)
            nd.line(e, _step(e, ang, 0.004), 3, np.array((0.13, 0.066, 0.028)) * rng.uniform(0.7, 1.5), (side * 0.8, 0, 0.6))
        if s == 2:
            for k in range(160):
                e = _step(q, rng.uniform(0, 6.28), rng.uniform(0.0, 0.022))
                nd.line(e, _step(e, rng.uniform(0, 6.28), 0.010), 3, np.array((0.52, 0.45, 0.34)) * rng.uniform(0.8, 1.1), UP)
        nd.line(q, _step(q, ang, 0.05), 5, (0.30, 0.22, 0.11), UP)
    blades(nd, rng, 9, 0.45, 0.8, 16, dry, 0.24)
    return nd.cell()


def reeds(rng):
    nd = Needles()
    straw = [(0.42, 0.33, 0.18), (0.36, 0.27, 0.13), (0.48, 0.39, 0.23)]
    blades(nd, rng, 16, 0.45, 0.75, 11, straw, 0.25)
    for s in range(9):
        p, ang = (0.5 + rng.gauss(0, 0.05), 1.0), rng.uniform(-0.12, 0.12)
        long = rng.uniform(0.62, 0.80)
        c = np.array(rng.choice(straw)) * rng.uniform(0.75, 1.05)
        for i in range(14):
            q = _step(p, ang, long / 14)
            nd.line(p, q, 6, c, UP)
            if 2 < i < 12 and rng.random() < 0.7:
                leaflet(nd, q, ang + rng.choice((-1, 1)) * rng.uniform(0.5, 1.2), rng.uniform(0.10, 0.19), 0.0055, c * rng.uniform(0.7, 1.1), rng)
            ang += rng.uniform(-0.02, 0.02)
            p = q
        # the feathery head, all blown to one side
        for j in range(120):
            u = rng.random()
            m = _step(p, ang, 0.16 * u)
            a = ang + rng.uniform(0.15, 1.2)
            nd.line(m, _step(m, a, 0.045 * (1 - u) + 0.012), 3, np.array((0.40, 0.31, 0.24)) * rng.uniform(0.7, 1.2), UP)
    return nd.cell()


def main():
    rng = random.Random(5)
    cells = [frond(rng, True), frond(rng, True), frond(rng, False), frond(rng, False),
             goldenrod(rng), asters(rng), cattails(rng), reeds(rng)]
    out = np.zeros((CELL * 2, CELL * 4, 4), np.float32)
    for i, cell in enumerate(cells):
        def half(v):
            h = v.shape[0] // 2
            return v.reshape(h, 2, h, 2, *v.shape[2:]).mean((1, 3))
        a = half(cell.a)
        rgb = half(cell.rgb * cell.a[..., None]) / np.maximum(a, 1e-3)[..., None]
        a[:, :5] = a[:, -5:] = 0
        a[:5, :] = 0
        r, c = i // 4, i % 4
        s = (slice(r * CELL, (r + 1) * CELL), slice(c * CELL, (c + 1) * CELL))
        out[s][..., :3] = srgb(bleed(rgb, np.clip(a, 0, 1)))
        out[s][..., 3] = a
        print("plant", i, "covers %.0f%%" % (100 * (a > 0.5).mean()))
    OUT.mkdir(parents=True, exist_ok=True)
    Image.fromarray((np.clip(out, 0, 1) * 255 + 0.5).astype(np.uint8)).save(OUT / "plants.png", optimize=True)


if __name__ == "__main__":
    main()
