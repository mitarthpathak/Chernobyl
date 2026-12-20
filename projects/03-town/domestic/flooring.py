"""Original loom patterns and four-by-four tiles of late-century sheet flooring."""

from math import pi, sin
from random import Random

import numpy as np
from PIL import Image, ImageDraw

NAVY = "#243844"
BLUE = "#507178"
PARCHMENT = "#c5ad82"
PINE = "#435647"
MOSS = "#777548"
EARTH = "#704a3c"
GOLD = "#b68650"
CLAY = "#a25d40"
LACQUER = "#7b3e36"


def rug(floral, finish, star):
    """Keep the flowers and stars on a regular knot grid, even along the border."""
    width, height = 512, 736
    carpet = Image.new("RGB", (width, height), EARTH if floral else NAVY)
    pen = ImageDraw.Draw(carpet)
    palette = (EARTH, PARCHMENT, PINE, MOSS, PARCHMENT) if floral else (
        NAVY, GOLD, LACQUER, BLUE, NAVY
    )
    for margin, color in zip((5, 9, 14, 48, 53), palette):
        pen.rectangle((margin, margin, width - margin - 1, height - margin - 1), color)
    for _ in range(4):
        pen = ImageDraw.Draw(carpet)
        for x in range(32, carpet.width - 31, 32):
            star(pen, x, 31, 13, PARCHMENT, CLAY if floral else BLUE, 6 if floral else 8)
            pen.polygon([(x + 9, 31), (x + 16, 25), (x + 23, 31), (x + 16, 37)], GOLD)
        carpet = carpet.transpose(Image.Transpose.ROTATE_90)

    pen = ImageDraw.Draw(carpet)
    if floral:
        # A meandering branch, in alternating columns, on a pale worn field.
        for col in range(5):
            cx = 96 + col * 80
            offset = 0 if col % 2 == 0 else 44
            curve = [(cx + 13 * sin((y + offset) * pi / 44), y) for y in range(54, height - 54)]
            pen.line(curve, MOSS, 3)
            for y in range(84 + offset, height - 77, 88):
                for side in (-1, 1):
                    pen.polygon([(cx, y + 24), (cx + side * 24, y + 25),
                                 (cx + side * 32, y + 10), (cx + side * 13, y + 13)], PINE)
                    pen.line([(cx, y + 24), (cx + side * 27, y + 15)], MOSS, 2)
                for radius, color in ((22, EARTH), (19, CLAY), (12, LACQUER), (7, GOLD)):
                    star(pen, cx - 5, y, radius, color, PARCHMENT, 7)
    else:
        # A stepped rhombus repeat, inset with two rows of small hooks.
        for row in range(5):
            y = 124 + row * 122
            for col in range(3):
                x = 128 + 128 * col
                for radius, color in ((60, BLUE), (49, GOLD), (43, NAVY), (31, LACQUER)):
                    for dy in range(-radius, radius, 4):
                        reach = (radius - abs(dy)) // 5 * 5
                        pen.rectangle((x - reach, y + dy, x + reach, y + dy + 3), color)
                star(pen, x, y, 23, PARCHMENT, NAVY, 8)
                for side in (-1, 1):
                    for turn in (-1, 1):
                        u, v = x + side * 48, y + turn * 45
                        pen.line([(u - side * 17, v), (u, v), (u, v - turn * 17)], CLAY, 4)
    return finish(carpet, True)


def field(size, frequency, rng):
    """Periodic bilinear noise so the print, wear and relief wrap together."""
    axis = np.arange(size) * frequency / size
    lo = axis.astype(int)
    hi = (lo + 1) % frequency
    t = axis - lo
    t = t * t * (3 - 2 * t)
    samples = rng.standard_normal((frequency, frequency))
    rows = samples[:, lo] * (1 - t) + samples[:, hi] * t
    return (rows[lo].T * (1 - t) + rows[hi].T * t).T


def sheet():
    """Two colourways sharing a pressed groove, scuffs and a dull finish."""
    size = 512
    rng = np.random.default_rng(7844)
    y, x = np.mgrid[:size, :size]
    u, v = ((x + 0.5) % 128) - 64, ((y + 0.5) % 128) - 64
    edge = 64 - np.maximum(np.abs(u), np.abs(v))
    inset = np.exp(-0.44 * edge ** 2)
    grain = field(size, 4, rng) * 0.5 + field(size, 17, rng) * 0.32
    fleck = field(size, 161, rng)
    pores = field(size, 301, rng)
    scuffs = Image.new("L", (size, size))
    lines = ImageDraw.Draw(scuffs)
    marks = Random(23)
    for _ in range(110):
        a, b = marks.randrange(size), marks.randrange(size)
        dx, dy = marks.randint(-35, 32), marks.randint(-13, 13)
        for ox in (-size, 0, size):
            for oy in (-size, 0, size):
                lines.line((a + ox, b + oy, a + ox + dx, b + oy + dy), marks.randrange(20, 64))
    scratch = np.asarray(scuffs) / 255.0
    fade = np.clip(0.34 + grain * 0.2 + pores * 0.04 + scratch, 0.03, 0.82)
    colour = grain * 10.0 + fleck * 4.0 + pores * 4.0 - inset * 43 + scratch * 110
    height = 0.089 * grain + 0.024 * fleck + 0.022 * pores - 0.52 * inset - 0.37 * scratch
    nx = np.roll(height, 1, axis=1) - np.roll(height, -1, axis=1)
    ny = np.roll(height, -1, axis=0) - np.roll(height, 1, axis=0)
    normal = np.stack((nx, ny, np.ones_like(nx)), axis=-1)
    normal /= np.linalg.norm(normal, axis=-1, keepdims=True)
    rough = 144 + fade * 63 + inset * 43 + pores * 4 + 75 * scratch
    yield "sheet_normal", Image.fromarray(np.rint((normal + 1) * 127.5).astype("uint8"))
    yield "sheet_rough", Image.fromarray(np.clip(rough, 0, 255).astype("uint8"))

    # Octagonal tile with printed rosettes and a second, much plainer marbled roll.
    radius = np.maximum(np.abs(u), np.abs(v)) + 0.414 * np.minimum(np.abs(u), np.abs(v))
    printwork = np.empty((size, size, 3))
    printwork[:] = (186, 169, 137)
    printwork[radius > 65] = (86, 113, 105)
    printwork[(radius < 62) & (radius > 59)] = (98, 81, 55)
    printwork[radius > 78] = (143, 81, 59)
    angle = np.arctan2(v, u)
    petal = np.hypot(u, v) < 17 + np.cos(8 * angle) * 7
    printwork[petal] = (58, 93, 92)
    printwork[radius < 8] = (176, 115, 74)
    printwork[radius < 5] = (208, 178, 122)
    veins = 11 * np.sin(0.49 * (u + v) + 4.0 * grain + 0.8 * fleck)
    plain = np.array([117, 119, 95]) + (veins + (fleck > 1.26) * 36)[:, :, None]
    for name, base in (("rosette", printwork), ("marble", plain)):
        data = base * (1 - fade[:, :, None]) + np.array([152, 139, 112]) * fade[:, :, None]
        yield name, Image.fromarray(np.clip(data + colour[:, :, None], 22, 222).astype("uint8"))
