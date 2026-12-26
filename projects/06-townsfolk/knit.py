#!/usr/bin/env python3
"""Draw the wool and the tweed of the winter things (winter.py).

    python3 projects/06-townsfolk/knit.py

knit_*: 10 cm of a rib in thick wool, two stitches up and two stitches down,
seen as a height: every stitch is a V of two strands that lie on the row above.
tweed_*: 10 cm of herringbone. Both repeat, and both are nearly white: the dye is
in the colour of the points.
"""

from pathlib import Path

import numpy as np
from PIL import Image

HERE = Path(__file__).resolve().parent
OUT = HERE.parents[1] / "game/assets/people"
N = 512
IMPORT = """[remap]

importer="texture"
type="CompressedTexture2D"

[deps]

source_file="res://assets/people/{name}"

[params]

compress/mode=2
compress/normal_map={normal}
mipmaps/generate=true
detect_3d/compress_to=0
"""


def smooth(a, r):
    fy, fx = np.fft.fftfreq(N)[:, None], np.fft.rfftfreq(N)[None]
    return np.fft.irfft2(np.fft.rfft2(a) * np.exp(-2 * (np.pi * r) ** 2 * (fx ** 2 + fy ** 2)), (N, N))


def knit(rng, cols=20, rows=26):
    """Returns height, how much light gets there, and which stitches stand in front, all 0..1."""
    y, x = np.mgrid[0:N, 0:N] / N
    u, v = x * cols, y * rows
    height = np.zeros((N, N))
    twist = np.zeros((N, N))
    loose = rng.normal(0, 1, (rows, cols, 2, 3))
    for dr in (-2, -1, 0, 1, 2):
        for dc in (-1, 0, 1):
            for leg in (0, 1):
                c = np.floor(u) + dc
                r = np.floor(v) + dr
                ci, ri = (c % cols).astype(int), (r % rows).astype(int)
                q = loose[ri, ci, leg]
                side = 1 if leg else -1
                px = u - (c + 0.5 + side * 0.235 + q[..., 0] * 0.018)
                py = v - (r + 0.5 + q[..., 1] * 0.05)
                # leaning strands, long in the row's direction
                a = side * 0.36
                along = py * np.cos(a) * 0.77 + px * np.sin(a)
                over = -py * np.sin(a) * 0.77 + px * np.cos(a)
                d = (along / 0.80) ** 2 + (over / 0.265) ** 2
                h = np.sqrt(np.clip(1 - d, 0, 1)) * (1 - 0.16 * along) * (1 + 0.05 * q[..., 2])
                up = h > height
                height = np.where(up, h, height)
                twist = np.where(up, np.sin((along * 2.1 + over * side * 2.6) * 2 * np.pi * 1.5), twist)
    rib = 0.5 + 0.5 * np.clip(np.cos(2 * np.pi * u / 4 - np.pi / 4 * 2) * 1.8, -1, 1)
    fuzz = smooth(rng.normal(0, 1, (N, N)), 0.8)
    fuzz /= fuzz.std()
    body = height + 0.055 * twist * (height > 0.15) + 0.030 * fuzz
    total = 0.62 * body + 0.38 * rib
    open_ = np.clip(1.0 - 2.2 * (smooth(total, 5) - total), 0.25, 1.15)
    return total, open_, rib


def tweed(rng, threads=72, block=12):
    y, x = np.mgrid[0:N, 0:N] / N
    u, v = x * threads, y * threads
    turn = np.floor(u / block).astype(int) % 2 * 2 - 1
    phase = (v + turn * (u % block)) / 4.0
    over = (phase % 1.0) < 0.5
    warp = np.sqrt(np.clip(1 - ((u % 1) * 2 - 1) ** 2, 0, 1))
    weft = np.sqrt(np.clip(1 - ((v % 1) * 2 - 1) ** 2, 0, 1))
    height = np.where(over, 0.5 + 0.5 * warp, 0.35 + 0.45 * weft)
    fuzz = smooth(rng.normal(0, 1, (N, N)), 0.7)
    height += 0.06 * fuzz / fuzz.std()
    tone = np.where(over, 0.94, 0.72)
    tone = tone * (1 + 0.10 * rng.normal(0, 1, threads)[np.floor(u).astype(int)] * over + 0.10 * rng.normal(0, 1, threads)[np.floor(v).astype(int)] * ~over)
    return height, tone


def normal(height, strong):
    dx = (np.roll(height, -1, 1) - np.roll(height, 1, 1)) * strong
    dy = (np.roll(height, -1, 0) - np.roll(height, 1, 0)) * strong
    n = np.stack([-dx, dy, np.ones_like(dx)], -1)
    n /= np.linalg.norm(n, axis=-1, keepdims=True)
    return Image.fromarray(((n * 0.5 + 0.5) * 255).round().astype(np.uint8))


def save(image, name, is_normal=2):
    image.save(OUT / name, quality=92, subsampling=0)
    settings = OUT / (name + ".import")
    if not settings.exists():
        settings.write_text(IMPORT.format(name=name, normal=is_normal))
    print(name, (OUT / name).stat().st_size // 1024, "KB")


def main():
    rng = np.random.default_rng(1998)
    height, light, rib = knit(rng)
    mottle = smooth(rng.normal(0, 1, (N, N)), 9)
    hairs = smooth(rng.normal(0, 1, (N, N)), 1.1)                       # no two fibres take the dye alike
    tone = light * (0.84 + 0.05 * mottle / mottle.std() + 0.045 * hairs / hairs.std()) * (0.80 + 0.22 * np.clip(height, 0, 1)) * (0.88 + 0.12 * rib)
    tone = np.clip(tone, 0, 1)
    warm = np.stack([tone, tone * 0.992, tone * 0.978], -1)
    save(Image.fromarray((np.clip(warm, 0, 1) * 255).astype(np.uint8)), "knit_diff.jpg")
    save(normal(height, 4.6), "knit_nor.jpg", 1)
    height, tone = tweed(rng)
    flecks = np.zeros((N, N, 3))
    for hue in ((0.9, 0.35, 0.10), (0.85, 0.75, 0.35), (0.25, 0.40, 0.65)):       # bright bits of wool in the yarn
        spots = smooth((rng.random((N, N)) > 0.9991).astype(float), 1.4)
        flecks += np.clip(spots / spots.max() * 1.6, 0, 1)[..., None] * (np.array(hue) - 0.6)
    grey = np.clip(tone * 0.86, 0, 1)[..., None] * (0.72 + 0.28 * height[..., None]) + flecks * 0.5
    save(Image.fromarray((np.clip(grey, 0, 1) * 255).astype(np.uint8)), "tweed_diff.jpg")
    save(normal(height, 1.7), "tweed_nor.jpg", 1)


if __name__ == "__main__":
    main()
