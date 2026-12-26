"""The bus: a conventional school bus of the seventies, long hood, flat face.

One model for two of them. The yellow one has stood before the school since the
last class; the mill bought the other one second hand and painted it green for
its shift workers. What only one of them has is in the objects `opt_school` and
`opt_mill`. The door's leaves (`leaf_a`, `leaf_b`) turn on their hinges, and
there is room inside to walk from the driver to the back.
"""
import math

import bmesh
import bpy
from mathutils import Matrix, Vector

import build
from build import Car, smooth
from dress import flat, place

TAIL, COWL, NOSE = -4.55, 2.35, 3.95
HALF, SKIRT, FLOOR, SILL, HEAD, EAVE, TOP = 1.18, 0.52, 0.86, 1.62, 2.20, 2.27, 2.86
WALL = 0.045
DOOR = (1.40, 2.12)
ROWS = [-3.95 + 0.70 * i for i in range(7)]
SPEC = dict(length=(TAIL, NOSE), width=HALF * 2, axles=(-2.45, 3.02), arch=0.56, sill=SKIRT, wheel=0.46, tread=0.23, dual=0.27, bed=None, style="bus",
            top=((TAIL, TOP), (COWL, TOP)), side=((TAIL, TAIL, "paint"), (COWL, COWL, None)), roof=TOP, doors=((DOOR[1], "front"), (DOOR[0], "mid")), rows=1, tub=(TAIL, COWL))


