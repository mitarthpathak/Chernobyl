"""Build the trees that hold their leaves or needles in late October.

    python3 projects/09-nature/foliage.py                   # the sheet they wear
    blender -b --python projects/09-nature/trees.py         # everything
    blender -b --python projects/09-nature/trees.py -- pine_a birch_b    # a look at these only

Writes game/assets/nature/trees.glb (one mesh a tree, materials "bark",
"birch_bark" and "foliage"), tree_cards.png (each tree from the side, for the
far ones) and trees.json (heights, widths, cells).

White pines with their limbs in tiers, hemlocks to the ground, maples and oaks
that still have most of their leaves (broad ones for gardens, "wood_" ones
tall and slim, and light enough for a whole wood), white birches in clumps,
saplings and bushes for the edge of the wood. The limbs come from the town's own tree
builder (projects/03-town/tk/trees.py). Axes: +Z up, the foot at the origin.

Vertex colour: tint, and in alpha how far a leaf is from the heart of the
crown (0 deep inside, dark; 1 outside).
"""

import json
import math
import random
import sys
from pathlib import Path

import bpy
from mathutils import Matrix, Quaternion, Vector

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
sys.path.insert(0, str(ROOT / "projects/03-town"))
from tk import trees as town_trees                 # noqa: E402
from tk.core import MeshBuilder                    # noqa: E402

OUT = ROOT / "game/assets/nature"
CARD = 512
COLUMNS = 7

ROW = {"maple_red": (0, (0, 1)), "maple_gold": (0, (2, 3)), "oak": (1, (0, 1)), "birch": (1, (2, 3)),
       "spruce": (2, (0, 1, 2, 3)), "pine": (3, (0, 1, 2, 3))}


def cell_uv(kind, rng):
    row, cols = ROW[kind]
    c = rng.choice(cols)
    return c * 0.25, 1.0 - (row + 1) * 0.25


class Tree:
    def __init__(self, seed):
        self.rng = random.Random(seed)
        self.mb = MeshBuilder()
        self.seed = seed * 0.31
        self.heart = Vector((0, 0, 5))
        self.reach = 3.0
        self.bark = "bark"
        self.cards = 0

    def tube(self, pts, radii, sides, tone=(1, 1, 1)):
        start = len(self.mb.faces)
        town_trees._tube(self.mb, pts, radii, sides, self.seed)
        for i in range(start, len(self.mb.faces)):
            self.mb.mats[i] = self.bark
            if self.bark != "bark":
                self.mb.cols[i] = [(*tone, 1.0)] * len(self.mb.cols[i])
            else:
                self.mb.cols[i] = [(c[0] * tone[0], c[1] * tone[1], c[2] * tone[2], 1.0) for c in self.mb.cols[i]]

    def depth(self, p):
        return max(0.0, min(1.0, (p - self.heart).length / self.reach))

    def bough(self, kind, base, d, length, width, sag=0.0, roll=None, fold=0.0, parts=1, tone=1.0):
        """A spray from `base` along `d`: flat or folded along its middle, sagging towards the tip."""
        rng = self.rng
        d = d.normalized()
        side = d.cross(Vector((0, 0, 1)))
        side = side.normalized() if side.length > 0.05 else Vector((1, 0, 0))
        if roll is None:
            roll = rng.uniform(0, math.pi)
        side = Quaternion(d, roll) @ side
        up = side.cross(d).normalized()
        u0, v0 = cell_uv(kind, rng)
        flip = rng.random() < 0.5
        rows = []
        p, dd = base.copy(), d.copy()
        for k in range(parts + 1):
            t = k / parts
            lift = up * (abs(fold) * width * 0.5) * (-1 if fold < 0 else 1)
            rows.append((p - side * width / 2 + lift, p.copy(), p + side * width / 2 + lift, t))
            dd = (dd + Vector((0, 0, -sag / parts))).normalized()
            p = p + dd * (length / parts)
        shade = tone * rng.uniform(0.86, 1.10)
        for k in range(parts):
            a, b = rows[k], rows[k + 1]
            halves = [(0, 1), (1, 2)] if fold else [(0, 2)]
            for i, j in halves:
                ui, uj = i / 2, j / 2
                if flip:
                    ui, uj = 1 - ui, 1 - uj
                uv = [(u0 + ui * 0.25, v0 + a[3] * 0.25), (u0 + uj * 0.25, v0 + a[3] * 0.25),
                      (u0 + uj * 0.25, v0 + b[3] * 0.25), (u0 + ui * 0.25, v0 + b[3] * 0.25)]
                pts = [a[i], a[j], b[j], b[i]]
                self.mb.face(pts, "foliage", uvs=uv)
                self.mb.cols[-1] = [(shade, shade, shade, self.depth(q)) for q in pts]
        self.cards += 1


