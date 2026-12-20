"""Generate original woven and printed designs. Run with Pillow and NumPy."""
from math import cos, sin, tau
from pathlib import Path
from random import Random

import numpy as np
from PIL import Image, ImageDraw

OUT = Path(__file__).resolve().parents[3] / "game/assets/town/domestic"
INK = "#28282a"
MOSS = "#506456"
OCHRE = "#bc8750"
RUST = "#943f2c"
RED = "#682420"
INDIGO = "#26373b"
BONE = "#d2b27e"
ROSE = "#9c6254"
CLAY = "#8d4834"


def finish(img, weave=False):
    rng = np.random.default_rng(769)
    w, h = img.size
    yy, xx = np.mgrid[:h, :w]
    data = np.array(img, dtype=float)
    noise = rng.normal(0., 6., size=xx.shape)
    for cells, amplitude in ((19, 7.2), (59, 3.8), (201, 2.1)):
        lattice = Image.fromarray(rng.normal(0., 1., size=(cells, cells)).astype(np.float32))
        noise += np.asarray(lattice.resize((w, h), Image.Resampling.BICUBIC)) * amplitude
    if weave:
        noise += 6 * np.sin(2.4 * xx + yy * 0.03) + 10 * np.cos(2.03 * yy + 0.1 * xx)
        noise -= (xx + yy / 4) % 3.1
        noise += np.sin(5 * (xx + yy))
        # Sun-bleached patches where the pile has worn down to the backing.
        bleed = np.clip((noise + 5.) / 75., 0., 0.43)[:, :, None]
        data = data * (1 - bleed) + np.asarray([162, 127, 96]) * bleed
    return Image.fromarray(np.clip(data + noise[:, :, None], 0, 255).astype('uint8'))


def star(pen, x, y, radius, c, inner, count=8):
    pts = []
    for j in range(count * 2):
        a = j * tau / (2 * count)
        r = radius * (0.54 if j % 2 else 1)
        pts.append((x + r * cos(a), y + r * sin(a)))
    pen.polygon(pts, c)
    pen.ellipse((x - 0.254 * radius, y - 0.254 * radius, x + 0.254 * radius, y + 0.254 * radius), inner)


def medallion():
    img = Image.new("RGB", (512, 768), INDIGO)
    p = ImageDraw.Draw(img)
    for margin, col in ((3, OCHRE), (6, RED), (22, BONE), (24, INDIGO), (61, CLAY),
                        (64, BONE), (67, INDIGO), (78, RUST), (81, RED)):
        p.rectangle((margin, margin, 511 - margin, 767 - margin), col)
    for orientation in range(4):
        w, h = img.size
        p = ImageDraw.Draw(img)
        for x in range(14, w - 12, 14):
            star(p, x, 14, 6, BONE, MOSS, 6)
        for x in range(41, w - 38, 32):
            star(p, x, 43, 17, RUST, BONE)
            p.polygon([(x + 9, 42), (x + 16, 35), (x + 23, 42), (x + 16, 49)], OCHRE)
        for x in range(76, w - 73, 12):
            p.line([(x - 5, 72), (x, 69), (x + 5, 76)], BONE, 2)
        img = img.transpose(Image.Transpose.ROTATE_90)
    p = ImageDraw.Draw(img)
    for i in range(9):
        for j in range(16):
            x, y = 102 + i * 38, 96 + j * 38
            star(p, x, y, 9, (ROSE, INDIGO, CLAY)[(i + j) % 3], OCHRE)
            for a in (-1, 1):
                p.line((x - 13, y + 9, x, y + 16, x + 13, y + 9), RUST, 2)
                p.line([x + a * 9, y - 9, x + a * 14, y - 14], BONE)
    for cy in (188, 384, 580):
        for scale, col in ((1., OCHRE), (0.95, INDIGO), (0.83, BONE), (0.79, RED),
                           (0.57, RUST), (0.49, MOSS)):
            outline = [(0, -102), (19, -87), (33, -89), (59, -57), (72, -60), (108, -25),
                       (99, -16), (124, 0), (99, 16), (108, 25), (72, 60), (59, 57), (33, 89),
                       (19, 87), (0, 102)]
            outline += [(-x, y) for x, y in reversed(outline[1:-1])]
            p.polygon([(256 + x * scale, cy + y * scale) for x, y in outline], col)
        star(p, 256, cy, 53, BONE, INDIGO)
        star(p, 256, cy, 29, RED, OCHRE)
        for a in (-1, 1):
            star(p, 256 + a * 73, cy, 16, OCHRE, MOSS)
            star(p, 256, cy + a * 62, 14, INDIGO, BONE)
            star(p, 256 + a * 143, cy, 17, CLAY, BONE)
    return finish(img.resize((768, 1024)), True)


