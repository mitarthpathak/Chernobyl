"""Draw the foliage sheet: sprays of autumn leaves and boughs of needles.

    python3 projects/09-nature/foliage.py            # needs numpy and Pillow

Writes game/assets/nature/foliage.png (colour, cut out) and foliage_nor.png
(which way every leaf and needle faces), 4 x 4 cells. The stem of each spray
starts in the middle of the cell's lower edge and grows upwards. Rows from the
top: maple (4), oak (2) and birch (2), spruce (4), white pine (4).

The leaves and the twigs are the town's own photo atlases (dead_leaves_atlas,
twigs_atlas in game/assets/town/textures/gen); here they are hung on the twigs
one by one, tilted, shaded and each with its shadow on what is behind it. The
needles are drawn one by one.
"""

import math
import random
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

ROOT = Path(__file__).resolve().parents[2]
GEN = ROOT / "game/assets/town/textures/gen"
OUT = ROOT / "game/assets/nature"
CELL = 512
N = 1024                      # leaves are laid out at twice the size
# row, column in dead_leaves_atlas
MAPLE = [(0, 1), (0, 3), (1, 2), (2, 0), (2, 3), (3, 1), (3, 3)]
OAK = [(0, 0), (1, 1), (2, 2), (3, 0)]
BIRCH = [(0, 2), (2, 1), (0, 2), (2, 1), (3, 2)]


def leaf_images():
    sheet = Image.open(GEN / "dead_leaves_atlas.png").convert("RGBA")
    w = sheet.width // 4
    out = {}
    for r in range(4):
        for c in range(4):
            im = sheet.crop((c * w, r * w, (c + 1) * w, (r + 1) * w))
            box = im.getchannel("A").point(lambda a: 255 if a > 60 else 0).getbbox()
            out[(r, c)] = im.crop(box)
    return out


def twig_images():
    sheet = Image.open(GEN / "twigs_atlas.png").convert("RGBA")
    w = sheet.width // 2
    return [sheet.crop((c * w, r * w, (c + 1) * w, (r + 1) * w)).resize((N, N), Image.LANCZOS) for r in range(2) for c in range(2)]