# --- Conifers ----------------------------------------------------------------------------

def pine(seed, height):
    """White pine: a straight stem, limbs in tiers with air between them, plumes of long needles at their ends."""
    t = Tree(seed)
    rng = t.rng
    r = height * 0.0165
    lean = Vector((rng.uniform(-0.3, 0.3), rng.uniform(-0.3, 0.3), 0))
    stem = [Vector((0, 0, -0.3))]
    radii = [r * 1.35]
    for k in range(1, 10):
        f = k / 9
        stem.append(lean * f * f + Vector((rng.uniform(-0.05, 0.05), rng.uniform(-0.05, 0.05), height * f)))
        radii.append(max(0.015, r * (1 + 0.3 * math.exp(-f * 16)) * (1 - f) ** 0.8 + 0.012))
    t.tube(stem, radii, 9)
    t.heart, t.reach = Vector((lean.x, lean.y, height * 0.62)), height * 0.42

    def at(z):
        f = max(0.0, min(0.999, z / height)) * 9
        i = max(1, int(f)) if f >= 1 else 0
        return stem[i].lerp(stem[i + 1], f - i) if i else Vector((0, 0, z))
    z = height * rng.uniform(0.20, 0.26)
    # dead stubs under the crown
    for k in range(5):
        zz = height * rng.uniform(0.08, 0.24)
        a = rng.uniform(0, 6.28)
        p = at(zz)
        o = Vector((math.cos(a), math.sin(a), -0.1))
        t.tube([p, p + o * rng.uniform(0.3, 0.9)], [r * 0.12, 0.006], 4, (0.8, 0.8, 0.8))
    turn = rng.uniform(0, 6.28)
    while z < height * 0.97:
        f = z / height
        n = 5 if f < 0.8 else 4
        full = math.sin(min(1.0, (1 - f) * 1.55) * math.pi / 2) * min(1.0, 0.55 + (f - 0.18) * 3.2)
        for k in range(n):
            if rng.random() < 0.10 and f < 0.6:
                continue
            a = turn + math.tau * k / n + rng.uniform(-0.3, 0.3)
            reach = height * 0.235 * full * rng.uniform(0.72, 1.12) + 0.25
            rise = 0.10 + 0.55 * max(0.0, f - 0.45) + rng.uniform(-0.08, 0.08)
            d = Vector((math.cos(a), math.sin(a), rise)).normalized()
            p = at(z + rng.uniform(-0.12, 0.12))
            mid = p + d * reach * 0.55 + Vector((0, 0, -0.04 * reach))
            end = p + d * reach + Vector((0, 0, 0.10 * reach))
            t.tube([p, mid, end], [r * 0.30 * (1 - f * 0.6), r * 0.17 * (1 - f * 0.5), 0.010], 4)
            # plumes: along the outer part, up and out, on both sides
            count = 3 + int(reach * 2.1)
            for i in range(count):
                s = 0.38 + 0.62 * (i + rng.random() * 0.7) / count
                q = p.lerp(mid, s / 0.55) if s < 0.55 else mid.lerp(end, (s - 0.55) / 0.45)
                sd = 1 if i % 2 else -1
                out = Quaternion((0, 0, 1), sd * rng.uniform(0.25, 1.0) * (1.15 - s)) @ d
                out = (out + Vector((0, 0, rng.uniform(0.10, 0.45)))).normalized()
                t.bough("pine", q - out * 0.12, out, rng.uniform(1.05, 1.5) * (1.0 - 0.25 * f), rng.uniform(1.05, 1.4) * (1.0 - 0.25 * f),
                        0.12, rng.uniform(-0.5, 0.5), rng.choice((0.0, 0.25)), 1, 0.78 + 0.25 * s)
            t.bough("pine", end - d * 0.35, (d + Vector((0, 0, 0.3))).normalized(), 1.35 - 0.4 * f, 1.3 - 0.4 * f, 0.0, rng.uniform(-0.5, 0.5))
        turn += 0.63
        z += height * (0.072 - 0.022 * f) * rng.uniform(0.85, 1.15)
    top = stem[-1]
    for k in range(4):
        a = math.tau * k / 4
        t.bough("pine", top - Vector((0, 0, 0.5)), Vector((math.cos(a) * 0.4, math.sin(a) * 0.4, 1)), 1.0, 0.9)
    return t