def jacquard():
    img = Image.new("RGB", (512, 512), INDIGO)
    p = ImageDraw.Draw(img)
    for j in range(4):
        y = j * 128
        for offset, col in [(2, RUST), (8, BONE), (10, CLAY), (13, INDIGO), (16, MOSS),
                            (25, OCHRE), (27, RED), (33, CLAY), (96, RED),
                            (101, OCHRE), (103, MOSS), (113, INDIGO), (117, CLAY), (121, BONE), (123, RUST)]:
            p.rectangle([0, y + offset, 512, y + 127], col)
        for i in range(9):
            x = i * 64 - (32 if j % 2 else 0)
            p.polygon([(x, y + 31), (x + 33, y + 64), (x, y + 96), (x - 33, y + 64)], INDIGO)
            star(p, x, y + 64, 27, OCHRE, RED)
            star(p, x, y + 64, 14, BONE, RUST, 6)
        for x in range(7, 512, 16):
            for y0 in (20, 108):
                p.polygon([(x - 6, y + y0), (x, y + y0 - 4), (x + 6, y + y0), (x, y + y0 + 4)], BONE)
    return finish(img, True)



def landscapes():
    """Four little mass-market reproductions, painted directly on a print sheet."""
    atlas = Image.new("RGB", (1024, 1024))
    for i in range(4):
        rng = Random(36 + i)
        img = Image.new("RGB", (512, 512))
        p = ImageDraw.Draw(img)
        summer = i in (1, 2)
        sky = np.array([112, 133, 142] if summer else [125, 129, 132])
        horizon = np.array([241, 211, 149] if summer else [218, 195, 167])
        for y in range(512):
            rgb = sky + (horizon - sky) * min(1, y / 222)
            p.line((0, y, 512, y), tuple(rgb.astype(int)))
        for j in range(245):
            x, y = rng.uniform(0, 512), rng.gauss(115, 56)
            p.line((x, y, x + rng.uniform(12, 96), y - 3), '#e0cbb2', rng.randint(1, 5))
        sun = 391 if i % 2 else 127
        p.ellipse((sun - 27, 133, sun + 27, 187), "#fae4b4")
        for j, col in enumerate(("#949089", "#757b74", "#4d5a52")):
            h = 163 + j * 76
            path = [(x, h + cos(x / 77 + j + i * 5) * 46 + sin(x / 15 + i * j) * 9 +
                     rng.uniform(-7, 3)) for x in range(0, 516, 3)]
            p.polygon(path + [(514, 512), (0, 512)], col)
        if i % 2 == 0:
            p.rectangle((0, 309, 512, 512), "#77817b")
            for k in range(1121):
                x, y = rng.uniform(-40, 512), rng.uniform(310, 512)
                tone = rng.choice(("#665949", "#6c6f68", "#5c716d", "#a49878"))
                if abs(x - sun) < abs(rng.gauss(0, 28)):
                    tone = '#d8b880'
                p.line((x, y, x + rng.uniform(3, 39), y), tone, 2)
        else:
            for j in range(1440):
                x, y = rng.uniform(0, 512), rng.uniform(329, 512)
                p.line((x, y, x + 1, y + rng.uniform(7, 41)),
                       rng.choice(("#736637", "#918052", "#575436", "#594933")), 3)
            p.polygon([(0, 512), (321, 329), (337, 325), (142, 512)], "#ad8356")
        for n in range(10):
            x = rng.randint(4, 136)
            if i % 2:
                x = 512 - x
            y = rng.randint(374, 518)
            end = min(211, y - rng.randint(261, 373))
            drift = rng.randint(-36, 42)
            for j in range(9):
                px = x + rng.randint(-8, 8)
                p.line((px, y, px + drift, end), rng.choice(("#3b3225", "#c6b393", "#666151")), 2)
            for j in range(18):
                ty = rng.randint(end, end + 171)
                a = x + drift * (y - ty) / (y - end)
                b, top = a + rng.randrange(-88, 88), ty - rng.randint(43, 119)
                p.line((a, ty, b, top), "#3b3428", 2)
                for k in range(18):
                    cx, cy = rng.gauss(b, 23), rng.gauss(top, 19)
                    p.ellipse((cx - 4, cy - 2, cx + 6, cy + 5),
                              rng.choice(("#626137", "#8a7b49", "#b7974c") if summer else
                                         ("#704330", "#8a6335", "#be7a36", "#8f4c28")))
        atlas.paste(img, (i % 2 * 512, i // 2 * 512))
    return finish(atlas)


if __name__ == "__main__":
    from flooring import rug, sheet

    OUT.mkdir(exist_ok=True)
    for name, image in (
        ("medallion", medallion()), ("jacquard", jacquard()), ("landscapes", landscapes()),
        ("vine", rug(True, finish, star)), ("diamond", rug(False, finish, star)), *sheet()
    ):
        image.save(OUT / (name + ".png"), compress_level=8)
