"""Joinery, bent tube, upholstery and turned profiles shared by the furniture.

Metres, Z up. The origin is at the back on the floor. The working side is
towards negative Y, so the front of the imported mesh looks along Godot +Z.
"""
from __future__ import annotations

from math import cos, pi, sin, tau
from mathutils import Euler, Matrix, Vector

from tk.core import MATS, MeshBuilder, mul

OAK = "home_oak"
NUT = "home_walnut"
PINE = "home_pine"
TWEED = "home_tweed"
CHECK = "home_check"
LINEN = "home_linen"
QUILT = "home_quilt"
GLASS = "home_glass"
BRASS = "home_brass"
STEEL = "home_steel"
PORCELAIN = "home_porcelain"
MILK = "home_milk"
PAPER = "home_paper"
PRINT = "home_print"
WASH = "home_wash"
SOFT = "home_soft"
DENIM = "home_denim"
INK = (0.026, 0.023, 0.022)
BONE = (0.88, 0.79, 0.62)
TEAL = (0.15, 0.32, 0.29)
WHITE = (1., 1., 1.)
PATINA = (0.63, 0.40, 0.12)
IRON = (0.23, 0.21, 0.19)
RUST = (0.43, 0.107, 0.05)
WALNUT = (0.68, 0.47, 0.36)

# Keys and UV repeats. Textures and material variants are shared with the
# existing game at run time. The GLB contains no external textures.
for name, repeat, rough, metal in (
        (OAK, 0.84, 0.44, 0), (NUT, 0.9, 0.38, 0), (PINE, 1.12, 0.59, 0),
        (TWEED, 0.53, 0.93, 0), (CHECK, 0.34, 0.84, 0), (LINEN, 0.61, 0.9, 0),
        (QUILT, 1.24, 0.88, 0), (GLASS, 0.7, 0.23, 0.19), (BRASS, 0.35, 0.34, 0.75),
        (STEEL, 0.63, 0.46, 0.64), (PORCELAIN, 0.49, 0.32, 0), (MILK, 0.23, 0.46, 0),
        (PAPER, 0.35, 0.78, 0), (PRINT, 1.0, 0.56, 0), (WASH, 1.14, 0.58, 0),
        (SOFT, 0.42, 0.81, 0), (DENIM, 0.46, 0.8, 0)):
    MATS[name] = dict(color=WHITE, tile=repeat, rough=rough, metal=metal,
                      two_sided=name in (TWEED, LINEN, QUILT, CHECK, DENIM, SOFT))


def signed(v, n):
    return (-1 if v < 0 else 1) * abs(v) ** n


