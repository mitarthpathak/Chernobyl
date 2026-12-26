"""Build what people carry and work with, and what stands about where they do.

    python3 projects/11-street-things/textures.py             # the picture first
    blender -b --python projects/11-street-things/build.py    # -> game/assets/things/things.glb and things.blend

Metres, z up, fronts face -Y (in the game that is +Z).

Things for a hand have their origin where the fist closes, with +z on the side of
the thumb and -y away from the palm's owner. How they sit in each hand is worked out by
projects/06-townsfolk/build.py from the clip that goes with them. Everything
else stands on z = 0.

Materials: `matt`, `gloss`, `metal`, `sheet` (seen from both sides), `canopy`
(the same, tinted in the game) and `glow`.
"""
import math
import random
import sys
from pathlib import Path

import bpy
from mathutils import Matrix, Vector

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
sys.path.insert(0, str(HERE))
sys.path.insert(0, str(HERE.parent / "shared"))
from make import Make, placer                       # noqa: E402
from textures import REGIONS, SIZE                  # noqa: E402

TAU = math.tau
OUT = ROOT / "game/assets/things"
lay = placer(REGIONS, SIZE, 3)
Make.lay = staticmethod(lay)


def material(name):
    m = bpy.data.materials.get(name)
    if m:
        return m
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    nt = m.node_tree
    b = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
    t = nt.nodes.new("ShaderNodeTexImage")
    t.image = bpy.data.images.load(str(OUT / "things.jpg"), check_existing=True)
    nt.links.new(t.outputs["Color"], b.inputs["Base Color"])
    b.inputs["Roughness"].default_value = {"gloss": 0.32, "metal": 0.42}.get(name, 0.85)
    b.inputs["Metallic"].default_value = 0.9 if name == "metal" else 0.0
    if name == "glow":
        nt.links.new(t.outputs["Color"], b.inputs["Emission Color"])
        b.inputs["Emission Strength"].default_value = 3.0
    return m


Make.material = staticmethod(material)


# --- Shapes that come back ----------------------------------------------------------------

def lathe(m, profile, region, mat="matt", sides=20, at=Matrix(), span=(0, 1, 0, 1), flip=False):
    """profile: (radius, z) from top to bottom."""
    rows = [[at @ Vector((r * math.cos(a), r * math.sin(a), z)) for k in range(sides) for a in [k / sides * TAU]] for r, z in profile]
    return m.grid(rows, region, mat, True, flip, span, inset=3)


def box(m, size, at=Matrix(), region="grey", mat="matt", regions=None, bevel=0.004):
    """A box about its middle with its edges broken; `regions` by side: x- x+ y- y+ z- z+."""
    hx, hy, hz = (s / 2 for s in size)
    b = min(bevel, hx * 0.4, hy * 0.4, hz * 0.4)
    sides = {
        "x-": ((-1, 0, 0), (0, -1, 0)), "x+": ((1, 0, 0), (0, 1, 0)), "y-": ((0, -1, 0), (1, 0, 0)), "y+": ((0, 1, 0), (-1, 0, 0)),
        "z-": ((0, 0, -1), (1, 0, 0)), "z+": ((0, 0, 1), (1, 0, 0))}
    half = Vector((hx, hy, hz))
    corners = {}
    for name, (n, u) in sides.items():
        n, u = Vector(n), Vector(u)
        v = n.cross(u)
        e = Vector((abs(n.dot(half)), 0, 0)).x
        eu, ev = abs(u.dot(half)) - b, abs(v.dot(half)) - b
        ids = []
        for su, sv in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
            p = n * e + u * eu * su + v * ev * sv
            ids.append(m.point(at @ p))
            corners[(name, tuple(round(x) for x in (Vector((1, 1, 1)) if False else Vector((p.x / hx * 1.001, p.y / hy * 1.001, p.z / hz * 1.001)))))] = ids[-1]
        r = (regions or {}).get(name, region)
        m.face(ids, [lay(r, 0, 1), lay(r, 1, 1), lay(r, 1, 0), lay(r, 0, 0)], mat, False)
    names = list(sides)
    for i, a in enumerate(names):                    # the broken edges, then the corners
        for c in names[i + 1:]:
            na, nc = Vector(sides[a][0]), Vector(sides[c][0])
            if na.dot(nc):
                continue
            other = na.cross(nc)
            q = []
            for name, s in ((a, -1), (a, 1), (c, 1), (c, -1)):
                want = na + nc + other * s
                q.append(corners[(name, tuple(round(x) for x in want))])
            m.face(q, [lay(region, 0.4, 0.4), lay(region, 0.6, 0.4), lay(region, 0.6, 0.6), lay(region, 0.4, 0.6)], mat, False)
    for sx in (-1, 1):
        for sy in (-1, 1):
            for sz in (-1, 1):
                key = (sx, sy, sz)
                q = [corners[("x-" if sx < 0 else "x+", key)], corners[("y-" if sy < 0 else "y+", key)], corners[("z-" if sz < 0 else "z+", key)]]
                m.face(q, [lay(region, 0.4, 0.4), lay(region, 0.6, 0.4), lay(region, 0.5, 0.6)], mat, False)


