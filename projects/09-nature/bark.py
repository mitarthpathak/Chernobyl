"""Draw birch bark: game/assets/nature/birch_bark.png and birch_bark_nor.png (tile both ways).

    python3 projects/09-nature/bark.py               # needs numpy and Pillow

Chalk white paper with a pink-grey cast, thin dark breathing slits running
round the stem, black scars, and here and there a strip that has peeled.
"""

import random
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

OUT = Path(__file__).resolve().parents[2] / "game/assets/nature"
W, H = 512, 1024


def noise(rng, w, h, cells_x, cells_y):
    g = rng.random((cells_y, cells_x)).astype(np.float32)
    g = np.tile(g, (3, 3))
    im = Image.fromarray((g * 255).astype(np.uint8)).resize((w * 3, h * 3), Image.BICUBIC)
    return np.asarray(im, np.float32)[h:2 * h, w:2 * w] / 255


def main():
    r = random.Random(7)
    rng = np.random.default_rng(7)
    k = 2
    ink = Image.new("L", (W * k, H * k))
    d = ImageDraw.Draw(ink)

    def mark(x, y, w, h, tone):
        for dx in (-W * k, 0, W * k):
            for dy in (-H * k, 0, H * k):
                n = 14
                top = [(x + dx + w * (i / n - 0.5), y + dy - h * 0.5 * (1 - (2 * i / n - 1) ** 2) * r.uniform(0.6, 1.1)) for i in range(n + 1)]
                low = [(x + dx + w * (0.5 - i / n), y + dy + h * 0.5 * (1 - (2 * i / n - 1) ** 2) * r.uniform(0.6, 1.1)) for i in range(n + 1)]
                d.polygon(top + low, fill=tone)
    for _ in range(230):
        mark(r.uniform(0, W * k), r.uniform(0, H * k), r.uniform(18, 110), r.uniform(3, 7), r.randint(70, 170))
    for _ in range(34):
        mark(r.uniform(0, W * k), r.uniform(0, H * k), r.uniform(120, 420), r.uniform(4, 10), r.randint(130, 210))
    for _ in range(11):
        x, y = r.uniform(0, W * k), r.uniform(0, H * k)
        mark(x, y, r.uniform(120, 260), r.uniform(40, 110), 250)
        for j in range(5):
            mark(x + r.uniform(-90, 90), y + r.uniform(-60, 60), r.uniform(60, 200), r.uniform(6, 20), 235)
    ink = np.asarray(ink.filter(ImageFilter.GaussianBlur(1.2)).resize((W, H), Image.LANCZOS), np.float32) / 255
    rough = noise(rng, W, H, 90, 60)
    ink = np.clip(ink * (0.6 + 0.8 * rough), 0, 1)
    broad = noise(rng, W, H, 5, 9) * 0.6 + noise(rng, W, H, 13, 31) * 0.4
    fine = noise(rng, W, H, 60, 300)
    white = np.stack([0.80 + 0.07 * broad, 0.77 + 0.07 * broad, 0.72 + 0.09 * broad], -1) * (0.90 + 0.12 * fine[..., None])
    peel = np.clip((noise(rng, W, H, 4, 26) - 0.70) * 9, 0, 1)[..., None]
    white = white * (1 - peel) + np.array([0.70, 0.52, 0.40]) * (0.85 + 0.2 * fine[..., None]) * peel
    out = white * (1 - ink[..., None]) + np.array([0.085, 0.07, 0.062]) * ink[..., None]
    Image.fromarray((np.clip(out, 0, 1) * 255).astype(np.uint8)).save(OUT / "birch_bark.png", optimize=True)
    height = 0.6 * (1 - ink) + 0.25 * fine + 0.35 * peel[..., 0]
    gx = np.roll(height, -1, 1) - np.roll(height, 1, 1)
    gy = np.roll(height, -1, 0) - np.roll(height, 1, 0)
    n = np.stack([-gx * 1.6, gy * 1.6, np.ones_like(gx)], -1)
    n /= np.linalg.norm(n, axis=-1, keepdims=True)
    Image.fromarray(((n * 0.5 + 0.5) * 255 + 0.5).astype(np.uint8)).save(OUT / "birch_bark_nor.png", optimize=True)


main()
