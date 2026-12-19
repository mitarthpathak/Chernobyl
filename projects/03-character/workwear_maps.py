"""Seamless millworker cloth and leather, authored from thread and cell patterns.

Generate with Python 3 + NumPy and Pillow. Each pair consists of sRGB colour
with linear roughness in alpha, and an OpenGL tangent normal. The two greyscale
weaves take dye and seam wear from the garment's per-corner colours.
"""
from pathlib import Path

import numpy as np
from PIL import Image

OUT = Path(__file__).resolve().parents[2] / "game/assets/character/workwear"
SIZE = 512
Y, X = np.mgrid[:SIZE, :SIZE] / float(SIZE)
TAU = 2 * np.pi


def field(rng, nx, ny=None):
    """Periodic value noise with a cubic easing between yarns."""
    ny = ny or nx
    grid = rng.normal(size=(ny, nx))
    x, y = X * nx, Y * ny
    i, j = x.astype(int), y.astype(int)
    sx, sy = x - i, y - j
    sx *= sx * (3 - 2 * sx)
    sy *= sy * (3 - 2 * sy)
    a = (1 - sx) * grid[j, i] + sx * grid[j, (i + 1) % nx]
    b = (1 - sx) * grid[(j + 1) % ny, i] + sx * grid[(j + 1) % ny, (i + 1) % nx]
    return (1 - sy) * a + sy * b


def write(name, colour, roughness, height):
    def save(suffix, data):
        pixels = np.clip(np.rint(255 * data), 0, 255).astype(np.uint8)
        Image.fromarray(pixels).save(OUT / f"{name}{suffix}.png")

    rgb = colour if colour.ndim == 3 else np.repeat(colour[:, :, None], 3, axis=2)
    save("", np.dstack((rgb, np.clip(roughness, .28, .97))))
    # Growing columns move right, growing rows point down. V points up.
    dx = np.roll(height, 1, axis=1) - np.roll(height, -1, axis=1)
    dy = np.roll(height, -1, axis=0) - np.roll(height, 1, axis=0)
    n = np.dstack((dx, dy, np.full_like(dx, 2)))
    n /= np.linalg.norm(n, axis=2, keepdims=True)
    save("_normal", .5 + .5 * n)


def canvas():
    rng = np.random.default_rng(1975)
    yarn = field(rng, 153, 8) + field(rng, 6, 133)
    thread = field(rng, 376)
    bloom = .6 * field(rng, 5) + .4 * field(rng, 23)
    warp = 128 * X + .09 * field(rng, 18)
    weft = 152 * Y + .07 * field(rng, 27)
    twill = np.sin(TAU * (warp + weft) / 3)
    interlace = np.cos(TAU * warp) * (.5 + .5 * twill) + np.cos(TAU * weft) * (.5 - .5 * twill)
    grain = .15 * interlace + .14 * twill + .086 * yarn + .125 * thread
    write("canvas", .892 + .12 * grain + .052 * bloom,
          .789 + .074 * grain - .057 * bloom, grain + .45 * bloom)


def rib():
    rng = np.random.default_rng(1979)
    fuzz = field(rng, 448, 420)
    wool = field(rng, 24, 68)
    u = 28 * X + .027 * field(rng, 12)
    ridge = np.cos(TAU * u)
    # Two tilted legs of each loop sit on either side of the knit ribs.
    loop = np.sin(TAU * (39 * Y - .53 * np.abs((u + .5) % 1 - .5) + .029 * wool))
    pile = .34 * loop + .15 * np.cos(TAU * u * 2) + .087 * wool + .17 * fuzz
    write("rib", .835 + .087 * ridge + .12 * pile + .03 * wool,
          .873 + .046 * wool + .027 * fuzz, .92 * ridge + pile)