def T(x=0.0, y=0.0, z=0.0):
    return Matrix.Translation((x, y, z))


def R(deg, axis):
    return Matrix.Rotation(math.radians(deg), 4, axis)


# --- In the hand --------------------------------------------------------------------------

def cup():
    m = Make("cup")
    lathe(m, [(0.0405, 0.048), (0.0395, 0.046), (0.030, -0.052), (0.028, -0.052), (0.0278, -0.049), (0.0, -0.049)], "cup", "matt", 22, span=(0, 1, 0, 1.0))
    lathe(m, [(0.0, 0.0545), (0.028, 0.0545), (0.0345, 0.058), (0.0385, 0.057), (0.0425, 0.050), (0.0425, 0.045), (0.0405, 0.0445)], "lid", "gloss", 22)
    return m.object()


def umbrella():
    m = Make("umbrella")
    top = 0.88
    m.tube([(0, 0, -0.10), (0, 0, 0.5), (0, 0, top + 0.035)], [0.0055, 0.0055, 0.004], "steel", 8, "metal")
    hook = [(0, 0, 0.075), (0, 0, -0.06), (0, 0, -0.105)] + [(0, 0.032 - 0.032 * math.cos(a), -0.105 - 0.032 * math.sin(a)) for a in (0.5, 1.05, 1.6, 2.1, 2.6, 3.1)]
    m.tube(hook, 0.0115, "wood", 10, "gloss")
    n, r, drop = 8, 0.50, 0.215
    rim = lambda a: (r * math.cos(a), r * math.sin(a), top - drop)

    def skin(a, t, pull):
        """t 0 at the tip .. 1 at the rim; `pull` 0 on a rib, 1 half way between two."""
        rr = r * math.sin(t * 1.38) / math.sin(1.38)
        z = top - drop * (1 - math.cos(t * 1.38)) / (1 - math.cos(1.38))
        rr *= 1 - 0.075 * pull * t ** 1.5
        return Vector((rr * math.cos(a), rr * math.sin(a), z - 0.012 * pull * math.sin(t * math.pi)))
    for k in range(n):
        rows = []
        for j in range(8):
            t = j / 7
            rows.append([skin((k + i / 6) / n * TAU, t, math.sin(i / 6 * math.pi)) for i in range(7)])
        m.grid(rows, "canopy", "canopy", False, False, inset=3)
        a = k / n * TAU
        m.tube([skin(a, t, 0) - Vector((0, 0, 0.006)) for t in (0.06, 0.3, 0.55, 0.8, 1.0)], 0.0022, "steel", 5, "metal", ends=False)
        out = skin(a, 0.55, 0) - Vector((0, 0, 0.007))
        m.tube([(0.009 * math.cos(a), 0.009 * math.sin(a), top - 0.33), out], 0.0018, "steel", 4, "metal", ends=False)
        m.tube([skin(a, 1.0, 0) - Vector((0, 0, 0.004)), Vector(rim(a)) * 1.02 + Vector((0, 0, -0.018 + (1 - 1.02) * (top - drop)))], 0.003, "steel", 5, "metal")
    lathe(m, [(0.012, top - 0.315), (0.013, top - 0.33), (0.012, top - 0.35), (0.006, top - 0.352)], "black", "gloss", 10)
    lathe(m, [(0.004, top + 0.04), (0.012, top + 0.006), (0.014, top - 0.002)], "black", "gloss", 10)
    return m.object()