def hemlock(seed, height, slim=1.0):
    """Hemlock or spruce: a dark cone of sagging boughs from the ground to a soft tip."""
    t = Tree(seed)
    rng = t.rng
    r = height * 0.014
    lean = Vector((rng.uniform(-0.15, 0.15), rng.uniform(-0.15, 0.15), 0))
    stem = [Vector((0, 0, -0.3)), Vector((0, 0, height * 0.3)) + lean * 0.3, Vector((0, 0, height * 0.7)) + lean * 0.7, Vector((0, 0, height)) + lean]
    t.tube(stem, [r * 1.3, r * 0.85, r * 0.4, 0.012], 7)
    t.heart, t.reach = Vector((0, 0, height * 0.45)), height * 0.34
    wide = height * 0.205 * slim

    def at(z):
        f = z / height
        return Vector((lean.x * f, lean.y * f, z))
    z = height * 0.05 + 0.15
    turn = rng.uniform(0, 6.28)
    k = 0
    while z < height * 0.965:
        f = z / height
        reach = wide * (1 - f) ** 0.74 * rng.uniform(0.78, 1.16) + 0.30
        a = turn + k * 2.39996
        rise = 0.30 - 0.65 * (1 - f) * 0.55
        d = Vector((math.cos(a), math.sin(a), rise)).normalized()
        p = at(z)
        width = min(1.75, 0.55 + reach * 0.62) * rng.uniform(0.85, 1.1)
        t.bough("spruce", p + d * reach * 0.06, d, reach * 1.05, width, 0.42 + 0.2 * (1 - f), rng.uniform(-0.22, 0.22), rng.uniform(-0.30, -0.12), 2, 0.92)
        # what hangs from the bough: a spray on edge, which gives the tier its depth from the side
        t.bough("spruce", p + d * reach * 0.04, d, reach * rng.uniform(0.9, 1.0), width * 0.66, 0.48, math.pi / 2 + rng.uniform(-0.35, 0.35), 0.0, 2, 0.74)
        if reach > 1.0:
            # a second, shorter spray on the bough fills the tier in
            dd = Quaternion((0, 0, 1), rng.choice((-1, 1)) * rng.uniform(0.25, 0.55)) @ d
            t.bough("spruce", p + d * reach * 0.12 + Vector((0, 0, 0.05)), dd, reach * rng.uniform(0.66, 0.85), width * 0.85, 0.4, rng.uniform(-0.3, 0.3), -0.18, 2, 0.8)
        z += height * (0.0105 + 0.004 * f) * (12.0 / height) ** 0.35
        k += 1
    top = at(height)
    for j in range(3):
        a = math.tau * j / 3
        t.bough("spruce", top - Vector((0, 0, 0.55)), Vector((math.cos(a) * 0.12, math.sin(a) * 0.12, 1)), 0.85, 0.5, 0.0, a)
    return t


# --- Leaf trees ----------------------------------------------------------------------------

