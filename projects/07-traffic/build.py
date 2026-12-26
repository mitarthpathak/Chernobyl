"""The cars of the town: a sedan, a wagon, a hatchback, a pickup, a van, and what
is made out of them for work: a police cruiser and a tow truck. bus.py builds
the bus with the same tools.

    python3 projects/07-traffic/liveries.py                      # the lettering first
    blender -b --python projects/07-traffic/build.py             # all of them
    blender -b --python projects/07-traffic/build.py -- sedan    # one

No real make, no badges. Writes game/assets/cars/<kind>.glb and keeps the
scene in projects/07-traffic/<kind>.blend.

The bodywork is one closed skin lofted along the car. The cabin, the wheel
wells, the lamp pockets, the grille opening and the pickup's bed are cut out of
it, so there is depth behind every opening. The pillars and the glass are a
grid whose lines run along the window edges. Doors, hood and trunk are drawn
by their shut lines, laid on the skin.

Axes: +X forward, +Y left, +Z up, the origin on the road under the middle.
Vertex colour: red is where road dirt gathers, green is ambient occlusion.
Wheels are their own objects (wheel_fl, _fr, _rl, _rr), centred on the hub.
So are the two wipers and the steering wheel (`helm`): each turns about its own
upright axis. Lamps on the left and right have materials of their own
(tail_l, tail_r, amber_l, amber_r), so that a car can signal.
"""

import math
import random
import sys
from pathlib import Path

import bmesh
import bpy
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree

sys.path.insert(0, str(Path(__file__).resolve().parent))
sys.modules.setdefault("build", sys.modules[__name__])   # bus.py says `from build import Car`, whoever started this
from dress import dress                                  # noqa: E402  what a car carries for its work

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
OUT = ROOT / "game/assets/cars"
SIGNS = OUT / "liveries.png"                                     # liveries.py; the .glb only keeps the material's name

WHEEL = 0.318
TREAD = 0.20

# x knots -> height of the skin's top edge, tail to nose
SEDAN = dict(
    length=(-2.36, 2.32), width=1.80, axles=(-1.29, 1.42), arch=0.375, sill=0.205,
    top=((-2.36, 0.915), (-2.24, 0.965), (-1.75, 1.0), (-1.0, 0.985), (0.0, 0.962), (0.95, 0.94), (1.6, 0.872), (2.12, 0.785), (2.32, 0.715)),
    # the side of the cabin, tail to nose: (x at the belt, x at the roof rail, what starts here)
    side=((-1.80, -1.13, "paint"), (-1.42, -0.93, "seal"), (-1.40, -0.915, "glass"), (-1.05, -0.80, "seal"), (-1.02, -0.785, "glass"),
          (-0.305, -0.325, "seal"), (-0.285, -0.305, "pillar"), (-0.205, -0.225, "seal"), (-0.185, -0.205, "glass"), (0.785, 0.17, "seal"),
          (0.81, 0.185, "paint"), (0.93, 0.27, None)),
    roof=1.425, doors=((0.83, "front"), (-0.245, "mid"), (-1.10, "rear")), rows=2, bed=None, tub=(-1.30, 0.90))
WAGON = dict(SEDAN,
    length=(-2.42, 2.32), roof=1.455,
    top=((-2.42, 0.93), (-2.30, 0.985), (-1.75, 1.0), (-1.0, 0.985), (0.0, 0.962), (0.95, 0.94), (1.6, 0.872), (2.12, 0.785), (2.32, 0.715)),
    side=((-2.36, -2.06, "paint"), (-2.20, -1.95, "seal"), (-2.18, -1.935, "glass"), (-1.31, -1.21, "seal"), (-1.29, -1.19, "pillar"),
          (-1.21, -1.12, "seal"), (-1.19, -1.10, "glass"), (-0.305, -0.325, "seal"), (-0.285, -0.305, "pillar"), (-0.205, -0.225, "seal"),
          (-0.185, -0.205, "glass"), (0.785, 0.17, "seal"), (0.81, 0.185, "paint"), (0.93, 0.27, None)),
    tub=(-2.12, 0.90))
PICKUP = dict(
    length=(-2.62, 2.42), width=1.90, axles=(-1.56, 1.52), arch=0.41, sill=0.30, lift=0.055,
    top=((-2.62, 1.03), (-2.55, 1.05), (-1.2, 1.055), (-0.6, 1.06), (0.2, 1.06), (0.9, 1.055), (1.6, 1.01), (2.2, 0.955), (2.42, 0.90)),
    side=((-0.72, -0.56, "paint"), (-0.60, -0.47, "seal"), (-0.58, -0.455, "glass"), (0.72, 0.27, "seal"), (0.745, 0.285, "paint"), (0.88, 0.37, None)),
    roof=1.68, doors=((0.80, "front"), (-0.52, "mid")), rows=1, bed=(-2.45, -0.83), tub=(-0.62, 0.86))
HATCH = dict(
    length=(-1.93, 1.98), width=1.66, axles=(-1.16, 1.24), arch=0.345, sill=0.195, wheel=0.288, front=0.80, back=-0.75, seat=-0.10,
    top=((-1.93, 0.90), (-1.82, 0.945), (-1.3, 0.965), (-0.6, 0.955), (0.1, 0.94), (0.8, 0.915), (1.35, 0.855), (1.80, 0.78), (1.98, 0.70)),
    side=((-1.80, -1.42, "paint"), (-1.60, -1.27, "seal"), (-1.58, -1.255, "glass"), (-0.62, -0.60, "seal"), (-0.60, -0.58, "pillar"),
          (-0.52, -0.50, "seal"), (-0.50, -0.48, "glass"), (0.66, 0.10, "seal"), (0.685, 0.115, "paint"), (0.80, 0.20, None)),
    roof=1.40, doors=((0.71, "front"), (-0.56, "mid")), rows=2, bed=None, tub=(-1.55, 0.78))
VAN = dict(
    length=(-2.66, 2.46), width=1.98, axles=(-1.62, 1.74), arch=0.40, sill=0.31, lift=0.05, tumble=0.115, front=1.62, back=-2.2, seat=0.62,
    top=((-2.66, 1.05), (-2.55, 1.065), (-1.2, 1.07), (0.6, 1.07), (1.2, 1.065), (1.75, 1.04), (2.2, 0.985), (2.46, 0.915)),
    side=((-2.635, -2.565, "paint"), (0.40, 0.39, "seal"), (0.42, 0.41, "glass"), (1.42, 0.93, "seal"), (1.445, 0.945, "paint"), (1.58, 1.03, None)),
    roof=2.06, doors=((1.49, "front"), (0.33, "mid")), rows=1, bed=None, tub=(-2.45, 1.52))
KINDS = {"sedan": SEDAN, "wagon": WAGON, "pickup": PICKUP, "hatch": HATCH, "van": VAN,
         "cruiser": dict(SEDAN, style="sedan"), "tow": dict(PICKUP, style="pickup")}
SWEEP = math.radians(82)                 # what the wipers cover; street_car.gd knows it too


def smooth(a, b, x):
    t = min(max((x - a) / (b - a), 0.0), 1.0)
    return t * t * (3 - 2 * t)


def curve(knots, x):
    """A monotone cubic through (x, value) knots."""
    if x <= knots[0][0]:
        return knots[0][1]
    if x >= knots[-1][0]:
        return knots[-1][1]
    n = len(knots)
    slope = [(knots[i + 1][1] - knots[i][1]) / (knots[i + 1][0] - knots[i][0]) for i in range(n - 1)]
    tan = [slope[0]] + [0.0 if slope[i - 1] * slope[i] <= 0 else 2 / (1 / slope[i - 1] + 1 / slope[i]) for i in range(1, n - 1)] + [slope[-1]]
    for i in range(n - 1):
        x0, y0 = knots[i][:2]
        x1, y1 = knots[i + 1][:2]
        if x <= x1:
            h = x1 - x0
            t = (x - x0) / h
            return (y0 * (2 * t**3 - 3 * t**2 + 1) + tan[i] * h * (t**3 - 2 * t**2 + t)
                    + y1 * (-2 * t**3 + 3 * t**2) + tan[i + 1] * h * (t**3 - t**2))