def paper_open():
    """Held out in front: the reader sees the inside, everybody else the front page. The fold is z, the origin its middle."""
    m = Make("paper_open")
    wide, tall = 0.292, 0.41
    for side in (-1, 1):
        for layer, region in ((0.0, None), (0.004, None)):
            rows = []
            for j in range(9):
                v = j / 8
                row = []
                for i in range(9):
                    u = i / 8
                    x = side * wide * (u * 0.985)
                    y = -0.055 * math.sin(u * 1.9) + 0.012 * math.sin(v * 5 + side * u * 3) * u + 0.018 * (v - 0.5) ** 2 * 4 * u + layer * (0.4 + u)
                    row.append((x, y, tall * (0.5 - v) - 0.012 * u * math.sin(v * 3)))
                rows.append(row)
            front = layer == 0.0
            sheet = ("news_front" if side > 0 else "news_inside") if front else "news_inside"
            m.grid(rows, sheet, "matt", False, (side < 0) == front, span=(0, 1, 0, 1) if (side > 0) == front else (1, 0, 0, 1), inset=2)
    return m.object()


def paper_folded():
    m = Make("paper_folded")
    box(m, (0.295, 0.016, 0.205), region="paper", mat="matt", regions={"y-": "news_front", "y+": "news_inside"}, bevel=0.006)
    return m.object()


def shopping_bag():
    """A thin plastic bag, full, hanging from the fist."""
    m = Make("shopping_bag")
    rng = random.Random(4)
    rows = []
    for j in range(13):
        v = j / 12
        z = -0.15 - 0.36 * v
        w = 0.055 + 0.105 * min(1, v * 2.2) ** 0.7
        d = 0.012 + 0.085 * min(1, v * 1.7) ** 0.8
        if v > 0.9:
            w, d = w * 0.90, d * 0.86
        rows.append([Vector(((w + 0.010 * math.sin(k * 1.7 + v * 9)) * math.cos(a), (d + 0.012 * math.sin(k * 2.3 + v * 7)) * math.sin(a), z + rng.uniform(-0.004, 0.004)))
                     for k in range(20) for a in [k / 20 * TAU]])
    ids = m.grid(rows, "shopbag", "sheet", True, False, span=(0.75, 2.75, 0, 1) if False else (0, 1, 0, 1), inset=3)
    m.cap(ids[-1], "white", "sheet")
    for s in (-1, 1):
        for y in (-0.008, 0.008):
            m.grid([[Vector((s * (0.055 * (1 - t) + 0.006 * t) + e * (0.022 - 0.012 * t), y * (1 - t), -0.155 + 0.155 * t)) for e in (-1, 1)] for t in (0, 0.25, 0.5, 0.75, 1.0)],
                   "white", "sheet", False)
    box(m, (0.055, 0.055, 0.17), T(0.03, 0.0, -0.20) @ R(8, "Y"), "carton")
    m.tube([(-0.05, 0.0, -0.32), (-0.06, 0.0, -0.10)], 0.018, "bread", 8, "matt")
    return m.object()


def clipboard():
    """Origin at the lower edge, where a left hand takes it; the sheet looks at +y."""
    m = Make("clipboard")
    box(m, (0.235, 0.004, 0.32), T(0, 0, 0.10), "wood", "matt", bevel=0.0015)
    m.grid([[Vector((x, 0.0035 + 0.003 * (0.5 - v) ** 2, 0.245 - 0.29 * v)) for x in (0.105, 0.035, -0.035, -0.105)] for v in (0, 0.5, 1)], "clip", "sheet", False)
    box(m, (0.10, 0.012, 0.028), T(0, 0.008, 0.243), "chrome", "metal")
    m.tube([(-0.03, 0.013, 0.262), (0.03, 0.013, 0.262)], 0.006, "chrome", 8, "metal")
    return m.object()


def torch():
    """A policeman's long black light: +z is the beam."""
    m = Make("torch")
    lathe(m, [(0.0, 0.142), (0.024, 0.142)], "glass", "glow", 18)
    lathe(m, [(0.024, 0.140), (0.0285, 0.146), (0.029, 0.140), (0.028, 0.105), (0.019, 0.080), (0.0185, 0.0), (0.0185, -0.13), (0.021, -0.132), (0.021, -0.150), (0.017, -0.155), (0, -0.155)],
          "black", "gloss", 18)
    for z in (-0.10, -0.08, -0.06, -0.04, -0.02, 0.0, 0.02):
        lathe(m, [(0.0186, z + 0.004), (0.0200, z), (0.0186, z - 0.004)], "rubber", "matt", 18)
    return m.object()