class _Leafy(town_trees._Tree):
    """The town's bare tree with leaves on its twigs instead of bare sprays."""

    def __init__(self, seed, form, height, kind, keep, size):
        super().__init__(seed, form, height)
        self.kind, self.keep, self.size = kind, keep, size
        self.out = Tree(seed + 500)

    def card(self, base, d, length):
        rng = self.rng
        n = self.keep if self.keep >= 1 else (1 if rng.random() < self.keep else 0)
        whole = int(n) + (1 if rng.random() < n - int(n) else 0)
        for i in range(whole):
            w = (d + Vector((rng.uniform(-0.5, 0.5), rng.uniform(-0.5, 0.5), rng.uniform(-0.35, 0.25))) * (0.4 + 0.5 * i)).normalized()
            size = max(0.8, min(1.35, length * 1.35)) * self.size * rng.uniform(0.85, 1.12)
            self.pending.append((base.copy(), w, size))
        if whole == 0:
            super().card(base, d, length)

    def build(self):
        self.pending = []
        mb = super().build()
        t = self.out
        t.mb = mb
        pts = [p for p, _, _ in self.pending]
        top = max(p.z for p in pts)
        low = min(p.z for p in pts)
        t.heart = Vector((sum(p.x for p in pts) / len(pts), sum(p.y for p in pts) / len(pts), low + (top - low) * 0.42))
        t.reach = max((p - t.heart).length for p in pts) * 0.95
        for p, w, size in self.pending:
            t.bough(self.kind, p, w, size, size * t.rng.uniform(0.88, 1.05), 0.15, None, 0.0, 1)
        return t


def leafy(seed, form, height, kind, keep=1.0, size=1.0):
    return _Leafy(seed, form, height, kind, keep, size).build()


def birch(seed, height, stems):
    """White birches grow in clumps: slim white stems leaning apart, fine drooping twigs."""
    t = Tree(seed)
    t.bark = "birch_bark"
    rng = t.rng
    turn = rng.uniform(0, 6.28)
    t.heart, t.reach = Vector((0, 0, height * 0.66)), height * 0.40
    for s in range(stems):
        a = turn + math.tau * s / max(stems, 1) + rng.uniform(-0.3, 0.3)
        out = Vector((math.cos(a), math.sin(a), 0))
        h = height * rng.uniform(0.80, 1.0) if s else height
        r = h * rng.uniform(0.0095, 0.0125)
        lean = (0.10 if stems > 1 else 0.03) * h * rng.uniform(0.6, 1.3)
        foot = out * (0.16 if stems > 1 else 0.0)
        stem, radii = [], []
        for k in range(9):
            f = k / 8
            stem.append(foot + out * lean * f ** 1.4 + Vector((rng.uniform(-0.05, 0.05), rng.uniform(-0.05, 0.05), h * f - (0.25 if k == 0 else 0))))
            radii.append(max(0.008, r * (1 + 0.5 * math.exp(-f * 18)) * (1 - f) ** 0.75))
        t.tube(stem, radii, 8, (1.0, 1.0, 1.0))
        n = 17
        for k in range(n):
            f = 0.30 + 0.66 * (k + rng.random() * 0.6) / n
            i = min(7, int(f * 8))
            p = stem[i].lerp(stem[i + 1], f * 8 - i)
            b = k * 2.39996 + rng.uniform(-0.4, 0.4)
            reach = h * 0.20 * (1.12 - f) ** 0.6 * rng.uniform(0.8, 1.2)
            d = Vector((math.cos(b), math.sin(b), rng.uniform(0.75, 1.25))).normalized()
            mid = p + d * reach * 0.6
            end = mid + (d + Vector((0, 0, -0.75))).normalized() * reach * 0.5
            t.tube([p, mid, end], [r * 0.34 * (1.1 - f), r * 0.18 * (1.1 - f), 0.005], 4, (0.42, 0.34, 0.30))
            for j in range(3 + int(reach * 1.6)):
                s2 = rng.uniform(0.35, 1.0)
                q = p.lerp(mid, s2 / 0.6) if s2 < 0.6 else mid.lerp(end, (s2 - 0.6) / 0.4)
                w = (d * 0.5 + Vector((rng.uniform(-0.8, 0.8), rng.uniform(-0.8, 0.8), rng.uniform(-0.7, 0.5)))).normalized()
                t.bough("birch", q, w, rng.uniform(0.75, 1.15), rng.uniform(0.75, 1.1), 0.35)
    return t