class Piece(MeshBuilder):
    def put(self, piece, pos, angles=(0., 0., 0.)):
        self.extend(piece, Matrix.Translation(Vector(pos)) @ Euler(angles).to_matrix().to_4x4())

    def plank(self, x, y, z, w, d, h, mat=OAK, c=WHITE, *, grain=False):
        """Box from centre in XY, height from the bottom."""
        self.box((x - w / 2, y - d / 2, z), (x + w / 2, y + d / 2, z + h),
                 mat, color=c, rot=grain)

    def rod(self, start, end, r, mat=STEEL, c=IRON, sides=8, top=None):
        self.cylinder(start, Vector(end) - Vector(start), r, mat, sides, top, color=c)

    def curve(self, points, r, mat=STEEL, c=IRON, sides=7, closed=False):
        """Ring sweeps with a continuous tangent around an arched pull or a seam."""
        pts = list(map(Vector, points))
        last = len(pts) - 1
        rings = []
        for i, point in enumerate(pts):
            direction = pts[(i + 1) % len(pts)] - pts[i - 1]
            if i == 0 and not closed:
                direction = pts[1] - point
            if i == last and not closed:
                direction = point - pts[-2]
            direction.normalize()
            if not i:
                cross = direction.orthogonal()
            cross = (cross - direction * direction.dot(cross)).normalized()
            other = direction.cross(cross)
            rings.append([point + r * (cross * cos(tau * j / sides) + other * sin(tau * j / sides))
                          for j in range(sides)])
        for i in range(last + int(closed)):
            a, b = rings[i], rings[(i + 1) % len(pts)]
            for j in range(sides):
                self.quad(a[j - 1], a[j], b[j], b[j - 1], mat, color=c)

    def spun(self, x, y, z, profile, mat=PORCELAIN, c=WHITE, n=16, aspect=1.):
        """Lathe from (height, radius) pairs, including hollow mouths."""
        rings = []
        for h, radius in profile:
            rings.append([Vector((x + radius * cos(tau * j / n), y + radius * aspect * sin(tau * j / n),
                                  z + h)) for j in range(n)])
        for i, (low, high) in enumerate(zip(rings, rings[1:])):
            for j in range(n):
                points = [low[j - 1], low[j], high[j], high[j - 1]]
                if profile[i][1] == 0:
                    points.pop(0)
                if profile[i + 1][1] == 0:
                    points.pop()
                self.face(points, mat, color=c)

    def pad(self, pos, size, mat=LINEN, c=WHITE, power=0.33, n=20, rows=8, angles=(0, 0, 0),
            sag=0., seam=False):
        """A slightly creased, stuffed superellipsoid with optional piping."""
        p = Piece()
        w, d, h = size
        side = []
        for j in range(rows + 1):
            theta = pi * (j / rows - 0.5)
            ht = signed(sin(theta), power)
            radius = 0 if j in (0, rows) else signed(cos(theta), power)
            row = []
            for i in range(n):
                a = tau * i / n
                u = signed(cos(a), power) * radius
                v = signed(sin(a), power) * radius
                crease = ((1 - u * u) * (1 - v * v)) ** 2
                z = h * ht * 0.5 - sag * crease + h * 0.016 * sin(12 * u - 5 * v) * abs(ht)
                row.append(Vector((u * w / 2, v * d / 2, z)))
            side.append(row)
        for j, (a, b) in enumerate(zip(side, side[1:])):
            for i in range(n):
                pts = [a[i - 1], a[i], b[i], b[i - 1]]
                if j == 0:
                    pts.pop(0)
                if j == rows - 1:
                    pts.pop()
                col = mul(c, min(1., 0.57 + j / rows * 0.88))
                p.face(pts, mat, color=col)
        if seam:
            p.curve(side[rows // 2], 0.0045, mat, mul(c, 0.62), 5, True)
        self.put(p, pos, angles)

    def pull(self, x, y, z, span=0.089, upright=False, mat=BRASS, c=PATINA):
        points = [(u, -sin(pi * j / 6) ** 0.45 * 0.027, 0)
                  for j, u in enumerate([-span / 2 + span * i / 6 for i in range(7)])]
        self.curve([(x, y + v, z + u) if upright else (x + u, y + v, z) for u, v, _ in points],
                   0.005, mat, c)
        for end in (-span / 2, span / 2):
            base = (x, y, z + end) if upright else (x + end, y, z)
            self.cylinder(base, (0, -0.006, 0), 0.012, mat, 8, color=c)

    def door(self, x, y, z, w, h, mat=OAK, c=WHITE, grip=0, frame=True):
        self.plank(x, y + 0.012, z, w - 0.005, 0.024, h - 0.005, mat, c, grain=True)
        if frame:
            self.plank(x, y, z + 0.026, w - 0.054, 0.013, h - 0.057, mat, mul(c, 0.73), grain=True)
            self.plank(x, y - 0.0065, z + 0.031, w - 0.064, 0.012, h - 0.067, mat, c, grain=True)
        self.pull(x + grip * (w * 0.5 - 0.052), y, z + min(1.02, h * 0.5), upright=bool(grip))

    def legs(self, w, d, z, rad=0.025, mat=NUT, c=WALNUT, spread=0.03):
        for sx in (-1, 1):
            for sy in (-1, 1):
                x = sx * w / 2
                y = -d / 2 + sy * (d / 2 - 0.04)
                self.rod((x + spread * sx, y + spread * sy, 0), (x, y, z), rad * 0.7, mat, c, 8, rad)