def stick(m, low, high, r=0.0135):
    m.tube([(0, 0, high), (0, 0, high * 0.4), (0, 0, low * 0.5), (0, 0, low)], [r * 0.92, r, r, r * 0.95], "handle", 10, "matt")


def rake():
    """A lawn rake. The upper hand is at the origin, the tines are at the bottom and point to -y."""
    m = Make("rake")
    stick(m, -1.28, 0.13)
    lathe(m, [(0.0165, -1.20), (0.0165, -1.30), (0.010, -1.32)], "green", "gloss", 10)
    n = 20
    for i in range(n):
        s = (i / (n - 1) - 0.5) * 2
        a = s * 0.62
        end = Vector((math.sin(a) * 0.40, 0, -1.29 - 0.335 * math.cos(a)))
        start = Vector((s * 0.014, 0, -1.29))
        p = [start, start.lerp(end, 0.5), end, end + Vector((math.sin(a) * 0.006, -0.018, -0.012)), end + Vector((math.sin(a) * 0.004, -0.045, -0.022))]
        m.tube(p, [0.0024, 0.0024, 0.0024, 0.0022, 0.0015], "green", 4, "gloss", ends=False)
    for z, w in ((-0.17, 0.115), (-0.27, 0.185)):
        m.tube([(math.sin(k / 8 * 1.24 - 0.62) * w * 1.72, 0.003, -1.29 + z * math.cos((k / 8 - 0.5) * 1.24) * 1.02) for k in range(9)], 0.0035, "green", 4, "gloss")
    return m.object()


def broom():
    """A corn broom. The upper hand is at the origin; it is broad along x."""
    m = Make("broom")
    stick(m, -1.02, 0.13)
    rng = random.Random(9)
    rows = []
    for j in range(8):
        v = j / 7
        w = 0.030 + 0.135 * min(1.0, v * 1.7) ** 0.8 + 0.018 * v
        d = 0.026 + 0.012 * v
        rows.append([Vector((w * math.copysign(abs(math.cos(a)) ** 0.7, math.cos(a)) * (1 + 0.03 * math.sin(k * 5)), d * math.sin(a) + 0.012 * v * v,
                             -0.93 - 0.40 * v + (rng.uniform(-0.025, 0.012) if j == 7 else 0))) for k in range(26) for a in [k / 26 * TAU]])
    ids = m.grid(rows, "straw", "matt", True, False)
    m.cap(ids[-1], "straw", "matt")
    m.cap(ids[0], "straw", "matt")
    for z, w in ((-1.09, 0.128), (-1.12, 0.142), (-1.15, 0.152)):
        m.tube([(w * math.copysign(abs(math.cos(a)) ** 0.7, math.cos(a)), 0.035 * math.sin(a) + 0.003, z) for k in range(21) for a in [k / 20 * TAU]], 0.0022, "wire_red", 4, "matt", ends=False)
    return m.object()


def handset():
    """The earpiece is at +z; both ends look at +y (the face)."""
    m = Make("handset")
    m.tube([(0, 0.004, 0.092), (0, -0.013, 0.055), (0, -0.018, 0), (0, -0.013, -0.055), (0, 0.004, -0.092)], [0.0155, 0.0145, 0.0140, 0.0145, 0.0155], "black", 12, "gloss")
    for s in (-1, 1):
        lathe(m, [(0.0, 0.022), (0.021, 0.022), (0.0265, 0.017), (0.0265, 0.0), (0.021, -0.013), (0.0, -0.017)], "black", "gloss", 18, T(0, 0.012, 0.092 * s) @ R(-90 + 10 * s, "X"))
    lathe(m, [(0.006, 0.0), (0.007, -0.016), (0.005, -0.030)], "chrome", "metal", 8, T(0, 0.0, -0.108))
    return m.object()