class Bus(Car):
    def __init__(self, kind):
        build.KINDS["bus"] = SPEC
        super().__init__(kind)

    def block(self, name, lo, hi, mat, bevel=0.0, segments=2, **more):
        return self.box(name, lo, hi, mat, bevel, segments, warp=False, **more)

    # --- the box the children sit in -------------------------------------------------
    def ring(self, grow):
        """The section across the bus, `grow` metres outside the plain one."""
        pts = [(HALF + grow, SKIRT - grow), (HALF + grow, 1.0), (HALF + grow, EAVE - 0.03), (HALF + grow, EAVE)]
        for i in range(1, 13):
            a = i / 12 * math.pi / 2
            pts.append(((HALF + grow) * math.cos(a) ** 0.62, EAVE + (TOP + grow - EAVE) * math.sin(a) ** 0.80))
        return pts

    def tunnel(self, name, x0, x1, grow, floor, mat):
        bm = bmesh.new()
        half = [(y, max(z, floor)) for y, z in self.ring(grow)]
        full = half + [(-y, z) for y, z in reversed(half[:-1])]
        n = 24
        rows = [[bm.verts.new((x0 + (x1 - x0) * i / n, y, z)) for y, z in full] for i in range(n + 1)]
        for a, b in zip(rows, rows[1:]):
            for k in range(len(full)):
                bm.faces.new((a[k], a[(k + 1) % len(full)], b[(k + 1) % len(full)], b[k]))
        bm.faces.new(rows[0])
        bm.faces.new(rows[-1])
        return self.add(name, bm, mat, 30)

    def shell(self):
        body = self.tunnel("skin", TAIL, COWL, 0.0, 0.0, ["paint", "lining", "black", "under", "rubber"])
        self.cut(body, self.tunnel("room", TAIL + WALL, COWL - WALL, -WALL, FLOOR, "lining"))
        for x in (SPEC["axles"][0],):
            for s in (-1, 1):
                bm = bmesh.new()
                bmesh.ops.create_cone(bm, cap_ends=True, segments=40, radius1=0.56, radius2=0.56, depth=0.72,
                                      matrix=Matrix.Translation((x, s * 1.02, 0.46)) @ Matrix.Rotation(math.pi / 2, 4, "X"))
                self.cut(body, self.add("well", bm, "under"))
        # windows: a row down both sides, the driver's, the door, the two panes in front, the back
        self.windows = [(x - 0.30, x + 0.30) for x in (-4.09 + 0.70 * i for i in range(8))]
        for x0, x1 in self.windows:
            self.cut(body, self.block("hole", (x0, -1.4, SILL), (x1, 1.4, HEAD), "black", 0.035))
        self.cut(body, self.block("hole", (1.44, 0.9, SILL - 0.06), (2.14, 1.4, HEAD), "black", 0.035))
        self.cut(body, self.block("hole", (DOOR[0], -1.4, 0.40), (DOOR[1], -1.0, HEAD + 0.02), "black"))
        self.cut(body, self.block("hole", (DOOR[0], -1.125, 0.44), (DOOR[1], -0.68, FLOOR + 0.05), "rubber"))
        for s in (-1, 1):
            y0, y1 = sorted((s * 0.05, s * 1.04))
            self.cut(body, self.block("hole", (COWL - 0.2, y0, SILL + 0.02), (COWL + 0.2, y1, 2.28), "black", 0.05))
            y0, y1 = sorted((s * 0.50, s * 0.98))
            self.cut(body, self.block("hole", (TAIL - 0.2, y0, SILL), (TAIL + 0.2, y1, HEAD), "black", 0.04))
        self.cut(body, self.block("hole", (TAIL - 0.2, -0.27, SILL), (TAIL + 0.2, 0.27, HEAD), "black", 0.04))
        # two steps down to the street
        self.block("step", (DOOR[0], -1.17, 0.335), (DOOR[1], -0.90, 0.360), "rubber")
        self.block("step", (DOOR[0], -0.905, 0.335), (DOOR[1], -0.68, 0.610), "rubber")
        for y, z in ((-1.165, 0.447), (-0.900, 0.652), (-0.690, FLOOR + 0.002)):
            self.block("nosing", (DOOR[0] + 0.01, y - 0.004, z - 0.022), (DOOR[1] - 0.01, y + 0.03, z), "steel", 0.003, 1)
        self.block("aisle", (TAIL + 0.06, -0.31, FLOOR - 0.01), (DOOR[1], 0.31, FLOOR + 0.004), "rubber")
        self.block("mat", (TAIL + 0.06, -1.12, FLOOR - 0.01), (DOOR[0] - 0.02, 1.12, FLOOR + 0.002), "rubber")
        self.block("mat", (DOOR[0] - 0.02, -0.67, FLOOR - 0.01), (COWL - 0.06, 1.12, FLOOR + 0.002), "rubber")

    def glazing(self):
        mid = (SILL + HEAD) / 2
        for i, (x0, x1) in enumerate(self.windows + [(1.44, 2.14)]):
            for s in (-1, 1) if i < len(self.windows) else (1,):
                y = s * (HALF - 0.022)
                low = SILL if i < len(self.windows) else SILL - 0.06
                self.block("sash", (x0, y - 0.012, mid - 0.013), (x1, y + 0.012, mid + 0.013), "steel", 0.003, 1)
                for x in (x0, x1 - 0.018):
                    self.block("sash", (x, y - 0.010, low), (x + 0.018, y + 0.010, HEAD), "steel")
                # a few upper panes have been let down for air
                drop = {1: 0.10, 4: 0.18, 6: 0.05}.get(i, 0.0) if s > 0 else {2: 0.14, 5: 0.22}.get(i, 0.0)
                self.pane([(x0, y, low), (x1, y, low), (x1, y, mid), (x0, y, mid)], (0, s, 0))
                self.pane([(x0, y - s * 0.012, mid - drop), (x1, y - s * 0.012, mid - drop), (x1, y - s * 0.012, HEAD - drop), (x0, y - s * 0.012, HEAD - drop)], (0, s, 0))
        for s in (-1, 1):
            self.pane([(COWL - 0.02, s * 0.05, SILL + 0.02), (COWL - 0.02, s * 1.04, SILL + 0.02), (COWL - 0.02, s * 1.04, 2.28), (COWL - 0.02, s * 0.05, 2.28)], (1, 0, 0))
            self.pane([(TAIL + 0.02, s * 0.50, SILL), (TAIL + 0.02, s * 0.98, SILL), (TAIL + 0.02, s * 0.98, HEAD), (TAIL + 0.02, s * 0.50, HEAD)], (-1, 0, 0))
        self.pane([(TAIL + 0.02, -0.27, SILL), (TAIL + 0.02, 0.27, SILL), (TAIL + 0.02, 0.27, HEAD), (TAIL + 0.02, -0.27, HEAD)], (-1, 0, 0))

    def pane(self, corners, facing, name="pane"):
        bm = bmesh.new()
        f = bm.faces.new([bm.verts.new(c) for c in corners])
        f.normal_update()
        if f.normal.dot(Vector(facing)) < 0:
            f.normal_flip()
        return self.add(name, bm, "glass", 60, recalc=False)

    def trim(self):
        for z in (0.80, 1.20, 1.525):                            # rub rails, broken at the door
            for s in (-1, 1):
                x1 = COWL - 0.02 if s > 0 else DOOR[0] - 0.05
                lo, hi = sorted((s * (HALF - 0.005), s * (HALF + 0.014)))
                for a, b in ((TAIL + 0.03, SPEC["axles"][0] - 0.60), (SPEC["axles"][0] + 0.60, x1)) if z < 1.0 else ((TAIL + 0.03, x1),):
                    self.block("rail", (a, lo, z - 0.022), (b, hi, z + 0.022), "black", 0.006, 2)
        for s in (-1, 1):
            self.tube("gutter", [(TAIL + 0.05, s * (HALF - 0.004), HEAD + 0.055), (COWL - 0.03, s * (HALF - 0.004), HEAD + 0.055)], 0.013, "paint", 6)
        for i in range(9):                                       # the hoops of the frame show through the roof
            x = -4.44 + 0.70 * i + (0.0 if i < 8 else -0.1)
            pts = [(x, y * 1.003, z + 0.003) for y, z in self.ring(0.0)[3:]]
            self.tube("hoop", [(x, -y, z) for _, y, z in pts][:-1] + [(x, y, z) for _, y, z in reversed(pts)], 0.010, "paint", 5)
        # the emergency door in the back
        for y in (-0.36, 0.36):
            self.block("gap", (TAIL - 0.002, y - 0.004, 0.62), (TAIL + 0.01, y + 0.004, 2.32), "gap")
        for z in (0.62, 2.32):
            self.block("gap", (TAIL - 0.002, -0.36, z - 0.004), (TAIL + 0.01, 0.36, z + 0.004), "gap")
        self.tube("bolt", [(TAIL - 0.03, -0.30, 1.42), (TAIL - 0.035, -0.12, 1.42)], 0.012, "chrome", 8)
        self.block("bolt_foot", (TAIL - 0.03, -0.315, 1.39), (TAIL + 0.01, -0.285, 1.45), "chrome", 0.004, 1)
        self.block("bumper", (TAIL - 0.17, -1.16, 0.46), (TAIL - 0.02, 1.16, 0.70), "black", 0.02, 2)
        self.block("bumper", (NOSE + 0.02, -1.16, 0.46), (NOSE + 0.15, 1.16, 0.74), "black", 0.02, 2)
        for s in (-1, 1):
            self.block("horn_iron", (NOSE - 0.5, s * 0.42 - 0.05, 0.50), (NOSE + 0.05, s * 0.42 + 0.05, 0.66), "under")
        self.block("frame", (TAIL + 0.1, -0.50, 0.40), (NOSE - 0.2, 0.50, 0.60), "under")
        self.tube("exhaust", [(TAIL + 1.0, -0.62, 0.42), (TAIL - 0.10, -0.64, 0.40)], 0.045, "steel", 12)
        self.pose["exhaust"] = (TAIL - 0.12, -0.64, 0.40)
        self.tube("tank", [(-0.6, 0.86, 0.44), (0.5, 0.86, 0.44)], 0.20, "under", 14)
        for i, axle in enumerate(SPEC["axles"]):
            self.tube("axle", [(axle, -0.95, 0.46), (axle, 0.95, 0.46)], 0.06, "under", 8)
        # mirrors on their irons
        for s in (-1, 1):
            m = Vector((COWL + 0.10, s * 1.42, 1.86))
            for z in (1.62, 2.10):
                self.tube("iron", [(COWL - 0.03, s * (HALF - 0.02), z), m + Vector((-0.02, 0, (z - 1.86) * 0.55))], 0.009, "black", 6)
            self.block("mirror", (m.x - 0.02, m.y - 0.085, 1.70), (m.x + 0.03, m.y + 0.085, 2.02), "black", 0.015, 2)
            self.block("mirror_glass", (m.x - 0.0225, m.y - 0.072, 1.715), (m.x - 0.0200, m.y + 0.072, 2.005), "mirror")

    # --- the front ---------------------------------------------------------------------
    def hood(self):
        bm = bmesh.new()
        rings = []
        for i in range(17):
            t = i / 16
            x = COWL - 0.02 + (NOSE - 0.03 - COWL + 0.02) * t
            w = 0.92 - 0.15 * t - 0.05 * smooth(0.92, 1.0, t)
            top = 1.60 - 0.13 * t - 0.05 * smooth(0.90, 1.0, t)
            ring = [(x, -w, 0.78)]
            for k in range(17):
                a = math.pi * (1 - k / 16)
                c, d = math.cos(a), math.sin(a)
                ring.append((x, w * math.copysign(abs(c) ** 0.42, c), 1.02 + (top - 1.02) * d ** 0.42 + 0.03 * math.exp(-(c / 0.10) ** 2)))
            ring.append((x, w, 0.78))
            rings.append([bm.verts.new(p) for p in ring])
        for a, b in zip(rings, rings[1:]):
            for k in range(len(a) - 1):
                bm.faces.new((a[k], a[k + 1], b[k + 1], b[k]))
        bm.faces.new(rings[-1])
        bm.faces.new(rings[0])
        for k in range(len(rings) - 1):
            bm.faces.new((rings[k][0], rings[k + 1][0], rings[k + 1][-1], rings[k][-1]))
        nose = self.add("hood", bm, ["paint", "gap"], 32)
        self.cut(nose, self.block("mouth", (NOSE - 0.14, -0.50, 0.86), (NOSE + 0.2, 0.50, 1.36), "gap", 0.03))
        for i in range(13):
            y = -0.45 + 0.90 * i / 12
            self.block("bar", (NOSE - 0.075, y - 0.010, 0.865), (NOSE - 0.045, y + 0.010, 1.355), "chrome", 0.004, 1)
        for z in (0.865, 1.355):
            self.block("bar", (NOSE - 0.085, -0.50, z - 0.015), (NOSE - 0.028, 0.50, z + 0.015), "chrome", 0.006, 2)
        for s in (-1, 1):                                        # louvres and a catch on the hood's sides
            for k in range(6):
                x = 2.62 + k * 0.085
                y = s * (0.92 - 0.15 * (x - COWL) / 1.6)
                self.block("louvre", (x, min(y - s * 0.01, y + s * 0.012), 1.16), (x + 0.045, max(y - s * 0.01, y + s * 0.012), 1.38), "black", 0.004, 1)
        # fenders: a rounded shell over each front wheel
        for s in (-1, 1):
            lo, hi = sorted((s * 0.60, s * 1.13))
            f = self.block("fender", (COWL + 0.02, lo, 0.56), (NOSE - 0.02, hi, 1.18), "paint", 0.13, 6)
            f.data.materials.append(self.mat("under"))
            for v in f.data.vertices:
                v.co.z -= 0.12 * smooth(NOSE - 0.5, NOSE, v.co.x) * smooth(0.8, 1.1, v.co.z)
            bm = bmesh.new()
            bmesh.ops.create_cone(bm, cap_ends=True, segments=40, radius1=0.55, radius2=0.55, depth=0.9,
                                  matrix=Matrix.Translation((SPEC["axles"][1], s * 1.0, 0.46)) @ Matrix.Rotation(math.pi / 2, 4, "X"))
            self.cut(f, self.add("well", bm, "under"))
            # a round lamp in a chrome ring, the signal on top
            c = Vector((NOSE - 0.03, s * 0.87, 0.92))
            self.tube("ring", [c + Vector((-0.02, 0, 0)), c + Vector((0.022, 0, 0))], 0.125, "chrome", 28)
            bm = bmesh.new()
            bmesh.ops.create_uvsphere(bm, u_segments=20, v_segments=12, radius=0.105, matrix=Matrix.Translation(c + Vector((0.012, 0, 0))) @ Matrix.Diagonal((0.26, 1, 1, 1)))
            self.add("lamp", bm, "bulb", 60)
            bm = bmesh.new()
            bmesh.ops.create_uvsphere(bm, u_segments=20, v_segments=12, radius=0.112, matrix=Matrix.Translation(c + Vector((0.016, 0, 0))) @ Matrix.Diagonal((0.34, 1, 1, 1)))
            self.add("lens", bm, "lens", 60)
            side = "_l" if s > 0 else "_r"
            top = Vector((NOSE - 0.42, s * 0.87, 1.165))
            self.tube("signal_foot", [top + Vector((0, 0, -0.03)), top + Vector((0, 0, 0.03))], 0.02, "black", 8)
            self.tube("signal", [top + Vector((-0.03, 0, 0.075)), top + Vector((0.035, 0, 0.075))], 0.052, "amber" + side, 16)
            # behind: stop lamps, signals, the clear pair
            for y, z, r, mat in ((0.80, 1.36, 0.085, "tail" + side), (1.00, 1.36, 0.062, "amber" + side), (0.80, 1.16, 0.050, "reverse")):
                self.tube("lamp_rim", [(TAIL + 0.01, s * y, z), (TAIL - 0.018, s * y, z)], r + 0.012, "black", 20)
                self.tube("lamp_back", [(TAIL, s * y, z), (TAIL - 0.030, s * y, z)], r, mat, 20)
            for x in (TAIL + 0.35, 1.18):
                self.block("marker", (x - 0.05, min(s * HALF, s * (HALF + 0.012)), 2.235), (x + 0.05, max(s * HALF, s * (HALF + 0.012)), 2.265), ("tail" if x < 0 else "amber") + side, 0.004, 1)
        for y in (-0.16, 0.0, 0.16):
            self.block("marker", (COWL - 0.03, y - 0.04, 2.70), (COWL + 0.012, y + 0.04, 2.735), "amber_l" if y > 0 else "amber_r", 0.006, 1)
        self.pose["lamp"] = (NOSE + 0.03, 0.87, 0.92)
        self.block("cowl", (COWL - 0.02, -0.98, SILL - 0.06), (COWL + 0.07, 0.98, SILL - 0.005), "black", 0.012, 2)
        glass = lambda y, v: Vector((COWL + 0.012, y, SILL + 0.02 + 0.64 * v))
        self.wiper("l", glass, 0.12, 0.62)
        self.wiper("r", glass, -0.98, -0.48)
        self.plate(NOSE + 0.155, 0.60, 1)
        self.plate(TAIL - 0.002, 0.815, -1)

    # --- inside --------------------------------------------------------------------------
    def bench(self, x, y, w):
        back = Matrix.Rotation(math.radians(-9), 3, "Y")
        self.block("bench", (x - 0.20, y - w, FLOOR + 0.29), (x + 0.21, y + w, FLOOR + 0.43), "cloth", 0.045, 4)
        self.block("bench_back", (x - 0.275, y - w, FLOOR + 0.36), (x - 0.195, y + w, FLOOR + 0.97), "cloth", 0.038, 4, turn=back, about=(x - 0.23, y, FLOOR + 0.36))
        for d in (-1, 1):
            self.tube("bench_leg", [(x + 0.12, y + d * (w - 0.10), FLOOR), (x + 0.12, y + d * (w - 0.10), FLOOR + 0.30)], 0.013, "steel", 6)
            self.tube("bench_leg", [(x - 0.17, y + d * (w - 0.10), FLOOR), (x - 0.17, y + d * (w - 0.10), FLOOR + 0.30)], 0.013, "steel", 6)

    def inside(self):
        for x in ROWS:
            for s in (-1, 1):
                self.bench(x, s * 0.735, 0.385)
        # the driver's place
        x, y = 1.18, 0.62
        self.block("seat", (x - 0.22, y - 0.24, FLOOR + 0.36), (x + 0.24, y + 0.24, FLOOR + 0.49), "cloth", 0.05, 4)
        self.block("seat_back", (x - 0.30, y - 0.23, FLOOR + 0.44), (x - 0.20, y + 0.23, FLOOR + 1.02), "cloth", 0.045, 4, turn=Matrix.Rotation(math.radians(-12), 3, "Y"), about=(x - 0.25, y, FLOOR + 0.44))
        self.tube("seat_post", [(x, y, FLOOR), (x, y, FLOOR + 0.38)], 0.05, "steel", 10)
        self.block("board", (COWL - 0.34, -0.62, FLOOR + 0.34), (COWL - 0.05, 1.10, SILL - 0.02), "dash", 0.03, 3)
        self.block("board_low", (COWL - 0.20, -0.62, FLOOR), (COWL - 0.05, 1.10, FLOOR + 0.40), "lining")
        c = Vector((x + 0.62, y, FLOOR + 0.78))
        tilt = Matrix.Rotation(math.radians(-38), 3, "Y")
        first = len(self.parts)
        self.tube("steer_rim", [Vector((0.24 * math.cos(a), 0.24 * math.sin(a), 0)) for a in (k * math.tau / 32 for k in range(32))], 0.014, "dash", 8, closed=True)
        for a in (0.0, math.pi, -math.pi / 2):
            self.tube("steer_spoke", [Vector((0, 0, -0.03)), Vector((0.235 * math.cos(a), 0.235 * math.sin(a), 0))], 0.012, "dash", 6)
        self.tube("steer_boss", [Vector((0, 0, -0.05)), Vector((0, 0, -0.008))], 0.045, "dash", 14)
        self.alone("helm", first, Matrix.Translation(c) @ tilt.to_4x4())
        self.tube("steer_column", [c - tilt @ Vector((0, 0, 0.03)), Vector((x + 0.95, y, FLOOR + 0.02))], 0.028, "dash", 8)
        self.pose.update(seat=(x - 0.02, y, FLOOR + 0.49), hands=tuple(c))
        # the door's handle, a rail to hold, a panel behind the driver, first aid and the extinguisher
        self.tube("crank", [(1.70, 0.05, FLOOR), (1.72, 0.05, FLOOR + 0.62), (1.62, 0.05, FLOOR + 0.70)], 0.013, "chrome", 8)
        self.tube("rail_up", [(DOOR[0] - 0.06, -0.66, FLOOR), (DOOR[0] - 0.06, -0.66, 2.42)], 0.017, "chrome", 8)
        self.tube("rail_in", [(DOOR[0] - 0.06, -1.10, FLOOR + 0.62), (DOOR[0] - 0.06, -0.66, FLOOR + 0.62)], 0.014, "chrome", 8)
        self.block("modesty", (DOOR[0] - 0.075, -1.12, FLOOR + 0.04), (DOOR[0] - 0.045, -0.68, FLOOR + 0.58), "lining", 0.006, 1)
        self.tube("rail_up", [(0.78, 0.33, FLOOR), (0.78, 0.33, 2.55)], 0.017, "chrome", 8)
        self.block("modesty", (0.765, 0.35, FLOOR + 0.04), (0.795, 1.12, FLOOR + 0.62), "lining", 0.006, 1)
        self.tube("extinguisher", [(0.92, 1.02, FLOOR), (0.92, 1.02, FLOOR + 0.36)], 0.062, "red", 14)
        self.block("first_aid", (COWL - 0.17, 0.12, 2.36), (COWL - 0.05, 0.44, 2.54), "white", 0.012, 2)
        self.block("mirror_in", (COWL - 0.13, -0.42, 2.32), (COWL - 0.10, 0.06, 2.44), "mirror", 0.008, 1)
        for lamp_x in (-3.2, -0.9, 1.2):
            self.block("dome_lamp", (lamp_x - 0.14, -0.08, TOP - WALL - 0.035), (lamp_x + 0.14, 0.08, TOP - WALL + 0.01), "bulb", 0.012, 2)

    def door(self):
        w = (DOOR[1] - DOOR[0]) / 2
        for key, hinge, s in (("a", DOOR[0], 1), ("b", DOOR[1], -1)):
            first = len(self.parts)
            y0, y1 = -0.014, 0.014
            z0, z1 = 0.47, HEAD
            for a, b in ((0.0, 0.05), (w - 0.045, w - 0.004)):
                self.block("stile", (min(s * a, s * b), y0, z0), (max(s * a, s * b), y1, z1), "paint", 0.004, 1)
            for za, zb in ((z0, z0 + 0.16), (1.10, 1.17), (z1 - 0.05, z1)):
                self.block("rail", (min(s * 0.04, s * (w - 0.04)), y0, za), (max(s * 0.04, s * (w - 0.04)), y1, zb), "paint", 0.004, 1)
            for za, zb in ((z0 + 0.16, 1.10), (1.17, z1 - 0.05)):
                for side in (-1, 1):
                    self.pane([(s * 0.05, side * 0.002, za), (s * (w - 0.045), side * 0.002, za), (s * (w - 0.045), side * 0.002, zb), (s * 0.05, side * 0.002, zb)], (0, side, 0))
            self.block("edge", (min(s * (w - 0.006), s * (w + 0.002)), y0 - 0.004, z0), (max(s * (w - 0.006), s * (w + 0.002)), y1 + 0.004, z1), "rubber", 0.002, 1)
            self.alone("leaf_" + key, first, Matrix.Translation((hinge, -(HALF - 0.02), 0)))

    # --- the two of them -------------------------------------------------------------------
    def paint(self):
        wall = lambda x0, x1, z0, z1: (lambda u, v, s: Vector((x0 + (x1 - x0) * u, s * (HALF + 0.0025), z0 + (z1 - z0) * v)))
        first = len(self.parts)
        place(self, "schools", wall(-3.05, 0.55, 1.255, 1.475), n=2, m=1)
        place(self, "bus_no", wall(0.72, 1.02, 0.95, 1.05), n=1, m=1)
        for x, face in ((COWL + 0.003, 1), (TAIL - 0.003, -1)):
            flat(self, "school_bus", [(x, -face * 0.36, 2.395), (x, face * 0.36, 2.395), (x, face * 0.36, 2.535), (x, -face * 0.36, 2.535)], (face, 0, 0))
            for s in (-1, 1):
                self.block("lamp_board", (min(x, x + face * 0.012), min(s * 0.40, s * 0.80), 2.375), (max(x, x + face * 0.012), max(s * 0.40, s * 0.80), 2.555), "black", 0.01, 2)
                for y, mat in ((0.70, "red"), (0.50, "beacon")):
                    self.tube("flash", [(x, s * y, 2.465), (x + face * 0.035, s * y, 2.465)], 0.075, mat, 20)
        flat(self, "flash", [(TAIL - 0.003, 1.00, 0.96), (TAIL - 0.003, -1.00, 0.96), (TAIL - 0.003, -1.00, 1.085), (TAIL - 0.003, 1.00, 1.085)], (-1, 0, 0))
        flat(self, "emergency", [(TAIL - 0.004, 0.22, 2.235), (TAIL - 0.004, -0.22, 2.235), (TAIL - 0.004, -0.22, 2.290), (TAIL - 0.004, 0.22, 2.290)], (-1, 0, 0))
        # the stop sign, swung out as it was left
        c = Vector((1.14, HALF + 0.31, 1.36))
        for face in (-1, 1):
            flat(self, "stop", [(c.x + face * 0.006, c.y - face * 0.22, c.z - 0.22), (c.x + face * 0.006, c.y + face * 0.22, c.z - 0.22), (c.x + face * 0.006, c.y + face * 0.22, c.z + 0.22), (c.x + face * 0.006, c.y - face * 0.22, c.z + 0.22)], (face, 0, 0))
        for z in (-0.10, 0.10):
            self.tube("arm", [(c.x, HALF - 0.01, c.z + z), (c.x, c.y - 0.12, c.z + z)], 0.010, "black", 6)
        for z in (0.17, -0.17):
            self.tube("arm_lamp", [(c.x - 0.022, c.y, c.z + z), (c.x + 0.022, c.y, c.z + z)], 0.032, "red", 14)
        self.alone("opt_school", first)
        first = len(self.parts)
        place(self, "mills", wall(-3.05, 0.55, 1.255, 1.475), n=2, m=1)
        place(self, "crest", wall(0.68, 1.02, 0.845, 1.185), n=1, m=1)
        self.block("roll", (COWL - 0.02, -0.52, 2.36), (COWL + 0.035, 0.52, 2.535), "black", 0.012, 2)
        flat(self, "four", [(COWL + 0.0365, -0.49, 2.385), (COWL + 0.0365, 0.49, 2.385), (COWL + 0.0365, 0.49, 2.510), (COWL + 0.0365, -0.49, 2.510)], (1, 0, 0), "gauge")
        self.alone("opt_mill", first)

    def build(self):
        self.shell()
        self.glazing()
        self.trim()
        self.hood()
        self.inside()
        self.door()
        self.paint()
        body = self.join()
        wheels = self.wheels()
        for name, at in self.pose.items():
            e = bpy.data.objects.new("at_" + name, None)
            e.location = at
            bpy.context.scene.collection.objects.link(e)
        return body, wheels