class Car:
    def __init__(self, kind):
        self.kind = kind
        self.s = KINDS[kind]
        self.style = self.s.get("style", kind)
        self.wheel = self.s.get("wheel", WHEEL)
        self.lift = self.s.get("lift", 0.0)
        self.tail, self.nose = self.s["length"]
        self.half = self.s["width"] / 2
        self.parts = []
        self.loose = []                                          # what the game moves by itself
        self.k = min(self.half / 0.90, 1.0)
        self.tall = self.style in ("pickup", "van")
        self.pose = {}
        self.mats = {}

    # --- the skin's shape ----------------------------------------------------
    def top(self, x):
        return curve(self.s["top"], x)

    def plan(self, x):
        """Half width at the widest line: straight flanks, drawn in at both ends."""
        a, b = self.s.get("front", 0.95), self.s.get("back", -0.95)
        front = max(0.0, x - a) / (self.nose - a)
        back = max(0.0, b - x) / (b - self.tail)
        return self.half * (1 - 0.085 * front**2.4 - (0.065 if self.style != "van" else 0.012) * back**2.6)

    def side(self, x, z):
        """y of the flank at height z: full at the waist, tucked under and in above."""
        w, waist = self.plan(x), 0.60 + self.lift * 2
        if z < waist:
            y = w * (1 - 0.075 * ((waist - z) / (waist - 0.16)) ** 2.2)
        else:
            y = w * (1 - 0.052 * ((z - waist) / 0.42) ** 1.8)
        y += 0.007 * (1 - smooth(0.0, 0.05, z - (self.top(x) - 0.17)))       # the crease below the windows
        return y

    def pinch(self, x):
        """How far the skin has rounded in, this close to an end."""
        r = 0.05
        t = r - min(self.nose - x, x - self.tail)
        return r - math.sqrt(max(r * r - max(t, 0.0) ** 2, 0.0))

    def bow(self, p):
        """Ends that curve in plan and lean back, instead of sawn-off ones."""
        x, y, z = p
        f = smooth(self.nose - 0.55, self.nose, x)
        b = smooth(self.tail + 0.55, self.tail, x)
        q = min(abs(y) / self.half, 1.0)
        x -= f * (0.15 * q**2.6 + 0.10 * (z - 0.55))
        x += b * ((0.15 if self.style != "van" else 0.035) * q**2.6 + (0.02 if self.tall else 0.09) * (z - 0.60))
        return Vector((x, y, z))

    # --- materials and parts -----------------------------------------------------
    def mat(self, name):
        if name not in self.mats:
            m = bpy.data.materials.new(name)
            base = name.rsplit("_", 1)[0] if name.endswith(("_l", "_r")) else name
            looks = {
                "paint": ((0.10, 0.17, 0.20), 0.35, 0.28), "glass": ((0.03, 0.04, 0.04), 0.0, 0.05), "black": ((0.018, 0.018, 0.018), 0.0, 0.62),
                "chrome": ((0.72, 0.72, 0.72), 1.0, 0.16), "mirror": ((0.80, 0.82, 0.83), 1.0, 0.04), "gap": ((0.004, 0.004, 0.004), 0.0, 0.9), "under": ((0.012, 0.011, 0.010), 0.0, 0.95),
                "cloth": ((0.115, 0.105, 0.10), 0.0, 0.92), "dash": ((0.035, 0.034, 0.034), 0.0, 0.7), "tyre": ((0.016, 0.016, 0.016), 0.0, 0.88),
                "steel": ((0.38, 0.38, 0.38), 0.85, 0.42), "lens": ((0.85, 0.88, 0.9), 0.0, 0.06), "bulb": ((1, 0.93, 0.8), 0.0, 0.3),
                "tail": ((0.30, 0.006, 0.006), 0.0, 0.12), "amber": ((0.75, 0.22, 0.01), 0.0, 0.15), "reverse": ((0.75, 0.75, 0.72), 0.0, 0.15),
                "plate": ((0.75, 0.75, 0.70), 0.0, 0.5), "sign": ((0.8, 0.8, 0.8), 0.0, 0.45), "white": ((0.8, 0.8, 0.78), 0.0, 0.4),
                "red": ((0.5, 0.01, 0.01), 0.0, 0.12), "blue": ((0.01, 0.03, 0.55), 0.0, 0.12), "beacon": ((0.85, 0.32, 0.01), 0.0, 0.12),
                "lining": ((0.42, 0.47, 0.40), 0.0, 0.6), "gauge": ((0.5, 0.5, 0.5), 0.0, 0.5), "rubber": ((0.03, 0.03, 0.03), 0.0, 0.8), "deck": ((0.09, 0.09, 0.09), 0.3, 0.75), "yellow": ((0.75, 0.46, 0.02), 0.0, 0.5),
            }[base]
            p = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
            p.inputs["Base Color"].default_value = (*looks[0], 1)
            p.inputs["Metallic"].default_value = looks[1]
            p.inputs["Roughness"].default_value = looks[2]
            if name in ("glass", "lens"):
                p.inputs["Alpha"].default_value = 0.35
            if name in ("sign", "gauge") and SIGNS.exists():
                nodes = m.node_tree.nodes
                pic = nodes.new("ShaderNodeTexImage")
                pic.image = bpy.data.images.load(str(SIGNS), check_existing=True)
                m.node_tree.links.new(pic.outputs[0], p.inputs["Base Color"])
                m.node_tree.links.new(pic.outputs[1], p.inputs["Alpha"])
            m.use_backface_culling = True
            self.mats[name] = m
        return self.mats[name]

    def add(self, name, bm, mats, angle=35.0, recalc=True):
        if recalc:
            bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        me = bpy.data.meshes.new(name)
        bm.to_mesh(me)
        bm.free()
        for m in ([mats] if isinstance(mats, str) else mats):
            me.materials.append(self.mat(m))
        ob = bpy.data.objects.new(name, me)
        bpy.context.scene.collection.objects.link(ob)
        for p in me.polygons:
            p.use_smooth = True
        me.set_sharp_from_angle(angle=math.radians(angle))
        ob["sharp"] = angle
        self.parts.append(ob)
        return ob

    def box(self, name, lo, hi, mat, bevel=0.0, segments=3, warp=True, turn=None, about=None):
        bm = bmesh.new()
        bmesh.ops.create_cube(bm, size=1.0)
        c = [(a + b) / 2 for a, b in zip(lo, hi)]
        d = [b - a for a, b in zip(lo, hi)]
        for v in bm.verts:
            v.co = Vector((c[i] + v.co[i] * d[i] for i in range(3)))
        if bevel:
            bmesh.ops.bevel(bm, geom=bm.edges[:], offset=min(bevel, min(d) * 0.49), segments=segments, profile=0.5, affect="EDGES")
        if turn:
            bmesh.ops.rotate(bm, verts=bm.verts, cent=Vector(about or c), matrix=turn)
        if warp:
            for v in bm.verts:
                v.co = self.bow(v.co)
        return self.add(name, bm, mat)

    def tube(self, name, points, radius, mat, sides=8, closed=False):
        bm = bmesh.new()
        rings = []
        pts = [Vector(p) for p in points]
        for i, p in enumerate(pts):
            a = pts[i - 1] if i or closed else p
            b = pts[(i + 1) % len(pts)] if i < len(pts) - 1 or closed else p
            d = (b - a).normalized()
            up = Vector((0, 0, 1)) if abs(d.z) < 0.9 else Vector((1, 0, 0))
            u = d.cross(up).normalized()
            w = u.cross(d)
            rings.append([bm.verts.new(p + (u * math.cos(t) + w * math.sin(t)) * radius) for t in (k * math.tau / sides for k in range(sides))])
        for i in range(len(rings) if closed else len(rings) - 1):
            r0, r1 = rings[i], rings[(i + 1) % len(rings)]
            for k in range(sides):
                bm.faces.new((r0[k], r0[(k + 1) % sides], r1[(k + 1) % sides], r1[k]))
        if not closed:
            bm.faces.new(rings[0])
            bm.faces.new(rings[-1])
        return self.add(name, bm, mat, 60)

    def cut(self, ob, tool, keep=False):
        m = ob.modifiers.new("cut", "BOOLEAN")
        m.operation, m.solver, m.object = "DIFFERENCE", "EXACT", tool
        m.material_mode = "TRANSFER"
        with bpy.context.temp_override(object=ob, active_object=ob):
            bpy.ops.object.modifier_apply(modifier="cut")
        ob.data.set_sharp_from_angle(angle=math.radians(ob["sharp"]))        # the new edges as well
        if not keep:
            self.parts.remove(tool)
            bpy.data.objects.remove(tool)

    # --- bodywork ----------------------------------------------------------------
    def section(self, x):
        """Half of the skin at x, from the middle of the floor round to the middle of the top."""
        inset = self.pinch(x) * 0.8
        z0, zt = self.s["sill"] + inset, self.top(x) - inset
        rise = 0.14 * smooth(self.nose - 0.35, self.nose, x) + 0.17 * smooth(self.tail + 0.4, self.tail, x)
        z0 += rise
        r = 0.048
        pts = [(0.0, z0), (self.side(x, z0) - 0.16 - inset, z0), (self.side(x, z0 + 0.03) - 0.02 - inset, z0 + 0.006)]
        n = 17
        for i in range(n + 1):
            z = z0 + 0.035 + (zt - r - z0 - 0.035) * i / n
            pts.append((self.side(x, z) - inset, z))
        y1 = self.side(x, zt - r) - inset
        for i in range(1, 6):
            a = i / 5 * math.pi / 2
            pts.append((y1 - r * (1 - math.cos(a)), zt - r + r * math.sin(a)))
        y2 = y1 - r
        crown = 0.030 if x > 0.95 else 0.020
        for i in range(1, 9):
            t = i / 8
            ridge = 0.006 * math.exp(-(((1 - t) * y2 - 0.50) / 0.035) ** 2) if x > 1.0 else 0.0     # two pressed lines in the hood
            pts.append((y2 * (1 - t), zt + crown * (1 - (1 - t) ** 2) + ridge))
        return pts

    def skin(self):
        bm = bmesh.new()
        n = 96
        xs = sorted({self.tail + (self.nose - self.tail) * i / n for i in range(n + 1)} | {e + s * d for e, s in ((self.nose, -1), (self.tail, 1)) for d in (0.004, 0.011, 0.021, 0.034, 0.05)})
        rings = []
        for x in xs:
            half = self.section(x)
            ring = [bm.verts.new(self.bow((x, y, z))) for y, z in half]
            ring += [bm.verts.new(self.bow((x, -y, z))) for y, z in reversed(half[1:-1])]
            rings.append(ring)
        m = len(rings[0])
        for a, b in zip(rings, rings[1:]):
            for k in range(m):
                bm.faces.new((a[k], a[(k + 1) % m], b[(k + 1) % m], b[k]))
        across = 16
        for ring, x in ((rings[0], xs[0]), (rings[-1], xs[-1])):   # the ends curve in plan like everything that hangs on them
            rows = []
            for k, (y, z) in enumerate(self.section(x)):
                a, b = ring[k], ring[(m - k) % m]
                rows.append([a] if a is b else [a] + [bm.verts.new(self.bow((x, y * (1 - 2 * i / across), z))) for i in range(1, across)] + [b])
            for r0, r1 in zip(rows, rows[1:]):
                for i in range(across):
                    quad = [r0[min(i, len(r0) - 1)], r0[min(i + 1, len(r0) - 1)], r1[min(i + 1, len(r1) - 1)], r1[min(i, len(r1) - 1)]]
                    quad = [v for j, v in enumerate(quad) if v not in quad[:j]]
                    if len(quad) > 2:
                        bm.faces.new(quad)
        body = self.add("skin", bm, ["paint", "under", "black", "chrome"], 32)

        for i, axle in enumerate(self.s["axles"]):
            for side in (-1, 1):
                bm = bmesh.new()
                bmesh.ops.create_cone(bm, cap_ends=True, segments=48, radius1=self.s["arch"], radius2=self.s["arch"], depth=0.62,
                                      matrix=Matrix.Translation((axle, side * (self.half - 0.03), self.wheel + self.lift)) @ Matrix.Rotation(math.pi / 2, 4, "X"))
                self.cut(body, self.add("well", bm, "under"))
        a, b = self.s["tub"]
        self.cut(body, self.box("tub", (a, -self.half + 0.13, 0.30 + self.lift), (b, self.half - 0.13, 1.30), "dash", 0.05, 2, warp=False))
        if self.s["bed"]:
            a, b = self.s["bed"]
            self.cut(body, self.box("bed", (a, -self.half + 0.11, 0.62 + self.lift), (b, self.half - 0.11, 1.40), "paint", 0.02, 2, warp=False))
        z = self.lamp_z()
        for side in (-1, 1):
            y0, y1 = sorted((side * 0.475 * self.k, side * 0.755 * self.k))
            self.cut(body, self.box("pocket", (self.nose - 0.13, y0, z[0]), (self.nose + 0.3, y1, z[1]), "chrome", warp=False))
        self.cut(body, self.box("mouth", (self.nose - 0.10, -0.44 * self.k, z[0] + 0.004), (self.nose + 0.3, 0.44 * self.k, z[1] - 0.004), "gap", warp=False))
        return body

    def corner(self, x, d, z):
        """On the skin at an end of the car, d metres on from where its corner begins to turn (below 0: still on the end)."""
        r, rim, s = 0.05, 0.048, 1 if x > 0 else -1
        a = max(d, 0.0) / (0.9 * r)
        gone, inset = (r * (1 - math.cos(a)), 0.8 * r * (1 - math.sin(a))) if a < math.pi / 2 else (r + max(d, 0.0) - 0.45 * math.pi * r, 0.0)
        at = x - s * gone
        over = min(max(z - (self.top(at) - inset - rim), 0.0) / rim, 1.0)
        return at, self.side(at, z) - inset - rim * (1 - math.sqrt(1 - over * over)) + min(d, 0.0), z

    def lamp_z(self):
        t = self.top(self.nose)
        return (t - 0.165, t - 0.048) if not self.tall else (t - 0.235, t - 0.085)

    def belt(self, x):
        """Where the cabin's side stands on the skin: (y, z)."""
        z = self.top(x) - 0.012
        return self.side(x, self.top(x) - 0.05) - (0.048 if self.style != "van" else 0.015), z

    def rail(self, x):
        front, back = self.s["side"][-1][1], self.s["side"][0][1]
        t = (x - back) / (front - back)
        fall = 0.055 * smooth(0.55, 1.0, t) + (0.05 if self.style not in ("wagon", "van") else 0.02) * smooth(0.45, 0.0, t)
        return self.half - self.s.get("tumble", 0.245) - 0.02 * smooth(0.6, 0.0, t), self.s["roof"] - 0.055 - fall

    def flank(self, xb, xr, v, s):
        """The side of the cabin, from the belt (v = 0) to the roof rail (1)."""
        yb, zb = self.belt(xb)
        yr, zr = self.rail(xr)
        bulge = 0.028 * math.sin(math.pi * v)
        return Vector((xb + (xr - xb) * v, s * (yb + (yr - yb) * v + bulge), zb + (zr - zb) * v))

    def above(self, xb, v, s, out=0.002):
        """The same, for any place along the belt."""
        side = self.s["side"]
        for (b0, r0, _), (b1, r1, _) in zip(side, side[1:]):
            if b0 <= xb <= b1:
                p = self.flank(xb, r0 + (r1 - r0) * (xb - b0) / (b1 - b0), v, s)
                return Vector((p.x, p.y + s * out, p.z))
        raise ValueError(xb)

    def cabin(self):
        """Pillars, side glass, roof, windshield and rear window."""
        side = self.s["side"]
        us, kinds = [], []
        for (b0, r0, what), (b1, r1, _) in zip(side, side[1:]):
            n = max(1, round(abs(b1 - b0) / 0.14))
            for i in range(n):
                us.append((b0 + (b1 - b0) * i / n, r0 + (r1 - r0) * i / n))
                kinds.append(what)
        us.append(side[-1][:2])
        vs = [0.0, 0.035, 0.065] + [0.065 + (0.875 - 0.065) * i / 6 for i in range(1, 7)] + [0.905, 1.0]
        solid, panes = bmesh.new(), bmesh.new()
        mats = ["paint", "black", "glass"]

        def put(bm, grid, choose):
            made = {}

            def vert(i, j):
                if (i, j) not in made:
                    made[i, j] = bm.verts.new(grid[i][j])
                return made[i, j]
            for i in range(len(grid) - 1):
                for j in range(len(grid[0]) - 1):
                    k = choose(i, j)
                    if k is not None:
                        f = bm.faces.new((vert(i, j), vert(i + 1, j), vert(i + 1, j + 1), vert(i, j + 1)))
                        f.material_index = k

        flank = self.flank

        def kind_at(i, j):
            what, frame = kinds[i], j in (0, len(vs) - 2)
            edge = j in (1, len(vs) - 3)
            if what == "paint" or frame:
                return 0
            if what == "pillar":
                return 1
            return 1 if edge or what == "seal" else 2

        for s in (-1, 1):
            grid = [[flank(b, r, v, s) for v in vs] for b, r in us]
            put(solid, grid, lambda i, j: k if (k := kind_at(i, j)) != 2 else None)
            put(panes, grid, lambda i, j: 0 if kind_at(i, j) == 2 else None)

        # the roof, with a turned edge over the doors
        rx = [side[0][1] + (side[-1][1] - side[0][1]) * i / 18 for i in range(19)]
        ts = [-1 + 2 * i / 20 for i in range(21)]
        roof = []
        for x in rx:
            y, z = self.rail(x)
            rise = self.s["roof"] - (self.s["roof"] - 0.055 - z) * 0.75 - z
            roof.append([Vector((x + self._bow_glass(x, t), y * math.copysign(abs(t) ** 0.9, t), z + rise * (1 - abs(t) ** 3.2))) for t in ts])
        put(solid, roof, lambda i, j: 0)

        # windshield and rear window: between the end pillars
        for end, sign in ((-1, 1), (0, -1)):
            xb, xr = side[end][:2]
            rows = [0.0, 0.05, 0.085] + [0.085 + (0.93 - 0.085) * i / 6 for i in range(1, 7)] + [0.96, 1.0]
            cols = [-1, -0.965, -0.94] + [-0.94 + 1.88 * i / 14 for i in range(1, 14)] + [0.94, 0.965, 1]
            grid = []
            for t in cols:
                line = []
                for v in rows:
                    p = flank(xb, xr, v, 1)
                    top = roof[-1 if sign > 0 else 0][0]
                    # the middle of the pane stands further out than its sides
                    out = (0.17 * (1 - v) + 0.055 * v) * (1 - abs(t) ** 2.3) * (1.0 if sign > 0 else (0.62 if self.style != "van" else 0.10))
                    z = p.z + (0.022 * (1 - v) + (self.s["roof"] - (self.s["roof"] - 0.055 - top.z) * 0.75 - top.z) * v) * (1 - abs(t) ** 3.2)
                    line.append(Vector((p.x + sign * out, p.y * math.copysign(abs(t) ** (1 - 0.1 * v), t), z)))
                grid.append(line)

            def choose(i, j):
                c, r = min(i, len(cols) - 2 - i), min(j, len(rows) - 2 - j)
                if self.style == "van" and sign < 0 and (rows[j] < 0.35 or max(abs(cols[i]), abs(cols[i + 1])) < 0.2 or c < 3):
                    return 0                                     # two doors, each with its window
                return 0 if j == len(rows) - 2 else (2 if c > 1 and r > 1 or (c > 1 and j == len(rows) - 3 and False) else 1)
            put(solid, grid, lambda i, j: k if (k := choose(i, j)) != 2 else None)
            put(panes, grid, lambda i, j: 0 if choose(i, j) == 2 else None)

        for bm in (solid, panes):
            bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=0.004)
            bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
            for f in bm.faces:                                     # outwards: away from the cabin's middle
                if f.normal.dot(f.calc_center_median() - Vector((-0.35, 0, 1.0))) < 0:
                    f.normal_flip()
        shell = self.add("shell", solid, ["paint", "black"], 40, recalc=False)
        thick = shell.modifiers.new("thick", "SOLIDIFY")
        thick.thickness, thick.offset = 0.028, -1.0
        with bpy.context.temp_override(object=shell, active_object=shell):
            bpy.ops.object.modifier_apply(modifier="thick")
        shell.data.set_sharp_from_angle(angle=math.radians(40))
        self.add("panes", panes, "glass", 40, recalc=False)

    def _bow_glass(self, x, t):
        front, back = self.s["side"][-1][1], self.s["side"][0][1]
        k = (x - back) / (front - back)
        return (0.055 * smooth(0.6, 1.0, k) - 0.034 * smooth(0.4, 0.0, k)) * (1 - abs(t) ** 2.3)

    # --- lines and trim ----------------------------------------------------------
    def ribbon(self, name, path, width, mat="gap", lift=0.0014):
        """A flat strip on the flank through (x, z) points, or on top through (x, y, 'top')."""
        bm = bmesh.new()
        for s in (-1, 1):
            last = None
            for i, p in enumerate(path):
                a, b = path[max(i - 1, 0)], path[min(i + 1, len(path) - 1)]
                d = Vector((b[0] - a[0], b[1] - a[1])).normalized()
                n = Vector((-d.y, d.x)) * width / 2
                pair = []
                for k in (-1, 1):
                    u, v = p[0] + n.x * k, p[1] + n.y * k
                    if len(p) == 3:
                        pair.append(bm.verts.new(self.bow((u, s * v, self.lid(u, v) + lift))))
                    else:
                        pair.append(bm.verts.new(self.bow((u, s * (self.side(u, v) + lift), v))))
                if last:
                    f = bm.faces.new((last[0], last[1], pair[1], pair[0]))
                    f.normal_update()
                    want = Vector((0, 0, 1)) if len(p) == 3 else Vector((0, s, 0))
                    if f.normal.dot(want) < 0:
                        f.normal_flip()
                last = pair
        return self.add(name, bm, mat, 60, recalc=False)

    def seam(self, points, s, width=0.0065, mat="gap"):
        """A shut line through points already on the side of the car."""
        bm = bmesh.new()
        last = None
        for i, p in enumerate(points):
            d = (points[min(i + 1, len(points) - 1)] - points[max(i - 1, 0)]).normalized()
            n = d.cross(Vector((0, s, 0))).normalized() * width / 2
            pair = [bm.verts.new(p - n), bm.verts.new(p + n)]
            if last:
                f = bm.faces.new((last[0], last[1], pair[1], pair[0]))
                f.normal_update()
                if f.normal.y * s < 0:
                    f.normal_flip()
            last = pair
        return self.add("seam", bm, mat, 60, recalc=False)

    def lid(self, x, y):
        zt = self.top(x)
        y2 = self.side(x, zt - 0.048) - 0.048
        t = 1 - min(abs(y) / y2, 1.0)
        ridge = 0.006 * math.exp(-((abs(y) - 0.50) / 0.035) ** 2) if x > 1.0 else 0.0
        return zt + (0.030 if x > 0.95 else 0.020) * (1 - (1 - t) ** 2) + ridge

    def lines(self):
        z0 = self.s["sill"] + 0.075
        steps = [i / 14 for i in range(15)]
        for x, which in self.s["doors"]:
            top = self.top(x) - 0.055
            if which == "rear":                   # the back door is cut round the wheel
                axle, r = self.s["axles"][0], self.s["arch"] + 0.085
                a0 = math.acos(min((x - axle) / r, 1.0))
                zc = self.wheel + self.lift
                a1 = math.asin((z0 - zc) / r)
                path = [(x, top - (top - zc - r * math.sin(a0)) * t) for t in steps]
                path += [(axle + r * math.cos(a0 + (a1 - a0) * t), zc + r * math.sin(a0 + (a1 - a0) * t)) for t in steps[1:]]
            else:
                path = [(x + (0.018 * math.sin(math.pi * t) if which == "front" else 0.0), top - (top - z0) * t) for t in steps]
            self.ribbon("gap_door", path, 0.0065)
        first, last = self.s["doors"][0][0], self.s["doors"][-1][0]
        end = last if self.s["bed"] or self.style in ("hatch", "van") else -0.80
        self.ribbon("gap_sill", [(first + (end - first) * t, z0) for t in steps], 0.0065)
        # hood: along the tops of the fenders, and across at the nose
        cowl = self.s["side"][-1][0] + 0.06
        self.ribbon("gap_hood", [(cowl + (self.nose - 0.10 - cowl) * t, self.side(cowl + (self.nose - 0.10 - cowl) * t, 0.75) - 0.115, "top") for t in steps], 0.007)
        if self.style == "sedan":
            a, b = self.tail + 0.05, self.s["side"][0][0] - 0.10
            self.ribbon("gap_trunk", [(a + (b - a) * t, self.side(-1.9, 0.75) - 0.125, "top") for t in steps], 0.007)
        if self.style == "van":
            for x in (0.33, 0.12, -1.08):          # the doors go on up beside the windows
                for s in (1, -1) if x > 0.2 else (-1,):
                    self.seam([self.above(x, 0.93 * t, s) for t in steps], s)
            for x in (0.12, -1.08):
                self.seam([Vector((x, -self.side(x, z) - 0.0015, z)) for z in (z0 + (self.top(x) - 0.05 - z0) * t for t in steps)], -1)
            for z in (z0, None):
                self.seam([Vector((x, -self.side(x, z) - 0.0015, z)) if z else self.above(x, 0.93, -1) for x in (-1.08 + 1.2 * t for t in steps)], -1)
        if not self.s["bed"]:                      # fuel door
            x, z, r = self.s["axles"][0] - 0.28, 0.83, 0.075
            ring = [(x + r * max(-1, min(1, 1.25 * math.cos(a))), z + r * max(-1, min(1, 1.25 * math.sin(a)))) for a in (k * math.tau / 24 for k in range(25))]
            self.ribbon("gap_fuel", ring, 0.004)
        # rub strip, broken at the shut lines
        z = 0.56 + self.lift * 2
        spans = [(self.s["axles"][1] - self.s["arch"] - 0.05, first + 0.008), (first - 0.008, self.s["doors"][1][0] + 0.008)]
        if len(self.s["doors"]) > 2 or self.style in ("hatch", "van"):
            spans.append((self.s["doors"][1][0] - 0.008, self.s["axles"][0] + self.s["arch"] + 0.06))
        for a, b in spans:
            bm = bmesh.new()
            for s in (-1, 1):
                rings = []
                for i in range(9):
                    x = a + (b - a) * i / 8
                    y = self.side(x, z)
                    rings.append([bm.verts.new((x, s * (y + d), z + h)) for d, h in ((-0.002, -0.027), (0.012, -0.022), (0.015, 0.0), (0.012, 0.022), (-0.002, 0.027))])
                for r0, r1 in zip(rings, rings[1:]):
                    for k in range(4):
                        bm.faces.new((r0[k], r0[k + 1], r1[k + 1], r1[k]))
                bm.faces.new(rings[0])
                bm.faces.new(rings[-1])
            self.add("strip", bm, "black", 50)

    def lips(self):
        """A rolled edge round each wheel opening."""
        z0, r, zc = self.s["sill"] + 0.02, self.s["arch"], self.wheel + self.lift
        prof = ((-0.012, -0.03), (-0.004, 0.006), (0.004, 0.0115), (0.014, 0.0115), (0.026, 0.006), (0.040, -0.002))    # out from the edge, off the skin
        for axle in self.s["axles"]:
            a0 = math.asin((z0 - zc) / r)
            bm = bmesh.new()
            for s in (-1, 1):
                rings = []
                for i in range(41):
                    a = math.pi - a0 + (2 * a0 - math.pi) * i / 40
                    ring = []
                    for d, h in prof:
                        x, z = axle + (r + d) * math.cos(a), zc + (r + d) * math.sin(a)
                        ring.append(bm.verts.new(self.bow((x, s * (self.side(x, z) + h), z))))
                    rings.append(ring)
                for r0, r1 in zip(rings, rings[1:]):
                    for k in range(len(prof) - 1):
                        bm.faces.new((r0[k], r0[k + 1], r1[k + 1], r1[k]))
            bm.faces.ensure_lookup_table()
            for f in bm.faces:
                f.normal_update()
                if f.normal.y * f.calc_center_median().y < 0:
                    f.normal_flip()
            self.add("lip", bm, "paint", 60, recalc=False)

    def bumper(self, front):
        """A moulded bumper wrapped round the corners, and the panel beneath it."""
        s = 1 if front else -1
        tip = (self.nose if front else -self.tail) + 0.075
        root = (self.s["axles"][1] + self.s["arch"] if front else -self.s["axles"][0] + self.s["arch"]) + 0.055
        up = self.lift * 1.9
        path = []
        for i in range(41):
            a = -math.pi / 2 + math.pi * i / 40
            e = 2 / (18.0 if self.style == "van" and not front else 5.4)         # round the corners of the body it follows
            c, d = abs(math.cos(a)) ** e, math.copysign(abs(math.sin(a)) ** e, math.sin(a))
            x = root + (tip - root) * c * (1 - 0.055 * d * d)
            along = min(max(s * x, self.tail), self.nose)
            path.append(Vector((x, d * (self.side(along, 0.50 + up) + 0.017), 0)))
        chrome = self.style in ("pickup", "van")
        profile = [(-0.09, 0.575), (-0.018, 0.572), (-0.004, 0.560), (0.0, 0.535), (0.0, 0.485), (-0.004, 0.462), (-0.004, 0.430), (-0.010, 0.395), (-0.030, 0.375),
                   (-0.038, 0.330), (-0.075, 0.255), (-0.14, 0.235)]
        if chrome:
            profile = profile[:9]                                # a pressed steel bar, nothing beneath it
        bm = bmesh.new()
        rings = []
        for i, p in enumerate(path):
            a, b = path[max(i - 1, 0)], path[min(i + 1, len(path) - 1)]
            n = Vector(((b - a).y, -(b - a).x, 0)).normalized()
            rings.append([bm.verts.new((s * (p.x + n.x * d), p.y + n.y * d, z + up)) for d, z in profile])
        for r0, r1 in zip(rings, rings[1:]):
            for k in range(len(profile) - 1):
                f = bm.faces.new((r0[k], r0[k + 1], r1[k + 1], r1[k]))
                f.material_index = 1 if 2 <= k <= 5 and not chrome else (2 if chrome and k < 8 else (1 if chrome else 0))
        for ring in (rings[0], rings[-1]):                       # close the ends by the wheels
            a = [bm.verts.new((v.co.x, v.co.y - math.copysign(0.07, v.co.y), v.co.z)) for v in ring]
            for k in range(len(ring) - 1):
                f = bm.faces.new((ring[k], ring[k + 1], a[k + 1], a[k]))
                f.material_index = 1
        self.add("bumper_" + ("front" if front else "rear"), bm, ["paint", "black", "chrome"], 40)
        if not chrome:                                           # the skin ends above it: nothing may show through the moulding
            x0, x1 = sorted((s * (root + 0.012), s * (tip + 0.3)))
            self.cut(next(o for o in self.parts if o.name.startswith("skin")), self.box("behind", (x0, -1.5, -0.2), (x1, 1.5, 0.553 + up), "under", warp=False))
        x = s * (tip + 0.004)
        z = 0.415 + up if front else (0.70 + up * 0.6 if not self.s["bed"] else 0.50 + up)
        if front or self.s["bed"]:
            self.plate(x, z, s)
        else:
            self.plate(self.bow((self.tail - 0.008, 0, z)).x, z, s)

    def plate(self, x, z, s):
        bm = bmesh.new()
        uv = bm.loops.layers.uv.new("UVMap")
        pts = [(-0.152, -0.076), (0.152, -0.076), (0.152, 0.076), (-0.152, 0.076)]
        vs = [bm.verts.new((x + s * 0.004, s * y, z + h)) for y, h in pts]
        f = bm.faces.new(vs)
        for loop, c in zip(f.loops, ((0, 0), (1, 0), (1, 1), (0, 1))):
            loop[uv].uv = c
        f.normal_update()
        if f.normal.x * s < 0:
            f.normal_flip()
        self.add("plate", bm, "plate", recalc=False)
        self.box("plate_back", (min(x - s * 0.02, x), -0.158, z - 0.082), (max(x - s * 0.02, x), 0.158, z + 0.082), "black", 0.004, 1, warp=False)

    def patch(self, name, x, ys, zs, mat, out=0.0, ribs=0, depth=0.0, wrap=None):
        """A lens on an end of the car, over y and z ranges; `ribs` mould it. With `wrap` it goes on
        round the corner, that many metres past where the corner begins, whatever the second y says."""
        s = 1 if x > 0 else -1
        bm = bmesh.new()
        layer = bm.loops.layers.uv.new("UVMap")                 # where on the lens: the bulb is behind its middle
        n, m = max(12, ribs * 6), 6
        if wrap is not None:
            n += 10
        apart = mat in ("tail", "amber")
        for side in (-1, 1):
            def on(t, v):
                z = zs[0] + (zs[1] - zs[0]) * v
                if wrap is None:
                    p = (x, ys[0] + (ys[1] - ys[0]) * t, z)
                else:
                    start = ys[0] - self.corner(x, 0.0, z)[1]
                    p = self.corner(x, start + (wrap - start) * t, z)
                return self.bow((p[0], side * p[1], p[2]))
            faces, rims = [], {}
            grid = []
            for i in range(n + 1):
                t = i / n
                line = []
                for j in range(m + 1):
                    v = j / m
                    base = on(t, v)
                    e = 0.004
                    along, up = on(min(t + e, 1), v) - on(max(t - e, 0), v), on(t, min(v + e, 1)) - on(t, max(v - e, 0))
                    normal = along.cross(up).normalized()
                    if normal.dot(Vector((s, side, 0))) < 0:
                        normal = -normal
                    dome = 0.010 * (1 - (2 * t - 1) ** 6) * (1 - (2 * v - 1) ** 6)
                    rib = depth * abs(math.sin(math.pi * ribs * t)) if ribs else 0.0
                    line.append(bm.verts.new(base + normal * (out + dome - rib)))
                    if i in (0, n) or j in (0, m):
                        rims[i, j] = bm.verts.new(base - normal * 0.010)
                grid.append(line)
            for i in range(n):
                for j in range(m):
                    f = bm.faces.new((grid[i][j], grid[i + 1][j], grid[i + 1][j + 1], grid[i][j + 1]))
                    for loop, (a, b) in zip(f.loops, ((i, j), (i + 1, j), (i + 1, j + 1), (i, j + 1))):
                        loop[layer].uv = (a / n, b / m)
                    faces.append((f, None))
            if mat != "lens":                                    # it is a box let into the panel, not a sheet over it
                walk = [(i, 0) for i in range(n)] + [(n, j) for j in range(m)] + [(i, m) for i in range(n, 0, -1)] + [(0, j) for j in range(m, 0, -1)]
                middle = on(0.5, 0.5)
                for k, (i, j) in enumerate(walk):
                    i1, j1 = walk[(k + 1) % len(walk)]
                    faces.append((bm.faces.new((grid[i][j], grid[i1][j1], rims[i1, j1], rims[i, j])), middle))
            for f, middle in faces:
                f.normal_update()
                want = Vector((s, side, 0)) if middle is None else f.calc_center_median() - middle
                if f.normal.dot(want) < 0:
                    f.normal_flip()
                if apart and side < 0:
                    f.material_index = 1
            for v in [v for v in bm.verts if not v.link_faces]:
                bm.verts.remove(v)
        return self.add(name, bm, [mat + "_l", mat + "_r"] if apart else mat, 50, recalc=False)

    def shut(self, path, width=0.007, name="gap_gate"):
        """A shut line across the tail, through points (y, z)."""
        dense = [(a[0] + (b[0] - a[0]) * i / 10, a[1] + (b[1] - a[1]) * i / 10) for a, b in zip(path, path[1:]) for i in range(10)] + [path[-1]]
        bm = bmesh.new()
        rows = []
        for i, (y, z) in enumerate(dense):
            a, b = dense[max(i - 1, 0)], dense[min(i + 1, len(dense) - 1)]
            d = Vector((b[0] - a[0], b[1] - a[1])).normalized() * width / 2
            rows.append([bm.verts.new(self.bow((self.tail, y + k * d.y, z - k * d.x)) - Vector((0.0016, 0, 0))) for k in (-1, 1)])
        for a, b in zip(rows, rows[1:]):
            f = bm.faces.new((a[0], a[1], b[1], b[0]))
            f.normal_update()
            if f.normal.x > 0:
                f.normal_flip()
        self.add(name, bm, "gap", 60, recalc=False)

    def lamps(self):
        z0, z1 = self.lamp_z()
        zc, h = (z0 + z1) / 2, z1 - z0
        for s in (-1, 1):
            # a bowl with its bulb behind the clear lens
            bm = bmesh.new()
            back = self.nose - 0.125
            for i in range(9):
                r = i / 8
                for k in range(25):
                    a = k * math.tau / 24
                    bm.verts.new((back + 0.075 * r * r - 0.05 * (abs(math.cos(a)) * r) ** 3, s * 0.615 * self.k + 0.135 * self.k * r * math.cos(a), zc + (h / 2 - 0.004) * r * math.sin(a)))
            bm.verts.ensure_lookup_table()
            for i in range(8):
                for k in range(24):
                    q = [bm.verts[i * 25 + k], bm.verts[i * 25 + k + 1], bm.verts[(i + 1) * 25 + k + 1], bm.verts[(i + 1) * 25 + k]]
                    f = bm.faces.new(q)
            bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=0.0005)
            for f in bm.faces:
                f.normal_update()
                if f.normal.x < 0:
                    f.normal_flip()
            self.add("bowl", bm, "chrome", 60, recalc=False)
            bm = bmesh.new()
            bmesh.ops.create_uvsphere(bm, u_segments=12, v_segments=8, radius=0.021, matrix=Matrix.Translation((back + 0.035, s * 0.615 * self.k, zc)))
            self.add("lamp_head", bm, "bulb", 60)
        self.patch("lens_head", self.nose, (0.474 * self.k, 0.757 * self.k), (z0 - 0.001, z1 + 0.001), "lens", 0.004, 9, 0.002)
        self.patch("signal_front", self.nose, (0.765 * self.k, self.plan(self.nose) - 0.012), (z0, z1), "amber", 0.005, 3, 0.002, 0.050 if not self.tall else 0.036)
        # grille: slats across the opening, a frame round it
        n = 7 if not self.s["bed"] else 5
        for i in range(n):
            z = z0 + h * (i + 0.5) / n
            bm = bmesh.new()
            rings = []
            for k in range(13):
                y = (-0.44 + 0.88 * k / 12) * self.k
                p = self.bow((self.nose, y, z))
                rings.append([bm.verts.new((p.x + dx, y, z + dz)) for dx, dz in ((-0.035, -0.003), (-0.004, -0.0045), (0.0, 0.0), (-0.004, 0.0045), (-0.035, 0.003))])
            for a, b in zip(rings, rings[1:]):
                for k in range(4):
                    bm.faces.new((a[k], a[k + 1], b[k + 1], b[k]))
            self.add("slat", bm, "black" if self.style != "pickup" else "chrome", 30)
        for y in (-0.15, 0.15):
            p = self.bow((self.nose, y, zc))
            self.box("slat_post", (p.x - 0.05, y - 0.004, z0), (p.x - 0.006, y + 0.004, z1), "black", warp=False)
        for z in (z0, z1):
            self.tube("frame", [self.bow((self.nose, (-0.76 + 1.52 * k / 24) * self.k, z)) + Vector((0.002, 0, 0)) for k in range(25)], 0.0065, "chrome", 6)
        # tail lamps
        t = self.top(self.tail)
        if self.s["bed"]:
            edge = self.plan(self.tail) - 0.012
            self.patch("lamp_tail", self.tail, (edge - 0.13, edge), (0.795, 0.962), "tail", 0.007, 2, 0.002, 0.030)
            self.patch("lamp_reverse", self.tail, (edge - 0.13, edge), (0.695, 0.788), "reverse", 0.007, 2, 0.002, 0.030)
            y = 0.70
            self.shut([(-y, 0.985), (-y, 0.66), (y, 0.66), (y, 0.985)])
            self.box("gate_pull", (self.tail - 0.004, -0.07, 0.90), (self.tail + 0.01, 0.07, 0.955), "black", 0.003, 1)
        elif self.style == "wagon":
            edge = self.plan(self.tail) - 0.012
            self.patch("lamp_tail", self.tail, (edge - 0.17, edge), (0.715, 0.868), "tail", 0.007, 3, 0.002, 0.052)
            self.patch("lamp_reverse", self.tail, (edge - 0.17, edge), (0.648, 0.709), "reverse", 0.007, 3, 0.002, 0.052)
            self.shut([(-0.645, 0.885), (-0.645, 0.622), (0.645, 0.622), (0.645, 0.885)])
            for k in (-1, 1):                      # roof rack
                y = self.rail(-1.0)[0] - 0.05
                rail = [(x, k * y, self.s["roof"] + 0.028 - 0.03 * abs(x + 1.0) ** 2) for x in (-1.85, -1.4, -1.0, -0.6, -0.15)]
                self.tube("rack", rail, 0.011, "black")
                for x, _, z in rail:
                    self.box("rack_foot", (x - 0.03, k * y - 0.012, z - 0.05), (x + 0.03, k * y + 0.012, z), "black", 0.004, 1, warp=False)
            for x in (-1.55, -0.65):
                self.tube("rack_bar", [(x, -y, self.s["roof"] + 0.028), (x, y, self.s["roof"] + 0.028)], 0.009, "black")
        elif self.style == "hatch":
            edge = self.plan(self.tail) - 0.012
            self.patch("lamp_tail", self.tail, (edge - 0.22, edge), (0.680, 0.838), "tail", 0.007, 3, 0.002, 0.052)
            self.patch("lamp_reverse", self.tail, (edge - 0.285, edge - 0.226), (0.680, 0.838), "reverse", 0.007, 1, 0.002)
            y = edge - 0.300
            self.shut([(-y, 0.855), (-y, 0.612), (y, 0.612), (y, 0.855)])
            self.box("gate_pull", (self.tail - 0.006, -0.12, 0.845), (self.tail + 0.01, 0.12, 0.872), "black", 0.003, 1)
        elif self.style == "van":
            edge = self.plan(self.tail) - 0.012
            self.patch("lamp_tail", self.tail, (edge - 0.12, edge), (0.755, 0.982), "tail", 0.007, 2, 0.002, 0.030)
            self.patch("lamp_reverse", self.tail, (edge - 0.12, edge), (0.655, 0.748), "reverse", 0.007, 2, 0.002, 0.030)
            self.shut([(-0.76, 1.005), (-0.76, 0.597), (0.76, 0.597), (0.76, 1.005)])
            self.shut([(0.0, 1.005), (0.0, 0.600)])
            xb, xr = self.s["side"][0][:2]
            zb, zr = self.belt(xb)[1], self.rail(xr)[1]
            self.box("gap_gate", (xb - 0.024, -0.004, zb), (xb + 0.05, 0.004, zr), "gap", warp=False, turn=Matrix.Rotation(math.atan2(xr - xb, zr - zb), 3, "Y"), about=(xb, 0, zb))
            self.box("gate_pull", (self.tail - 0.012, -0.16, 0.90), (self.tail + 0.01, -0.035, 0.945), "black", 0.004, 1)
        else:
            edge = self.plan(self.tail) - 0.012
            self.patch("lamp_tail", self.tail, (edge - 0.33, edge), (0.695, 0.848), "tail", 0.007, 5, 0.002, 0.055)
            self.patch("lamp_reverse", self.tail, (edge - 0.40, edge - 0.337), (0.695, 0.848), "reverse", 0.007, 1, 0.002)
            y = edge - 0.415
            self.shut([(-(edge - 0.06), 0.862), (-y, 0.862), (-y, 0.600), (y, 0.600), (y, 0.862), (edge - 0.06, 0.862)])
        # side markers
        for x, mat in ((self.nose - 0.30, "amber"), (self.tail + 0.30, "tail")):
            z = 0.66 + self.lift * 2
            for s in (-1, 1):
                p = self.bow((x, s * self.side(x, z), z))
                self.box("marker", (p.x - 0.055, min(p.y, p.y + s * 0.005), z - 0.017), (p.x + 0.055, max(p.y, p.y + s * 0.005), z + 0.017), mat + ("_l" if s > 0 else "_r"), 0.002, 1, warp=False)
        self.pose["lamp"] = (self.nose + 0.02, 0.615 * self.k, zc)

    def fittings(self):
        s_ = self.s
        for s in (-1, 1):
            # mirrors on the doors' front corners
            x = s_["side"][-1][0] - 0.16
            y, z = self.belt(x)
            bm = bmesh.new()
            bmesh.ops.create_cube(bm, size=1.0)
            for v in bm.verts:
                v.co = Vector((v.co.x * 0.085, v.co.y * 0.19, v.co.z * 0.115))
            bmesh.ops.bevel(bm, geom=bm.edges[:], offset=0.028, segments=4, profile=0.5, affect="EDGES")
            for v in bm.verts:
                if v.co.x > 0:
                    v.co.x *= 1.25
                v.co = Vector((x + v.co.x, s * (y + 0.165) + v.co.y, z + 0.105 + v.co.z))
            self.add("mirror", bm, "paint" if not s_["bed"] else "black", 40)
            self.box("mirror_glass", (x - 0.0445, s * (y + 0.165) - 0.078, z + 0.062), (x - 0.0425, s * (y + 0.165) + 0.078, z + 0.148), "mirror", warp=False)
            self.box("mirror_arm", (x - 0.02, min(s * (y - 0.02), s * (y + 0.10)), z + 0.045), (x + 0.03, max(s * (y - 0.02), s * (y + 0.10)), z + 0.085), "black", 0.008, 2, warp=False)
            # door handles, sunk in a dark cup
            for x, which in s_["doors"][1:]:
                hx = x + 0.13 if which != "rear" else x + 0.17
                hz = self.top(hx) - 0.115
                hy = self.side(hx, hz)
                self.box("cup", (hx - 0.062, min(s * (hy - 0.01), s * (hy + 0.0015)), hz - 0.021), (hx + 0.062, max(s * (hy - 0.01), s * (hy + 0.0015)), hz + 0.021), "gap", 0.0, warp=False)
                self.box("handle", (hx - 0.066, min(s * (hy + 0.004), s * (hy + 0.018)), hz + 0.001), (hx + 0.066, max(s * (hy + 0.004), s * (hy + 0.018)), hz + 0.022), "black", 0.005, 2, warp=False)
            # wipers, parked along the bottom of the glass
        xb, xr = s_["side"][-1][:2]
        yb, zb = self.belt(xb)
        yr, zr = self.rail(xr)
        def glass_at(y, v):
            t = y / yb
            out = (0.17 * (1 - v) + 0.055 * v) * (1 - abs(t) ** 2.3)
            return Vector((xb + (xr - xb) * v + out, y, zb + (zr - zb) * v + 0.022 * (1 - abs(t) ** 3.2) * (1 - v)))
        for key, y0, y1 in (("l", 0.03 * self.k, 0.60 * self.k), ("r", -0.64 * self.k, -0.08 * self.k)):
            self.wiper(key, glass_at, y0, y1)
        self.box("cowl", (xb - 0.02, -yb + 0.03, zb - 0.02), (xb + 0.155, yb - 0.03, zb + 0.024), "black", 0.01, 2, warp=False)
        x = self.nose - (0.95 if self.style != "van" else 0.55)
        self.tube("aerial", [(x, -self.side(x, 0.8) + 0.09, self.top(x)), (x - 0.09, -self.side(x, 0.8) + 0.10, self.top(x) + 0.80)], 0.0022, "chrome", 5)
        self.pose["exhaust"] = (self.tail + 0.02, -0.50, 0.235 + self.lift)
        self.tube("exhaust", [(self.tail + 0.5, -0.48, 0.245 + self.lift), (self.tail + 0.02, -0.50, 0.235 + self.lift)], 0.024, "steel", 12)
        # what hangs below: axles, sump, tank
        for i, axle in enumerate(s_["axles"]):
            self.tube("axle", [(axle, -self.half + 0.25, self.wheel), (axle, self.half - 0.25, self.wheel)], 0.035, "under", 8)
        self.box("sump", (0.9, -0.30, 0.17 + self.lift), (1.75, 0.30, 0.40 + self.lift), "under", 0.05, 2, warp=False)
        self.box("tank", (self.tail + 0.35, -0.42, 0.21 + self.lift), (s_["axles"][0] - 0.30, 0.42, 0.45 + self.lift), "under", 0.05, 2, warp=False)

    def wiper(self, key, glass, y0, y1):
        """Arm and blade as one object, upright on the glass: it turns about its own z by SWEEP."""
        foot = glass(y0, 0.0) + Vector((0.012, 0, 0.0))
        tip = glass(y1, 0.10)
        a = tip - foot
        best = min(((abs((q := glass(y0 + dy, v) - foot).length - a.length) + abs(q.angle(a) - SWEEP) * 0.5, dy, v)
                    for dy in (i * 0.01 for i in range(-25, 26)) for v in (j * 0.01 for j in range(30, 101))), key=lambda t: t[0])
        up = glass(y0 + best[1], best[2]) - foot
        z = a.cross(up).normalized()
        x = a.normalized()
        frame = Matrix((x, z.cross(x), z)).transposed()
        # how far the bulge of the glass stands through that plane on the way
        proud = 0.0
        for i in range(25):
            for j in range(4, 11):
                p = foot + frame @ (Matrix.Rotation(SWEEP * i / 24, 3, "Z") @ Vector((a.length * j / 10, 0, 0)))
                g = min((glass(p.y, v * 0.02) for v in range(51)), key=lambda q: (q - p).length)
                proud = max(proud, (g - p).dot(z))
        h, n = proud + 0.010, a.length
        first = len(self.parts)
        self.tube("blade", [(n * 0.22, 0, h), (n * 1.02, 0, h)], 0.0065, "black", 5)
        self.tube("spine", [(n * 0.42, 0, h + 0.012), (n * 0.82, 0, h + 0.012)], 0.004, "black", 5)
        self.tube("arm", [(0, 0, 0.012), (n * 0.10, 0, h + 0.022), (n * 0.62, 0, h + 0.016)], 0.007, "black", 6)
        self.tube("boss", [(0, 0, -0.03), (0, 0, 0.022)], 0.014, "black", 8)
        self.alone("wiper_" + key, first, Matrix.Translation(foot) @ frame.to_4x4())
        print(f"  wiper_{key}: {a.length:.2f} m, the glass bulges {proud * 100:.1f} cm through its plane")

    def alone(self, name, first, matrix=Matrix()):
        """The parts made since `first` become an object of their own."""
        parts = self.parts[first:]
        del self.parts[first:]
        with bpy.context.temp_override(active_object=parts[0], object=parts[0], selected_objects=parts, selected_editable_objects=parts):
            bpy.ops.object.join()
        ob = parts[0]
        ob.name = ob.data.name = name
        del ob["sharp"]
        ob.matrix_world = matrix
        self.loose.append(ob)
        return ob

    def inside(self):
        up = self.lift * 1.6 + (0.10 if self.s["bed"] else 0.0) + (0.22 if self.style == "van" else 0.0)
        front = self.s.get("seat", -0.02)
        rows = [(front, 0.86)] if self.s["rows"] == 1 else [(front, 0.86), (front - 0.88 * self.k, 0.85)]
        for i, (x, tall) in enumerate(rows):
            wide = [(-0.37, 0.25), (0.37, 0.25)] if i == 0 and not self.s["bed"] else [(0.0, 0.64)]
            for y, w in wide:
                self.box("seat", (x - 0.23, y - w, 0.31 + up), (x + 0.30, y + w, 0.475 + up), "cloth", 0.055, 4, warp=False)
                back = Matrix.Rotation(math.radians(-20), 3, "Y")
                self.box("seat_back", (x - 0.31, y - w, 0.42 + up), (x - 0.17, y + w, 1.03 + up), "cloth", 0.055, 4, warp=False, turn=back, about=(x - 0.23, y, 0.42 + up))
                for hy in ([y] if w < 0.4 else [-0.36, 0.36]):
                    if i == 0:
                        self.box("headrest", (x - 0.295, hy - 0.125, 1.045 + up), (x - 0.20, hy + 0.125, 1.20 + up), "cloth", 0.04, 4, warp=False, turn=back, about=(x - 0.23, y, 0.42 + up))
        b = self.s["tub"][1]
        top = self.top(b) - 0.005
        w = self.half - 0.14
        bm = bmesh.new()                                         # dashboard: a padded roll with a hood over the dials
        prof = [(b + 0.02, top), (b - 0.20, top + 0.012), (b - 0.27, top - 0.02), (b - 0.285, top - 0.09), (b - 0.24, top - 0.24), (b - 0.12, top - 0.36), (b + 0.02, top - 0.38)]
        rings = [[bm.verts.new((x, y, z + (0.045 * math.exp(-((y - 0.37) / 0.19) ** 4) if k in (1, 2) else 0))) for k, (x, z) in enumerate(prof)] for y in (-w + 2 * w * i / 24 for i in range(25))]
        for r0, r1 in zip(rings, rings[1:]):
            for k in range(len(prof) - 1):
                bm.faces.new((r0[k], r0[k + 1], r1[k + 1], r1[k]))
        self.add("dash", bm, "dash", 40)
        # steering wheel, tilted toward the driver
        c = Vector((b - 0.40, 0.37, top - 0.045))
        tilt = Matrix.Rotation(math.radians(-64), 3, "Y")
        first = len(self.parts)
        self.tube("steer_rim", [Vector((0.185 * math.cos(a), 0.185 * math.sin(a), 0)) for a in (k * math.tau / 28 for k in range(28))], 0.0125, "dash", 8, closed=True)
        for a in (0.0, math.pi, -math.pi / 2):
            self.tube("steer_spoke", [Vector((0, 0, -0.03)), Vector((0.18 * math.sin(a + math.pi / 2), 0.18 * math.cos(a + math.pi / 2), 0))], 0.012, "dash", 6)
        self.tube("steer_boss", [Vector((0, 0, -0.045)), Vector((0, 0, -0.008))], 0.052, "dash", 14)
        self.alone("helm", first, Matrix.Translation(c) @ tilt.to_4x4())
        self.tube("steer_column", [c - tilt @ Vector((0, 0, 0.02)), c + Vector((0.22, 0, -0.10))], 0.03, "dash", 8)
        x = self.s["side"][-1][1] + 0.055
        z = self.s["roof"] - 0.135
        aim = Matrix.Rotation(math.radians(-13), 3, "Z") @ Matrix.Rotation(math.radians(4), 3, "Y")          # the driver sees the rear window in it
        self.box("inner_mirror", (x - 0.01, -0.12, z - 0.030), (x + 0.02, 0.12, z + 0.030), "dash", 0.01, 2, warp=False, turn=aim, about=(x, 0, z))
        self.box("inner_glass", (x - 0.0125, -0.113, z - 0.024), (x - 0.0095, 0.113, z + 0.024), "mirror", warp=False, turn=aim, about=(x, 0, z))
        self.pose.update(seat=(rows[0][0], 0.37, 0.475 + up), hands=tuple(c))      # not "wheel": Godot imports a node with that ending as a VehicleWheel3D
        if self.s["bed"]:                                        # ribs pressed into the bed's floor
            a, b = self.s["bed"]
            for i in range(9):
                y = -0.64 + 1.28 * i / 8
                self.box("rib", (a + 0.03, y - 0.028, 0.62 + self.lift - 0.002), (b - 0.03, y + 0.028, 0.62 + self.lift + 0.013), "paint", 0.006, 1, warp=False)

    def wheels(self):
        r, w = self.wheel + (self.lift * 0.75), self.s.get("tread", TREAD)
        self.wheel_r = r
        def lathe(bm, prof, mat, seg=48):
            rings = [[bm.verts.new((rad * math.cos(a), off, rad * math.sin(a))) for a in (k * math.tau / seg for k in range(seg))] for rad, off in prof]
            for r0, r1 in zip(rings, rings[1:]):
                for k in range(seg):
                    f = bm.faces.new((r0[k], r0[(k + 1) % seg], r1[(k + 1) % seg], r1[k]))
                    f.material_index = mat
        made = []
        for key, x, y in (("fl", self.s["axles"][1], 1), ("fr", self.s["axles"][1], -1), ("rl", self.s["axles"][0], 1), ("rr", self.s["axles"][0], -1)):
            bm = bmesh.new()
            rim = 0.195 * self.wheel / WHEEL + self.lift * 0.4
            h = w / 2
            tyre = [(rim, -h * 0.80), (rim + 0.02, -h * 0.96), (rim + 0.055, -h * 1.03), (r - 0.035, -h * 1.0), (r - 0.010, -h * 0.93), (r, -h * 0.80)]
            for off in (-0.5, -0.17, 0.17, 0.5):
                tyre += [(r, (off - 0.045) * h), (r - 0.008, (off - 0.03) * h), (r - 0.008, (off + 0.03) * h), (r, (off + 0.045) * h)]
            tyre += [(rad, -off) for rad, off in reversed(tyre[:6])]
            lathe(bm, tyre, 0)
            # the rim and a pressed cover, slots round its edge
            lathe(bm, [(rim, h * 0.80), (rim - 0.004, h * 0.90), (rim - 0.014, h * 0.88), (rim - 0.022, h * 0.62), (rim - 0.034, h * 0.60), (rim * 0.70, h * 0.74), (rim * 0.60, h * 0.76),
                       (rim * 0.55, h * 0.66), (rim * 0.32, h * 0.62), (rim * 0.30, h * 0.80), (rim * 0.24, h * 0.86), (0.0005, h * 0.88)], 1)
            lathe(bm, [(rim, -h * 0.80), (rim - 0.02, -h * 0.55), (rim - 0.03, h * 0.30), (0.0005, h * 0.32)], 2)
            slots = 14
            for k in range(slots):
                a = k * math.tau / slots
                m = Matrix.Rotation(-a, 4, "Y") @ Matrix.Translation((rim * 0.845, h * 0.672, 0))
                n0 = len(bm.faces)
                bmesh.ops.create_cube(bm, size=1.0, matrix=m @ Matrix.Diagonal((0.028, 0.012, 0.021, 1)))
                bm.faces.ensure_lookup_table()
                for f in bm.faces[n0:]:
                    f.material_index = 2
            if key[0] == "r" and self.s.get("dual"):              # two and two behind
                more = bmesh.ops.duplicate(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:])["geom"]
                bmesh.ops.translate(bm, verts=[v for v in more if isinstance(v, bmesh.types.BMVert)], vec=(0, -self.s["dual"], 0))
            if y < 0:
                bmesh.ops.rotate(bm, verts=bm.verts, cent=(0, 0, 0), matrix=Matrix.Rotation(math.pi, 3, "Z"))
            ob = self.add("wheel_" + key, bm, ["tyre", "steel" if self.style != "wagon" else "chrome", "under"], 38)
            ob.location = (x, y * (self.half - 0.03 - h), r)
            self.parts.remove(ob)
            made.append(ob)
        return made

    # --- finishing -----------------------------------------------------------------
    def join(self):
        body = self.parts[0]
        with bpy.context.temp_override(active_object=body, object=body, selected_objects=self.parts, selected_editable_objects=self.parts):
            bpy.ops.object.join()
        body.name = body.data.name = "body"
        del body["sharp"]
        if body.data.uv_layers:
            body.data.uv_layers[0].active_render = True
        return body

    @staticmethod
    def open_panels(me, ao):
        """A wide panel whose corners sit in the shut lines would be dark all over:
        look at the light a hand's width in from each corner instead."""
        tree = BVHTree.FromPolygons([v.co for v in me.vertices], [p.vertices for p in me.polygons])
        rng = random.Random(7)
        rays = []
        for _ in range(48):                                  # cosine-weighted, round +Z
            r, a = math.sqrt(rng.random()), rng.random() * math.tau
            rays.append(Vector((r * math.cos(a), r * math.sin(a), math.sqrt(1 - r * r))))
        for p in me.polygons:
            at = [me.vertices[v].co for v in p.vertices]
            if max((at[i] - at[i - 1]).length for i in range(len(at))) < 0.12:
                continue
            up = Vector((0, 0, 1)).rotation_difference(p.normal)
            for loop, co in zip(p.loop_indices, at):
                to = p.center - co
                spot = co + to * min(0.09 / max(to.length, 1e-6), 0.6) + p.normal * 0.004
                seen = sum(tree.ray_cast(spot, up @ r, 0.45)[0] is None for r in rays) / len(rays)
                ao[loop] = max(ao[loop], seen)

    def shade(self, objects):
        """Vertex colours: baked occlusion, and dirt thrown up from the road."""
        scene = bpy.context.scene
        scene.render.engine = "CYCLES"
        scene.cycles.samples = 48
        scene.world = scene.world or bpy.data.worlds.new("w")
        scene.world.light_settings.distance = 0.45
        bpy.ops.mesh.primitive_plane_add(size=9)
        road = bpy.context.object
        for o in objects:
            layer = o.data.color_attributes.new("ao", "BYTE_COLOR", "CORNER")
            o.data.color_attributes.active_color = layer
        for o in objects:
            bpy.ops.object.select_all(action="DESELECT")
            o.select_set(True)
            bpy.context.view_layer.objects.active = o
            bpy.ops.object.bake(type="AO", target="VERTEX_COLORS")
        for o in objects:
            me = o.data
            ao = [c.color[0] for c in me.color_attributes["ao"].data]
            self.open_panels(me, ao)
            layer = me.color_attributes.new("Color", "BYTE_COLOR", "CORNER")
            wheel = o.name.startswith("wheel")
            for loop in me.loops:
                p = me.vertices[loop.vertex_index].co
                if wheel:
                    dirt = 0.75
                elif o is not objects[0]:                        # what stands on the car, not in the spray
                    dirt = 0.0 if o.name == "helm" else 0.2
                else:
                    dirt = 0.9 * (1 - smooth(0.22 + self.lift, 0.68 + self.lift, p.z))
                    for axle in self.s["axles"]:                 # the spray behind each wheel
                        d = math.hypot((p.x - axle + 0.22) / 1.3, p.z - self.wheel)
                        dirt = max(dirt, 0.95 * (1 - smooth(0.34, 0.66, d)))
                    dirt = max(dirt, 0.6 * (1 - smooth(self.tail, self.tail + 0.25, p.x)) * (1 - smooth(0.7, 1.05, p.z)))
                    dirt = max(dirt, 0.12)
                layer.data[loop.index].color = (dirt, ao[loop.index], 0.0, 1.0)
            me.color_attributes.remove(me.color_attributes["ao"])
            me.color_attributes.active_color = me.color_attributes["Color"]
            me.color_attributes.render_color_index = 0
        bpy.data.objects.remove(road)

    def build(self):
        self.skin()
        self.cabin()
        self.lines()
        self.lips()
        self.bumper(True)
        self.bumper(False)
        self.lamps()
        self.fittings()
        self.inside()
        dress(self)
        body = self.join()
        wheels = self.wheels()
        for name, at in self.pose.items():
            e = bpy.data.objects.new("at_" + name, None)
            e.location = at
            bpy.context.scene.collection.objects.link(e)
        return body, wheels