def camera():
    """A single-lens reflex with its flash; the lens looks to -y."""
    m = Make("camera")
    box(m, (0.142, 0.042, 0.080), T(0, 0, 0), "black", "matt", bevel=0.006)
    box(m, (0.142, 0.043, 0.014), T(0, 0, 0.043), "steel", "metal", bevel=0.004)
    box(m, (0.046, 0.046, 0.030), T(0, -0.002, 0.056), "steel", "metal", bevel=0.008)
    lathe(m, [(0.030, 0.0), (0.032, 0.012), (0.032, 0.040), (0.029, 0.044), (0.026, 0.044), (0.022, 0.036)], "black", "gloss", 20, T(0, -0.021, -0.003) @ R(90, "X"))
    lathe(m, [(0.022, 0.036), (0.0, 0.040)], "wire_blue", "gloss", 20, T(0, -0.021, -0.003) @ R(90, "X"))
    box(m, (0.066, 0.052, 0.052), T(0, 0.0, 0.103), "black", "matt", bevel=0.005)
    box(m, (0.058, 0.004, 0.032), T(0, -0.027, 0.108), "glass", "glow", bevel=0.001)
    for x in (-0.050, 0.050):
        lathe(m, [(0.0, 0.010), (0.011, 0.010), (0.011, 0.0)], "steel", "metal", 12, T(x, 0, 0.050))
    m.tube([(-0.072, 0, 0.03), (-0.085, 0.05, -0.05), (-0.06, 0.10, -0.12), (0.0, 0.12, -0.14), (0.06, 0.10, -0.12), (0.085, 0.05, -0.05), (0.072, 0, 0.03)], 0.004, "leather", 5, "matt")
    return m.object()


def cigarette():
    m = Make("cigarette")
    m.tube([(0, 0, 0), (0, 0, 0.026)], 0.0038, "filter", 8, "matt")
    m.tube([(0, 0, 0.026), (0, 0, 0.060)], 0.0037, "paper", 8, "matt")
    m.tube([(0, 0, 0.060), (0, 0, 0.066)], [0.0037, 0.0028], "ember", 8, "glow")
    return m.object()


def parcel():
    m = Make("parcel")
    box(m, (0.38, 0.29, 0.22), T(0, 0, 0), "carton", "matt", bevel=0.003)
    m.grid([[Vector((x, y, 0.1115)) for x in (-0.03, 0.13)] for y in (0.06, -0.06)], "label", "matt", False, True, inset=1)
    m.grid([[Vector((x, -0.1462, z)) for x in (-0.13, 0.03)] for z in (0.07, -0.05)], "label", "matt", False, False, inset=1)
    return m.object()


def bread_tray():
    m = Make("bread_tray")
    box(m, (0.50, 0.32, 0.012), T(0, 0, -0.03), "wood", "matt")
    for y in (-0.155, 0.155):
        box(m, (0.50, 0.012, 0.05), T(0, y, -0.008), "wood", "matt")
    for x in (-0.245, 0.245):
        box(m, (0.012, 0.30, 0.05), T(x, 0, -0.008), "wood", "matt")
    rng = random.Random(2)
    for i in range(5):
        c = Vector((-0.185 + i * 0.0925 + rng.uniform(-0.006, 0.006), rng.uniform(-0.008, 0.008), 0.012))
        rows = []
        for j in range(9):
            v = j / 8
            y = -0.125 + 0.25 * v
            r = max(0.004, math.sin(max(0.02, min(0.98, v)) * math.pi) ** 0.45)
            rows.append([c + Vector((0.040 * r * math.cos(a), y, 0.034 * r * math.sin(a) * (1.15 if math.sin(a) > 0 else 0.75))) for k in range(12) for a in [k / 12 * TAU]])
        ids = [[m.point(p) for p in row] for row in rows]
        for j in range(8):
            for k in range(12):
                n = (k + 1) % 12
                v = lambda q: 0.75 - 0.72 * max(0.0, math.sin(q / 12 * TAU)) if math.sin(q / 12 * TAU) > 0 else 0.95
                m.face([ids[j][k], ids[j][n], ids[j + 1][n], ids[j + 1][k]],
                       [lay("bread", j / 8, v(k)), lay("bread", j / 8, v(k + 1)), lay("bread", (j + 1) / 8, v(k + 1)), lay("bread", (j + 1) / 8, v(k))], "matt", True)
    return m.object()


# --- On the ground ------------------------------------------------------------------------

def suitcase():
    m = Make("suitcase")
    box(m, (0.58, 0.17, 0.40), T(0, 0, 0.21), "leather", "matt", bevel=0.016)
    box(m, (0.584, 0.012, 0.404), T(0, 0.0, 0.21), "leather", "matt", bevel=0.004)
    for x in (-0.18, 0.18):
        box(m, (0.030, 0.176, 0.408), T(x, 0, 0.21), "leather", "matt", bevel=0.003)
        box(m, (0.036, 0.010, 0.045), T(x, -0.088, 0.33), "brass", "metal", bevel=0.002)
    m.tube([(-0.075, 0, 0.412), (-0.068, 0, 0.440), (0, 0, 0.448), (0.068, 0, 0.440), (0.075, 0, 0.412)], [0.008, 0.009, 0.010, 0.009, 0.008], "leather", 8, "matt")
    for x in (-0.27, 0.27):
        for z in (0.03, 0.39):
            for y in (-0.078, 0.078):
                box(m, (0.05, 0.022, 0.05), T(x, y, z), "brass", "metal", bevel=0.006)
    return m.object()