def flannel():
    rng = np.random.default_rng(1982)
    lint = field(rng, 436)
    warp = X + .0013 * field(rng, 5, 14)
    weft = Y + .0011 * field(rng, 14, 5)
    twill = np.cos(TAU * (warp * 89 + weft * 89))

    def checks(u):
        s = np.abs(u % 1 - .5)
        base = np.where((s < .226)[:, :, None], (74, 62, 57), (138, 75, 55))
        dark = (np.abs(s - .272) < .018) | (np.abs(s - .344) < .007)
        base[dark] = (63, 57, 56)
        base[np.abs(s - .096) < .012] = (147, 110, 74)
        base[s > .477] = (188, 149, 109)
        return base / 255

    share = .5 + .34 * twill
    cloth = checks(warp) * share[:, :, None] + checks(weft) * (1 - share[:, :, None])
    write("flannel", cloth * (1 + .064 * lint + .03 * field(rng, 37))[:, :, None],
          .84 + .036 * lint, .126 * twill + .16 * lint)


def hide():
    rng = np.random.default_rng(1985)
    n = 57
    cells = rng.random((n, n, 2))
    x = X * n + .19 * field(rng, 68)
    y = Y * n + .17 * field(rng, 62)
    i, j = np.floor(x).astype(int), np.floor(y).astype(int)
    nearest, second = np.full_like(X, 8), np.full_like(X, 8)
    for xx in (-1, 0, 1):
        for yy in (-1, 0, 1):
            u, v = i + xx, j + yy
            c = cells[v % n, u % n]
            d = np.hypot(u + c[:, :, 0] - x, v + c[:, :, 1] - y)
            second = np.minimum(np.maximum(nearest, d), second)
            nearest = np.minimum(nearest, d)
    grain = np.tanh(6 * (second - nearest))
    nap = field(rng, 436) + .52 * field(rng, 112)
    oil = field(rng, 14) + .73 * field(rng, 4)
    write("hide", .85 + .06 * grain + .041 * nap + .044 * oil,
          .59 - .09 * grain + .065 * nap + .086 * oil, .34 * grain + .12 * nap + .16 * oil)


def iris():
    """Hazel radial fibres, a limbal rim and a faint window reflection."""
    rng = np.random.default_rng(1991)
    x, y = (X - .5) * 32, (Y - .5) * 32
    r = np.hypot(x, y) / 5.76
    a = np.arctan2(y, x)
    noise = field(rng, 52)
    sclera = np.array([193., 182., 168.]) - (13 * np.maximum(0, r - 1))[:, :, None]
    sclera += (2 * noise - 12 * np.abs(Y - .5))[:, :, None]
    rays = .28 * np.sin(81 * a + r * 4) + .23 * np.sin(127 * a - 5 * r)
    rays += .14 * np.sin(229 * a + 7 * r + noise) + .18 * noise
    rays += .16 * np.sin(40 * a + r * 3)
    colour = np.array([91., 83., 61.]) * (1 + .44 * rays[:, :, None])
    colour += np.exp(-((r - .48) * 8) ** 2)[:, :, None] * np.array([28, 13, 4])
    colour *= (1 - .47 * np.exp(-((r - .935) * 11) ** 2))[:, :, None]
    pupil = np.clip(20 * (r - .31), 0, 1)[:, :, None]
    colour = colour * pupil + np.array([16., 17., 18.]) * (1 - pupil)
    rim = np.clip(18 * (r - .98), 0, 1)[:, :, None]
    colour = colour * (1 - rim) + sclera * rim
    glint = .6 * np.exp(-((x + 1.7) / .84) ** 2 - ((y + 1.53) / .69) ** 2)
    glint += .22 * np.exp(-((x - 2.4) / 1.8) ** 2 - ((y + 1.65) / .54) ** 2)
    colour += glint[:, :, None] * np.array([147., 164., 187.])
    Image.fromarray(np.clip(colour, 0, 247).astype(np.uint8)).save(OUT / "hazel.png")


if __name__ == "__main__":
    OUT.mkdir(parents=True, exist_ok=True)
    canvas()
    rib()
    flannel()
    hide()
    iris()