def make(kind, bake=True, model=Car):
    bpy.ops.wm.read_homefile(use_empty=True)
    with bpy.context.temp_override(window=bpy.context.window_manager.windows[0]):
        car = model(kind)
        body, wheels = car.build()
        if bake:
            car.shade([body] + wheels + car.loose)
        tris = sum(len(p.vertices) - 2 for o in [body] + wheels + car.loose for p in o.data.polygons)
        print(f"{kind}: {tris} triangles, {[round(d, 2) for d in body.dimensions]} m")
        OUT.mkdir(parents=True, exist_ok=True)
        bpy.ops.wm.save_as_mainfile(filepath=str(HERE / f"{kind}.blend"), compress=True)
        bpy.ops.export_scene.gltf(filepath=str(OUT / f"{kind}.glb"), export_format="GLB", export_yup=True, export_apply=True,
                                  export_vertex_color="ACTIVE", export_all_vertex_colors=False, export_animations=False,
                                  export_image_format="NONE")          # the game hangs the pictures itself
        print("wrote", OUT / f"{kind}.glb", (OUT / f"{kind}.glb").stat().st_size // 1024, "KB")


if __name__ == "__main__":
    args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    from bus import Bus                                  # it needs this module's Car: only now
    for kind in [a for a in args if a in KINDS or a == "bus"] or [*KINDS, "bus"]:
        make(kind, "--no-bake" not in args, Bus if kind == "bus" else Car)