def toolbox():
    m = Make("toolbox")
    box(m, (0.46, 0.20, 0.15), T(0, 0, 0.08), "red", "gloss", bevel=0.005)
    rows = [[Vector((x, y, z)) for y, z in ((-0.10, 0.155), (-0.092, 0.19), (-0.045, 0.222), (0.045, 0.222), (0.092, 0.19), (0.10, 0.155))] for x in (-0.23, 0.23)]
    ids = m.grid(rows, "red", "gloss", False, False, smooth=False)
    m.cap(ids[0], "red", "gloss"), m.cap(ids[1], "red", "gloss")
    m.tube([(-0.09, 0, 0.222), (-0.085, 0, 0.256), (0.085, 0, 0.256), (0.09, 0, 0.222)], 0.007, "black", 8, "gloss")
    for x in (-0.13, 0.13):
        box(m, (0.035, 0.010, 0.05), T(x, -0.102, 0.15), "chrome", "metal", bevel=0.002)
    return m.object()


def cone():
    m = Make("cone")
    box(m, (0.36, 0.36, 0.028), T(0, 0, 0.016), "rubber", "matt", bevel=0.008)
    lathe(m, [(0.024, 0.70), (0.030, 0.695), (0.128, 0.032)], "cone", "matt", 20)
    lathe(m, [(0.022, 0.66), (0.022, 0.70), (0.026, 0.70)], "orange", "matt", 20)
    return m.object()


def work_lamp():
    """A halogen lamp on a stand; it shines to -y, a little down."""
    m = Make("work_lamp")
    for k in range(3):
        a = k / 3 * TAU + 0.5
        m.tube([(0, 0, 0.46), (0.36 * math.cos(a), 0.36 * math.sin(a), 0.012)], 0.010, "yellow", 8, "gloss")
        m.tube([(0, 0, 0.16), (0.21 * math.cos(a), 0.21 * math.sin(a), 0.20)], 0.005, "yellow", 6, "gloss")
    m.tube([(0, 0, 0.10), (0, 0, 1.42)], 0.013, "yellow", 10, "gloss")
    head = T(0, -0.02, 1.50) @ R(-12, "X")
    box(m, (0.24, 0.085, 0.16), head, "yellow", "gloss", bevel=0.010)
    box(m, (0.205, 0.006, 0.120), head @ T(0, -0.044, 0), "glass", "glow", bevel=0.001)
    for i in range(7):
        m.tube([head @ Vector((-0.10 + i * 0.0333, -0.052, -0.066)), head @ Vector((-0.10 + i * 0.0333, -0.052, 0.066))], 0.0018, "steel", 4, "metal")
    m.tube([head @ Vector((-0.13, 0, 0)), head @ Vector((-0.135, 0, -0.10)), head @ Vector((0.135, 0, -0.10)), head @ Vector((0.13, 0, 0))], 0.006, "black", 6, "gloss")
    m.tube([(0.0, 0.03, 1.46), (0.03, 0.08, 1.0), (0.06, 0.10, 0.4), (0.12, 0.14, 0.02), (0.5, 0.35, 0.010)], 0.005, "black", 6, "matt")
    return m.object()