def forest(seed, height, kind, crown=0.55):
    """A maple or oak grown among others: tall and slim, bare below, its leaves held high. Few limbs, for a whole wood of them."""
    t = Tree(seed)
    rng = t.rng
    r = height * 0.0150
    bend = Vector((rng.uniform(-0.5, 0.5), rng.uniform(-0.5, 0.5), 0))
    stem, radii = [], []
    for k in range(8):
        f = k / 7
        stem.append(bend * math.sin(f * 2.6) + Vector((rng.uniform(-0.07, 0.07), rng.uniform(-0.07, 0.07), height * 0.94 * f - (0.3 if k == 0 else 0))))
        radii.append(max(0.012, r * (1 + 0.45 * math.exp(-f * 14)) * (1 - f) ** 0.7))
    t.tube(stem, radii, 7)
    low = height * (1 - crown)
    t.heart, t.reach = Vector((bend.x * 0.6, bend.y * 0.6, low + (height - low) * 0.45)), height * crown * 0.62

    def at(z):
        f = max(0.0, min(0.9999, z / (height * 0.94))) * 7
        i = int(f)
        return stem[i].lerp(stem[i + 1], f - i)
    n = 12
    for k in range(n):
        f = (k + rng.random() * 0.6) / n
        z = low - height * 0.05 + (height * 0.96 - low) * f
        a = k * 2.39996 + rng.uniform(-0.35, 0.35)
        reach = height * 0.30 * math.sin(math.pi * min(0.97, 0.22 + 0.78 * f)) ** 0.7 * rng.uniform(0.75, 1.15)
        d = Vector((math.cos(a), math.sin(a), rng.uniform(0.55, 1.0) + 0.5 * f)).normalized()
        p = at(z)
        mid = p + d * reach * 0.55
        end = mid + (d + Vector((rng.uniform(-0.3, 0.3), rng.uniform(-0.3, 0.3), 0.25))).normalized() * reach * 0.5
        t.tube([p, mid, end], [r * 0.42 * (1.1 - f), r * 0.22 * (1.1 - f), 0.008], 4)
        for j in range(4 + int(reach * 2.6)):
            s2 = 0.30 + 0.70 * rng.random() ** 0.8
            q = p.lerp(mid, s2 / 0.55) if s2 < 0.55 else mid.lerp(end, min(1.0, (s2 - 0.55) / 0.45))
            q = q + Vector((rng.uniform(-0.35, 0.35), rng.uniform(-0.35, 0.35), rng.uniform(-0.15, 0.35)))
            w = (d * 0.8 + Vector((rng.uniform(-0.9, 0.9), rng.uniform(-0.9, 0.9), rng.uniform(-0.45, 0.6)))).normalized()
            size = rng.uniform(1.15, 1.6)
            t.bough(kind, q - w * 0.25, w, size, size * rng.uniform(0.9, 1.05), 0.2)
    for k in range(4):
        a = math.tau * k / 4
        t.bough(kind, stem[-1] - Vector((0, 0, 0.5)), Vector((math.cos(a) * 0.6, math.sin(a) * 0.6, 1)), 1.3, 1.25)
    return t


def sapling(seed, height, kind):
    """A young tree at the edge of the wood: a whip with a few sprays."""
    t = Tree(seed)
    rng = t.rng
    t.heart, t.reach = Vector((0, 0, height * 0.55)), height * 0.5
    tip = Vector((rng.uniform(-0.3, 0.3), rng.uniform(-0.3, 0.3), height))
    mid = tip * 0.5 + Vector((rng.uniform(-0.08, 0.08), rng.uniform(-0.08, 0.08), 0))
    t.tube([Vector((0, 0, -0.15)), mid, tip], [0.022, 0.013, 0.004], 5)
    n = int(6 + height * 4)
    for k in range(n):
        f = 0.22 + 0.76 * k / n
        p = (mid * (f * 2)) if f < 0.5 else mid.lerp(tip, f * 2 - 1)
        a = k * 2.39996
        d = Vector((math.cos(a), math.sin(a), rng.uniform(0.25, 0.8))).normalized()
        size = height * 0.36 * (1.15 - f) + 0.22
        t.bough(kind, p, d, size, size * rng.uniform(0.85, 1.05), 0.25, rng.uniform(-0.6, 0.6))
    t.bough(kind, tip - Vector((0, 0, 0.25)), Vector((0, 0, 1)), 0.5, 0.5)
    return t