class Sheet:
    """A cell being painted: colour times coverage, coverage, and the way it faces."""

    def __init__(self, size):
        self.rgb = np.zeros((size, size, 3), np.float32)
        self.a = np.zeros((size, size), np.float32)
        self.n = np.zeros((size, size, 3), np.float32)
        self.n[..., 2] = 1.0
        self.size = size

    def put(self, rgb, a, n, x, y, shadow=0.0):
        """Lay a patch over the cell with its corner at x, y."""
        h, w = a.shape
        x0, y0, x1, y1 = max(x, 0), max(y, 0), min(x + w, self.size), min(y + h, self.size)
        if x1 <= x0 or y1 <= y0:
            return
        s = (slice(y0, y1), slice(x0, x1))
        p = (slice(y0 - y, y1 - y), slice(x0 - x, x1 - x))
        if shadow > 0.0:
            soft = np.asarray(Image.fromarray((a * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(7)), np.float32) / 255
            soft = np.roll(np.roll(soft, 7, 0), 4, 1)
            self.rgb[s] *= (1.0 - shadow * soft[p])[..., None]
        aa = a[p][..., None]
        self.rgb[s] = self.rgb[s] * (1 - aa) + rgb[p] * aa
        self.n[s] = self.n[s] * (1 - aa) + n[p] * aa
        self.a[s] = self.a[s] * (1 - a[p]) + a[p]


def linear(v):
    return np.where(v <= 0.04045, v / 12.92, ((v + 0.055) / 1.055) ** 2.4)


def srgb(v):
    v = np.clip(v, 0, 1)
    return np.where(v <= 0.0031308, v * 12.92, 1.055 * v ** (1 / 2.4) - 0.055)


def spray(leaves, twig, kinds, count, metres, rng, tone=(1.0, 1.0, 1.0)):
    """One twig with its leaves. metres: how long a leaf is; a cell is 1.1 m."""
    cell = Sheet(N)
    t = np.asarray(twig, np.float32) / 255
    ys, xs = np.nonzero(t[..., 3] > 0.5)
    up = (N - ys) / N
    weight = np.clip((up - 0.16) * 1.6, 0, 1) ** 0.8
    weight /= weight.sum()
    picks = np.random.default_rng(rng.randrange(1 << 30)).choice(len(ys), count, p=weight)
    order = list(picks)
    for i, k in enumerate(order):
        depth = i / count                       # 0 at the back
        if i == int(count * 0.45):
            flat = np.zeros((N, N, 3), np.float32)
            flat[..., 2] = 1.0
            cell.put(linear(t[..., :3]) * 0.8, t[..., 3], flat, 0, 0)
        im = leaves[rng.choice(kinds)]
        length = metres / 1.1 * N * rng.uniform(0.72, 1.15)
        scale = length / im.height
        squash = rng.uniform(0.42, 1.0)          # turned away from us
        lw, lh = max(4, int(im.width * scale * squash)), max(6, int(length * rng.uniform(0.8, 1.0)))
        small = im.resize((lw, lh), Image.LANCZOS)
        # out from the middle of the spray, and down
        out = math.atan2(xs[k] - N / 2, (N - ys[k]) * 0.9)
        turn = out + math.pi + rng.gauss(0.0, 0.75)    # the stalk is at the top of the picture
        pic = small.rotate(-math.degrees(turn), Image.BICUBIC, expand=True)
        arr = np.asarray(pic, np.float32) / 255
        h, w = arr.shape[:2]
        yy, xx = np.mgrid[0:h, 0:w]
        ca, sa = math.cos(turn), math.sin(turn)
        lx = (xx - w / 2) * ca + (yy - h / 2) * sa       # across the leaf
        tilt = math.acos(squash) * rng.choice((-1, 1))
        fold = rng.uniform(0.12, 0.35)
        nx = math.sin(tilt) + np.where(lx > 0, fold, -fold)
        ny = np.full_like(nx, rng.uniform(-0.35, 0.35))
        nz = np.full_like(nx, max(math.cos(tilt), 0.35))
        n = np.stack([nx * ca - ny * sa, -(nx * sa + ny * ca), nz], -1)
        n /= np.linalg.norm(n, axis=-1, keepdims=True)
        light = (0.50 + 0.55 * depth) * rng.uniform(0.78, 1.18)
        warm = rng.uniform(-0.10, 0.10)
        rgb = linear(arr[..., :3]) * light * np.array([tone[0] * (1 + warm), tone[1], tone[2] * (1 - warm)], np.float32)
        # hang it by its stalk
        sx, sy = lh * 0.5 * math.sin(turn), -lh * 0.5 * math.cos(turn)
        cell.put(rgb, arr[..., 3], n.astype(np.float32), int(xs[k] - sx - w / 2), int(ys[k] - sy - h / 2), 0.5)
    return cell


class Needles:
    """Draws lines into colour, coverage and direction at four times the size."""

    def __init__(self):
        self.k = CELL * 4
        self.rgb = Image.new("RGB", (self.k, self.k))
        self.a = Image.new("L", (self.k, self.k))
        self.n = Image.new("RGB", (self.k, self.k), (128, 128, 255))
        self.d = [ImageDraw.Draw(i) for i in (self.rgb, self.a, self.n)]

    def line(self, p, q, width, col, normal):
        pts = [(p[0] * self.k, p[1] * self.k), (q[0] * self.k, q[1] * self.k)]
        n = np.array(normal) / np.linalg.norm(normal)
        c = tuple(int(255 * float(x)) for x in srgb(np.array(col)))
        for d, fill in zip(self.d, (c, 255, tuple(int(127.5 + 127.5 * v) for v in n))):
            d.line(pts, fill=fill, width=width)

    def cell(self):
        s = Sheet(N)
        rgb = np.asarray(self.rgb.convert("RGB"), np.float32) / 255
        a = np.asarray(self.a, np.float32) / 255
        n = np.asarray(self.n, np.float32) / 127.5 - 1
        def half(v):
            return (v[0::2, 0::2] + v[1::2, 0::2] + v[0::2, 1::2] + v[1::2, 1::2]) / 4
        aa = half(a)
        s.a = aa
        s.rgb = half(linear(rgb) * a[..., None])
        s.rgb = np.where(aa[..., None] > 0, s.rgb / np.maximum(aa[..., None], 1e-3), 0)
        s.n = half(n)
        return s


def _step(p, ang, d):
    """From p, d along the direction ang (0 = up the cell, positive to the right)."""
    return (p[0] + math.sin(ang) * d, p[1] - math.cos(ang) * d)


def _shoot(nd, p, ang, length, width, rng, bend, bark, needle):
    """A twig from p; returns the points along it as (point, angle, share of the way)."""
    n = max(3, int(length / 0.02))
    out = []
    for i in range(n):
        q = _step(p, ang, length / n)
        nd.line(p, q, max(2, int(width * (1 - 0.7 * i / n))), bark, (0, 0, 1))
        out.append((q, ang, (i + 1) / n))
        ang += bend / n + rng.uniform(-0.02, 0.02)
        p = q
    return out


def spruce(rng):
    nd = Needles()
    bark = (0.10, 0.065, 0.04)
    jobs = []
    axis = _shoot(nd, (0.5, 1.0), rng.uniform(-0.05, 0.05), 0.95, 13, rng, rng.uniform(-0.12, 0.12), bark, None)
    def along(points, t):
        return points[min(len(points) - 1, int(t * len(points)))]
    side = 1
    t = 0.05
    while t < 0.97:
        q, ang, _ = along(axis, t)
        reach = 0.47 * (1 - t) ** 0.72 * (0.55 + 0.45 * min(1.0, t / 0.22)) * rng.uniform(0.82, 1.08)
        a = ang + side * math.radians(rng.uniform(44, 56) - 14 * t)
        jobs.append((q, a, reach, side))
        side = -side
        t += rng.uniform(0.024, 0.032)
    rng.shuffle(jobs)
    for i, (q, a, reach, sd) in enumerate(jobs):
        tone = 0.55 + 0.45 * i / len(jobs)
        pts = _shoot(nd, q, a, reach, 7, rng, -sd * 0.25, bark, None)
        subs = []
        if reach > 0.10:
            u, s2 = 0.12, 1
            while u < 0.94:
                p2, a2, _ = along(pts, u)
                r2 = reach * 0.44 * (1 - u) ** 0.7 * rng.uniform(0.8, 1.1)
                subs.append((_shoot(nd, p2, a2 + s2 * math.radians(rng.uniform(40, 52)), r2, 4, rng, 0.0, bark, None), r2, tone * rng.uniform(0.85, 1.1)))
                s2 = -s2
                u += rng.uniform(0.020, 0.028) / reach
        shoots_here = subs + [(pts, reach, tone)]
        for pts2, length, tn in shoots_here:
            _needles(nd, pts2, length, tn, rng)
    _needles(nd, axis, 0.95, 1.0, rng)
    return nd.cell()


def _needles(nd, pts, length, tone, rng):
    count = int(length / 0.0019)
    for i in range(count):
        t = (i + rng.random()) / count
        k = min(len(pts) - 1, int(t * len(pts)))
        q, ang, _ = pts[k]
        q = _step(q, ang, rng.uniform(-0.010, 0.010))
        sd = 1 if i % 2 else -1
        spread = math.radians(rng.uniform(34, 62)) * (1.0 - 0.35 * t)
        long = rng.uniform(0.011, 0.0165) * (1.0 - 0.3 * t)
        tip = _step(q, ang + sd * spread, long)
        young = t ** 3
        g = rng.uniform(0.75, 1.2) * tone
        col = (0.030 * g + 0.030 * young * g, 0.062 * g + 0.040 * young * g, 0.030 * g + 0.004 * young)
        if rng.random() < 0.012:
            col = (0.16, 0.085, 0.03)                      # a brown one
        side = ang + sd * math.pi / 2
        nd.line(q, tip, 3, col, (math.sin(side) * 0.55, math.cos(side) * 0.55, 0.85))


def pine(rng):
    nd = Needles()
    bark = (0.13, 0.095, 0.065)
    axis = _shoot(nd, (0.5, 1.0), rng.uniform(-0.08, 0.08), 0.72, 14, rng, rng.uniform(-0.2, 0.2), bark, None)
    shoots = [(axis, 0.72)]
    side, t = 1, 0.22
    while t < 0.95:
        q, ang, _ = axis[min(len(axis) - 1, int(t * len(axis)))]
        reach = 0.36 * (1 - t) ** 0.55 * rng.uniform(0.7, 1.1) + 0.04
        a = ang + side * math.radians(rng.uniform(34, 58))
        pts = _shoot(nd, q, a, reach, 8, rng, -side * rng.uniform(0.2, 0.6), bark, None)
        shoots.append((pts, reach))
        if reach > 0.2:
            p2, a2, _ = pts[len(pts) // 2]
            r2 = reach * 0.5
            shoots.append((_shoot(nd, p2, a2 - side * 0.7, r2, 5, rng, 0.0, bark, None), r2))
        side = -side
        t += rng.uniform(0.07, 0.12)
    rng.shuffle(shoots)
    for i, (pts, length) in enumerate(shoots):
        tone = 0.6 + 0.4 * i / len(shoots)
        bundles = int(length * 0.75 / 0.0052) + 14
        for b in range(bundles):
            t = 1.0 - (b / bundles) ** 1.15 * 0.75       # thick at the end, bare lower down
            q, ang, _ = pts[min(len(pts) - 1, int(t * len(pts)))]
            for k in range(5):
                a = ang + rng.gauss(0.0, 0.62) * (1.15 if t < 0.97 else 0.8)
                long = rng.uniform(0.070, 0.105)
                mid = _step(q, a, long * 0.5)
                tip = _step(mid, a + rng.uniform(-0.22, 0.22), long * 0.5)
                g = tone * rng.uniform(0.7, 1.2)
                col = np.array((0.050, 0.092, 0.052)) * g
                if t < 0.45 and rng.random() < 0.25:
                    col = np.array((0.20, 0.12, 0.035)) * g        # last year's needles turn before they fall
                n = (math.sin(a) * 0.45, math.cos(a) * 0.45, 0.85)
                nd.line(q, mid, 3, col * 0.85, n)
                nd.line(mid, tip, 3, col * 1.2, n)
    return nd.cell()


def bleed(rgb, a):
    """Carry the colour out into the empty part, so no edge shows a dark or pale rim."""
    out = rgb * a[..., None]
    w = a.copy()
    acc, tot = out.copy(), w.copy()
    img, cov = out, w
    for _ in range(9):
        h = img.shape[0] // 2
        if h < 2:
            break
        img = img.reshape(h, 2, h, 2, 3).mean((1, 3))
        cov = cov.reshape(h, 2, h, 2).mean((1, 3))
        k = rgb.shape[0] // h
        big = np.repeat(np.repeat(img, k, 0), k, 1)
        bc = np.repeat(np.repeat(cov, k, 0), k, 1)
        need = np.clip(1 - tot, 0, 1)
        need = need * np.minimum(1, bc * 4)
        acc += big / np.maximum(bc, 1e-4)[..., None] * need[..., None]
        tot += need
    return np.where(a[..., None] > 0.99, rgb, acc / np.maximum(tot, 1e-4)[..., None])


def main():
    rng = random.Random(41)
    leaves, twigs = leaf_images(), twig_images()
    red = [(0, 1), (2, 0), (3, 3), (2, 3)]
    gold = [(1, 2), (3, 1), (2, 3), (0, 3)]
    rows = [
        [spray(leaves, twigs[0], red, 120, 0.115, rng), spray(leaves, twigs[1], red, 105, 0.12, rng),
         spray(leaves, twigs[2], gold, 115, 0.115, rng), spray(leaves, twigs[3], gold, 90, 0.12, rng)],
        [spray(leaves, twigs[1], OAK, 100, 0.13, rng), spray(leaves, twigs[3], OAK, 80, 0.135, rng),
         spray(leaves, twigs[0], BIRCH, 140, 0.066, rng, (1.05, 1.0, 0.8)), spray(leaves, twigs[2], BIRCH, 105, 0.066, rng, (1.05, 1.0, 0.8))],
        [spruce(rng) for _ in range(4)],
        [pine(rng) for _ in range(4)],
    ]
    size = CELL * 4
    colour = np.zeros((size, size, 4), np.float32)
    facing = np.zeros((size, size, 3), np.float32)
    for r, row in enumerate(rows):
        for c, cell in enumerate(row):
            a = cell.a
            def half(v):
                h = v.shape[0] // 2
                return v.reshape(h, 2, h, 2, *v.shape[2:]).mean((1, 3))
            aa = half(a)
            rgb = half(cell.rgb * a[..., None] if r < 2 else cell.rgb * a[..., None]) / np.maximum(aa, 1e-3)[..., None]
            nn = half(cell.n)
            # an empty border, so the small mipmaps do not run into each other
            edge = np.ones((CELL, CELL), np.float32)
            edge[:, :5] = edge[:, -5:] = 0
            edge[:5, :] = 0
            aa = aa * edge
            s = (slice(r * CELL, (r + 1) * CELL), slice(c * CELL, (c + 1) * CELL))
            colour[s][..., :3] = srgb(bleed(rgb, np.clip(aa, 0, 1)))
            colour[s][..., 3] = aa
            facing[s] = nn / np.maximum(np.linalg.norm(nn, axis=-1, keepdims=True), 1e-3)
            print("cell", r, c, "covers %.0f%%" % (100 * (aa > 0.5).mean()))
    OUT.mkdir(parents=True, exist_ok=True)
    Image.fromarray((np.clip(colour, 0, 1) * 255 + 0.5).astype(np.uint8)).save(OUT / "foliage.png", optimize=True)
    Image.fromarray(((facing * 0.5 + 0.5) * 255 + 0.5).astype(np.uint8)).save(OUT / "foliage_nor.png", optimize=True)


if __name__ == "__main__":
    main()