def pole_box():
    """An open cabinet strapped to a pole at y = 0; it looks to -y. Its foot is at z = 0."""
    m = Make("pole_box")
    w, d, h = 0.42, 0.20, 0.62
    box(m, (w, 0.010, h), T(0, -0.02, h / 2), "cabinet", "matt", bevel=0.002)
    for x in (-w / 2, w / 2):
        box(m, (0.008, d, h), T(x, -d / 2 - 0.015, h / 2), "cabinet", "matt", bevel=0.002)
    for z in (0, h):
        box(m, (w, d, 0.008), T(0, -d / 2 - 0.015, z), "cabinet", "matt", bevel=0.002)
    m.grid([[Vector((x, -0.060, z)) for x in (-0.17, 0.17)] for z in (0.58, 0.05)], "panel", "matt", False, False)
    door = T(w / 2 + 0.004, -d - 0.012, 0) @ R(118, "Z")
    box(m, (w, 0.010, h), door @ T(-w / 2, 0, h / 2), "cabinet", "matt", bevel=0.002)
    rng = random.Random(3)
    for k in range(9):
        x = -0.15 + rng.random() * 0.30
        low = Vector((x + rng.uniform(-0.05, 0.05), -0.16 - rng.random() * 0.10, 0.10 + rng.random() * 0.12))
        m.tube([(x, -0.065, 0.12 + rng.random() * 0.36), (x + rng.uniform(-0.03, 0.03), -0.13, 0.28 + rng.random() * 0.12), low, (x * 0.7, -0.07, 0.03)], 0.0034,
               ["wire_red", "wire_blue", "black", "copper", "white"][k % 5], 5, "gloss")
    for z in (0.12, 0.50):
        m.tube([(0.17 * math.cos(a), 0.15 + 0.16 * math.sin(a), z) for k in range(13) for a in [math.pi + k / 12 * -math.pi]] if False else
               [(-0.19, -0.02, z), (-0.17, 0.10, z), (-0.11, 0.24, z), (0.0, 0.29, z), (0.11, 0.24, z), (0.17, 0.10, z), (0.19, -0.02, z)], 0.006, "steel", 4, "metal")
    m.tube([(0.0, -0.09, 0.62), (0.0, -0.09, 0.9), (0.0, -0.05, 1.3), (0.0, -0.05, 2.2)], 0.020, "steel", 8, "metal")
    return m.object()


def fire_barrel():
    m = Make("fire_barrel")
    rng = random.Random(6)
    r, h = 0.292, 0.88
    prof = [(r + 0.008, h), (r + 0.010, h - 0.012), (r, h - 0.024), (r, h * 0.70), (r + 0.010, h * 0.68), (r + 0.010, h * 0.665), (r, h * 0.645), (r, h * 0.36), (r + 0.010, h * 0.34), (r + 0.010, h * 0.325), (r, h * 0.305), (r, 0.02), (r + 0.006, 0.008), (r + 0.004, 0.0)]
    rows = [[Vector((rr * math.cos(a), rr * math.sin(a), z)) for k in range(28) for a in [k / 28 * TAU]] for rr, z in prof]
    for row in rows:                                         # it has been knocked about
        for p in row:
            a = math.atan2(p.y, p.x)
            p.x *= 1 - 0.035 * math.exp(-((a - 0.9) / 0.35) ** 2) * math.exp(-((p.z - 0.5) / 0.16) ** 2)
            p.y *= 1 - 0.035 * math.exp(-((a - 0.9) / 0.35) ** 2) * math.exp(-((p.z - 0.5) / 0.16) ** 2)
    ids = [[m.point(p) for p in row] for row in rows]
    holes = {(k, j) for k in (1, 6, 11, 15, 20, 25) for j in (11,)}
    for j in range(len(rows) - 1):
        for k in range(28):
            n = (k + 1) % 28
            v0, v1 = 1 - prof[j][1] / h, 1 - prof[j + 1][1] / h
            m.face([ids[j][k], ids[j + 1][k], ids[j + 1][n], ids[j][n]], [lay("drum", k / 28, v0), lay("drum", k / 28, v1), lay("drum", (k + 1) / 28, v1), lay("drum", (k + 1) / 28, v0)], "matt", True)
    lathe(m, [(r + 0.008, h), (r - 0.004, h - 0.003), (r - 0.006, 0.52)], "coal", "matt", 28, flip=True)
    m.grid([[Vector((rr * math.cos(a), rr * math.sin(a), 0.60 - 0.05 * rr / r + 0.02 * math.sin(k * 3.1 + rr * 30))) for k in range(16) for a in [k / 16 * TAU]] for rr in (0.02, 0.10, 0.19, 0.285)], "ember", "glow", True, True)
    for i in range(9):
        a, b = rng.uniform(0, TAU), rng.uniform(-0.5, 0.5)
        p = Vector((0.16 * math.cos(a), 0.16 * math.sin(a), 0.58))
        q = Vector((0.23 * math.cos(a + math.pi + b), 0.23 * math.sin(a + math.pi + b), rng.uniform(0.80, 1.06)))
        s = rng.uniform(0.018, 0.034)
        m.tube([p, p.lerp(q, 0.5), q], [s, s, s * 0.9], "coal" if i % 3 else "wood", 6, "matt")
    del holes
    return m.object()