def bush(seed, height, kind):
    """A thicket of stems from one root."""
    t = Tree(seed)
    rng = t.rng
    t.heart, t.reach = Vector((0, 0, height * 0.35)), height * 0.8
    for k in range(9):
        a = k * 2.39996
        out = Vector((math.cos(a), math.sin(a), 0))
        lean = 0.15 + 0.65 * k / 9
        tip = out * height * lean + Vector((0, 0, height * rng.uniform(0.75, 1.0) * (1.05 - 0.35 * lean)))
        t.tube([out * 0.06 + Vector((0, 0, -0.1)), tip * 0.55 + Vector((0, 0, height * 0.08)), tip], [0.014, 0.010, 0.004], 4)
        for j in range(4):
            f = 0.4 + 0.6 * j / 3
            d = (out * rng.uniform(0.2, 1.0) + Vector((rng.uniform(-0.5, 0.5), rng.uniform(-0.5, 0.5), rng.uniform(0.3, 1.0)))).normalized()
            size = height * rng.uniform(0.42, 0.60)
            t.bough(kind, tip * f, d, size, size, 0.2)
    return t


TREES = {
    "pine_a": lambda: pine(11, 11.8),
    "pine_b": lambda: pine(12, 10.4),
    "pine_c": lambda: pine(17, 12.8),
    "hemlock_a": lambda: hemlock(21, 10.6),
    "hemlock_b": lambda: hemlock(22, 8.6, 1.12),
    "hemlock_c": lambda: hemlock(23, 3.4, 1.35),
    "maple_red": lambda: leafy(3, "spread", 8.6, "maple_red", 2.1, 1.12),
    "maple_gold": lambda: leafy(8, "leader", 9.0, "maple_gold", 1.9, 1.12),
    "oak_a": lambda: leafy(6, "spread", 9.2, "oak", 2.0, 1.12),
    "oak_b": lambda: leafy(14, "leader", 9.6, "oak", 1.7, 1.12),
    "wood_oak": lambda: forest(61, 11.6, "oak"),
    "wood_maple": lambda: forest(62, 12.4, "maple_gold"),
    "wood_red": lambda: forest(63, 10.8, "maple_red", 0.62),
    "birch_a": lambda: birch(31, 9.4, 3),
    "birch_b": lambda: birch(32, 8.6, 1),
    "sapling_gold": lambda: sapling(41, 2.6, "maple_gold"),
    "sapling_birch": lambda: sapling(42, 3.1, "birch"),
    "sapling_oak": lambda: sapling(43, 1.9, "oak"),
    "bush_red": lambda: bush(51, 1.35, "maple_red"),
    "bush_oak": lambda: bush(52, 1.1, "oak"),
    "bush_gold": lambda: bush(53, 1.5, "birch"),
}


# --- Out --------------------------------------------------------------------------------------

def material(name):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    return m


def to_object(name, t, mats):
    mb = t.mb
    me = bpy.data.meshes.new(name)
    me.from_pydata([tuple(v) for v in mb.verts], [], mb.faces)
    names = sorted(set(mb.mats))
    for n in names:
        me.materials.append(mats[n])
    uv = me.uv_layers.new(name="UVMap")
    col = me.color_attributes.new(name="Color", type="FLOAT_COLOR", domain="CORNER")
    li = 0
    for fi, poly in enumerate(me.polygons):
        poly.material_index = names.index(mb.mats[fi])
        poly.use_smooth = True
        for k in range(len(mb.faces[fi])):
            uv.data[li].uv = mb.uvs[fi][k]
            col.data[li].color = mb.cols[fi][k]
            li += 1
    # weld the bark so it is smooth; the leaves get normals that point away from the heart of the crown
    import bmesh
    bm = bmesh.new()
    bm.from_mesh(me)
    wood = [i for i, n in enumerate(names) if n != "foliage"]
    vs = {v for f in bm.faces if f.material_index in wood for v in f.verts}
    bmesh.ops.remove_doubles(bm, verts=list(vs), dist=0.0004)
    bm.to_mesh(me)
    bm.free()
    leaf = names.index("foliage")
    normals = [None] * len(me.loops)
    for poly in me.polygons:
        for li in poly.loop_indices:
            vi = me.loops[li].vertex_index
            if poly.material_index == leaf:
                away = (me.vertices[vi].co - t.heart)
                away.z = away.z * 0.9 + t.reach * 0.25
                flat = poly.normal if poly.normal.dot(away) > 0 else -poly.normal
                normals[li] = (away.normalized() * 0.75 + flat * 0.35).normalized()
            else:
                normals[li] = me.corner_normals[li].vector.copy()
    me.normals_split_custom_set(normals)
    o = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(o)
    return o


def emission(m, image):
    """For the pictures of the far trees: the plain colour, darker deep in the crown."""
    nt = m.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    emit = nt.nodes.new("ShaderNodeEmission")
    vc = nt.nodes.new("ShaderNodeVertexColor")
    vc.layer_name = "Color"
    tex = nt.nodes.new("ShaderNodeTexImage")
    tex.image = image
    mul = nt.nodes.new("ShaderNodeVectorMath")
    mul.operation = "MULTIPLY"
    nt.links.new(tex.outputs["Color"], mul.inputs[0])
    nt.links.new(vc.outputs["Color"], mul.inputs[1])
    deep = nt.nodes.new("ShaderNodeVectorMath")
    deep.operation = "SCALE"
    ramp = nt.nodes.new("ShaderNodeMapRange")
    ramp.inputs["To Min"].default_value = 0.40 if m.name == "foliage" else 0.85
    ramp.inputs["To Max"].default_value = 1.0
    nt.links.new(vc.outputs["Alpha"], ramp.inputs["Value"])
    nt.links.new(ramp.outputs[0], deep.inputs["Scale"])
    nt.links.new(mul.outputs[0], deep.inputs[0])
    nt.links.new(deep.outputs[0], emit.inputs["Color"])
    if m.name == "foliage":
        clear = nt.nodes.new("ShaderNodeBsdfTransparent")
        mix = nt.nodes.new("ShaderNodeMixShader")
        nt.links.new(tex.outputs["Alpha"], mix.inputs[0])
        nt.links.new(clear.outputs[0], mix.inputs[1])
        nt.links.new(emit.outputs[0], mix.inputs[2])
        nt.links.new(mix.outputs[0], out.inputs[0])
    else:
        nt.links.new(emit.outputs[0], out.inputs[0])