def crate():
    """An old bottle crate to sit on."""
    m = Make("crate")
    for z in (0.05, 0.165, 0.28):
        for y in (-0.165, 0.165):
            box(m, (0.46, 0.014, 0.085), T(0, y, z), "wood", "matt", bevel=0.002)
        for x in (-0.223, 0.223):
            box(m, (0.014, 0.316, 0.085), T(x, 0, z), "wood", "matt", bevel=0.002)
    for i in range(4):
        box(m, (0.46, 0.078, 0.014), T(0, -0.128 + i * 0.0855, 0.33), "wood", "matt", bevel=0.002)
    for x in (-0.208, 0.208):
        for y in (-0.15, 0.15):
            box(m, (0.025, 0.025, 0.32), T(x, y, 0.163), "wood", "matt", bevel=0.002)
    return m.object()


def leaf_heap():
    m = Make("leaf_heap")
    rng = random.Random(12)
    m.grid([[Vector((0.62 * q * math.cos(a), 0.52 * q * math.sin(a), 0.23 * (1 - q * q) - 0.012)) for k in range(18) for a in [k / 18 * TAU]] for q in (0.02, 0.3, 0.55, 0.78, 1.0)], "leather", "matt")
    for i in range(420):
        a, q = rng.uniform(0, TAU), rng.random() ** 0.6
        p = Vector((0.62 * q * math.cos(a), 0.52 * q * math.sin(a), 0.24 * (1 - q * q) + rng.uniform(0, 0.02)))
        t = Matrix.Translation(p) @ Matrix.Rotation(rng.uniform(0, TAU), 4, "Z") @ Matrix.Rotation(rng.uniform(-0.7, 0.7), 4, "X") @ Matrix.Rotation(rng.uniform(-0.7, 0.7), 4, "Y")
        s = rng.uniform(0.035, 0.065)
        region = rng.choice(["wood", "wood", "copper", "filter", "leather", "handle"])
        out = [(0, 0), (0.45, 0.35), (0.95, 0.42), (0.55, 0.75), (0.62, 1.2), (0, 1.55), (-0.62, 1.2), (-0.55, 0.75), (-0.95, 0.42), (-0.45, 0.35)]
        ids = [m.point(t @ Vector((x * s, y * s, abs(x) * s * 0.35))) for x, y in out]
        mid = m.point(t @ Vector((0, 0.7 * s, 0)))
        for j in range(len(ids)):
            n = (j + 1) % len(ids)
            m.face([mid, ids[j], ids[n]], [lay(region, 0.5, 0.5), lay(region, 0.5 + out[j][0] * 0.4, 0.2 + out[j][1] * 0.4), lay(region, 0.5 + out[n][0] * 0.4, 0.2 + out[n][1] * 0.4)], "sheet", True)
    return m.object()


HELD = (cup, umbrella, paper_open, paper_folded, shopping_bag, clipboard, torch, rake, broom, handset, camera, cigarette, parcel, bread_tray)
PLACED = (suitcase, toolbox, cone, work_lamp, pole_box, fire_barrel, crate, leaf_heap)


def main():
    bpy.ops.wm.read_homefile(use_empty=True)
    OUT.mkdir(parents=True, exist_ok=True)
    for make in HELD + PLACED:
        o = make()
        o.data.validate()
        print(f"  {o.name:14s} {sum(len(p.vertices) - 2 for p in o.data.polygons):6d} triangles  {tuple(round(x, 2) for x in o.dimensions)}")
    bpy.ops.export_scene.gltf(filepath=str(OUT / "things.glb"), export_format="GLB", export_yup=True, export_apply=True, export_image_format="NONE",
                              export_materials="EXPORT", export_animations=False, export_normals=True, export_tangents=False)
    for i, o in enumerate(sorted(bpy.data.objects, key=lambda o: o.name)):       # set out in rows, for the .blend only
        o.location = (i % 7 * 1.3, i // 7 * 1.8, 0)
    bpy.ops.wm.save_as_mainfile(filepath=str(HERE / "things.blend"), compress=True, relative_remap=True)
    print("  ", OUT / "things.glb", (OUT / "things.glb").stat().st_size // 1000, "kB")


if __name__ == "__main__":
    main()