def pictures(objects, mats, info):
    """Every tree from the side into one sheet, for the trees too far off to be worth their leaves."""
    import numpy as np
    sc = bpy.context.scene
    sc.render.engine = "CYCLES"
    sc.cycles.samples = 24
    sc.cycles.use_denoising = False
    sc.cycles.transparent_max_bounces = 48
    sc.cycles.max_bounces = 1
    sc.render.film_transparent = True
    sc.render.resolution_x = sc.render.resolution_y = CARD
    sc.view_settings.view_transform = "Raw"
    sc.render.image_settings.file_format = "OPEN_EXR"
    sc.render.image_settings.color_mode = "RGBA"
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
    cam.data.type = "ORTHO"
    cam.data.clip_end = 100
    sc.collection.objects.link(cam)
    sc.camera = cam
    cam.rotation_euler = (math.pi / 2, 0, 0)                 # looks along +Y
    images = {"foliage": bpy.data.images.load(str(OUT / "foliage.png")),
              "bark": bpy.data.images.load(str(ROOT / "game/assets/town/textures/gen/bark_oak.png")),
              "birch_bark": bpy.data.images.load(str(OUT / "birch_bark.png"))}
    rows = (len(objects) + COLUMNS - 1) // COLUMNS
    sheet = np.zeros((rows * CARD, COLUMNS * CARD, 4), np.float32)
    tmp = Path(bpy.app.tempdir) / "card.exr"
    for n, m in mats.items():
        emission(m, images[n])
    for i, o in enumerate(objects):
        for q in objects:
            q.hide_render = q is not o
        size = info[o.name]["card"]
        cam.data.ortho_scale = size
        cam.location = (0, -50, size / 2 - 0.1)
        sc.render.filepath = str(tmp)
        bpy.ops.render.render(write_still=True)
        im = bpy.data.images.load(str(tmp))
        px = np.array(im.pixels[:], np.float32).reshape(CARD, CARD, 4)[::-1]
        bpy.data.images.remove(im)
        r, c = i // COLUMNS, i % COLUMNS
        sheet[r * CARD:(r + 1) * CARD, c * CARD:(c + 1) * CARD] = px
    # carry the colour out past the edges, so no far tree has a dark rim
    a = sheet[..., 3:4]
    rgb = np.where(a > 0.004, sheet[..., :3] / np.maximum(a, 0.004), 0.0)
    have = (a > 0.25).astype(np.float32)
    fill = rgb * have
    for _ in range(24):
        wide = np.zeros_like(fill)
        n = np.zeros_like(have)
        for dy, dx in ((0, 1), (0, -1), (1, 0), (-1, 0)):
            wide += np.roll(np.roll(fill, dy, 0), dx, 1)
            n += np.roll(np.roll(have, dy, 0), dx, 1)
        grow = (have < 0.5) & (n > 0)
        fill = np.where(grow, wide / np.maximum(n, 1), fill)
        have = np.where(grow, 1.0, have)
    fill = np.clip(fill, 0, 1)
    fill = np.where(fill <= 0.0031308, fill * 12.92, 1.055 * fill ** (1 / 2.4) - 0.055)
    out = np.concatenate([fill, np.clip(a, 0, 1)], -1)
    im = bpy.data.images.new("cards", sheet.shape[1], sheet.shape[0], alpha=True)
    im.colorspace_settings.name = "Non-Color"
    im.alpha_mode = "CHANNEL_PACKED"
    im.pixels.foreach_set(out[::-1].ravel())
    im.filepath_raw = str(OUT / "tree_cards.png")
    im.file_format = "PNG"
    im.save()


def main():
    only = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    bpy.ops.wm.read_homefile(use_empty=True)
    mats = {n: material(n) for n in ("bark", "birch_bark", "foliage")}
    info, objects = {}, []
    for i, (name, make) in enumerate(TREES.items()):
        if only and name not in only:
            continue
        t = make()
        o = to_object(name, t, mats)
        vs = [v.co for v in o.data.vertices]
        high = max(v.z for v in vs)
        wide = max(max(abs(v.x), abs(v.y)) for v in vs)
        tris = sum(len(p.vertices) - 2 for p in o.data.polygons)
        info[name] = {"height": round(high, 2), "radius": round(wide, 2), "card": round(max(high + 0.2, wide * 2 + 0.1), 2),
                      "cell": len(objects), "heart": round(t.heart.z, 2), "triangles": tris}
        objects.append(o)
        print("TREE", name, info[name], "cards", t.cards)
    pictures(objects, mats, info)
    if not only:
        (OUT / "trees.json").write_text(json.dumps({"columns": COLUMNS, "rows": (len(objects) + COLUMNS - 1) // COLUMNS, "trees": info}, indent=1) + "\n")
        for m in mats.values():
            m.node_tree.nodes.clear()
            b = m.node_tree.nodes.new("ShaderNodeBsdfPrincipled")
            out = m.node_tree.nodes.new("ShaderNodeOutputMaterial")
            m.node_tree.links.new(b.outputs[0], out.inputs[0])
        for o in bpy.data.objects:
            o.select_set(o in objects)
        bpy.ops.export_scene.gltf(filepath=str(OUT / "trees.glb"), use_selection=True, export_format="GLB", export_yup=True,
                                  export_vertex_color="ACTIVE", export_all_vertex_colors=True, export_active_vertex_color_when_no_material=True,
                                  export_materials="EXPORT", export_tangents=False)
        bpy.ops.wm.save_as_mainfile(filepath=str(HERE / "trees.blend"), compress=True, relative_remap=True)


main()
