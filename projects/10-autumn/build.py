"""Build the harvest things: pumpkins, jack-o'-lanterns, corn, hay, a scarecrow, a wreath, pots of mums.

    python3 projects/10-autumn/textures.py                # the picture first
    blender -b --python projects/10-autumn/build.py       # -> game/assets/autumn/autumn.glb and autumn.blend

Metres, z up, fronts face -Y (in the game that is +Z). Every object stands on
z = 0 at its own origin, but for the wreath, whose back is at y = 0, and the
broken pieces, which lie about their middle.

Materials: `skin` (waxy), `dull`, `glow` (the flesh a candle lights) and `flame`.
"""
import math
import random
import sys
from pathlib import Path

import bmesh
import bpy
from mathutils import Matrix, Vector, noise

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
sys.path.insert(0, str(HERE))
sys.path.insert(0, str(HERE.parent / "shared"))
from make import Make, placer                       # noqa: E402
from textures import REGIONS, RIBS, SIZE            # noqa: E402

TAU = math.tau
OUT = ROOT / "game/assets/autumn"


lay = placer(REGIONS, SIZE)
Make.lay = staticmethod(lay)


def material(name):
    m = bpy.data.materials.get(name)
    if m:
        return m
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    nt = m.node_tree
    b = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
    if name == "flame":
        b.inputs["Base Color"].default_value = (1, 0.6, 0.2, 1)
        b.inputs["Emission Color"].default_value = (1, 0.55, 0.16, 1)
        b.inputs["Emission Strength"].default_value = 6.0
        return m
    t = nt.nodes.new("ShaderNodeTexImage")
    t.image = bpy.data.images.load(str(OUT / "autumn.jpg"), check_existing=True)
    nt.links.new(t.outputs["Color"], b.inputs["Base Color"])
    b.inputs["Roughness"].default_value = 0.48 if name == "skin" else 0.92
    return m


Make.material = staticmethod(material)


# --- Pumpkins ---------------------------------------------------------------------------------

class Gourd:
    """The outside of one pumpkin as a function of the angle round it and the way down from the stem."""

    def __init__(self, seed, r, squash=0.8, depth=0.10, lean=0.0, full=0.80, dimple=0.12):
        self.r, self.squash, self.depth, self.lean, self.full, self.dimple = r, squash, depth, lean, full, dimple
        rng = random.Random(seed)
        self.off = Vector((rng.uniform(0, 99), rng.uniform(0, 99), rng.uniform(0, 99)))
        w = [rng.uniform(0.78, 1.25) for _ in range(RIBS)]
        self.edge = [0.0]
        for x in w:
            self.edge.append(self.edge[-1] + x / sum(w))
        self.low = 0.0
        self.low = -min(self.at(a / 24, 0.5 + 0.5 * b / 20).z for a in range(24) for b in range(21))

    def at(self, u, t, inner=0.0):
        """u 0..1 round, t 0..1 from the stem to the bottom; `inner` metres under the skin."""
        u %= 1.0
        phi = math.pi * (0.055 + 0.93 * t)
        k = min(int(u * RIBS), RIBS - 1)
        f = u * RIBS - k
        angle = (self.edge[k] + (self.edge[k + 1] - self.edge[k]) * f) * TAU
        bulge = math.sin(math.pi * f) ** 0.6 if 0 < f < 1 else 0.0
        flat = max(math.sin(phi), 0.0)
        r = self.r * (1 - self.depth * (1 - bulge) * (0.55 + 0.45 * flat)) if inner == 0 else self.r * (1 - self.depth) - inner
        s = flat ** self.full
        x, y = math.cos(angle) * s * r, math.sin(angle) * s * r
        z = self.squash * r * math.cos(phi)
        z -= self.dimple * r * math.exp(-(phi / 0.45) ** 2) * (1.0 + 0.5 * (1 - bulge if inner == 0 else 0))
        z += 0.10 * r * math.exp(-((math.pi - phi) / 0.45) ** 2)
        p = Vector((x, y, z))
        n = noise.noise(p * (1.3 / self.r) + self.off)
        p *= 1.0 + 0.055 * n
        p.x += self.lean * p.z
        p.z += self.low
        return p


def stem(m, g, seed, long=0.055, thick=0.016):
    rng = random.Random(seed)
    foot = sum((g.at(i / 8, 0.0) for i in range(8)), Vector()) / 8
    way = Vector((rng.uniform(-1, 1), rng.uniform(-1, 1), 0)).normalized()
    path = [foot + Vector((0, 0, -0.008)) + way * (long * 0.55 * (k / 5) ** 2) + Vector((0, 0, long * k / 5 * (1 - 0.15 * k / 5))) for k in range(6)]
    m.tube(path, [thick * x for x in (1.9, 1.25, 1.0, 0.92, 0.95, 1.12)], "stem", 10, "dull", twist=0.13, ridge=0.22)


def pumpkin(name, g, region, seed, seg=60, rows=20, **kw):
    m = Make(name)
    ids = m.grid([[g.at(i / seg, j / rows) for i in range(seg)] for j in range(rows + 1)], region, "skin", inset=1)
    m.cap(ids[0], "stem", "dull", True)
    m.cap(ids[-1], region, "skin")
    stem(m, g, seed, **kw)
    return m.object()


TRI = lambda x: 1 - 4 * abs((x % 1.0) - 0.5)          # -1..1, a zigzag

FACES = {
    # polygons in x, z of the front, in radii of the pumpkin from its middle
    "a": [[(-0.52, 0.16), (-0.20, 0.10), (-0.34, 0.46)], [(0.20, 0.10), (0.52, 0.16), (0.36, 0.46)], [(-0.09, -0.06), (0.09, -0.06), (0.0, 0.12)],
          [(-0.66, -0.12), (-0.46, -0.24), (-0.36, -0.13), (-0.24, -0.29), (-0.10, -0.31), (-0.06, -0.18), (0.08, -0.18), (0.11, -0.31), (0.27, -0.28), (0.36, -0.14), (0.47, -0.24), (0.66, -0.12),
           (0.50, -0.40), (0.33, -0.50), (0.26, -0.40), (0.12, -0.42), (0.08, -0.56), (-0.14, -0.55), (-0.18, -0.42), (-0.32, -0.40), (-0.38, -0.47), (-0.54, -0.34)]],
    "b": [[(-0.60, 0.44), (-0.14, 0.14), (-0.30, 0.06), (-0.52, 0.14)], [(0.60, 0.46), (0.52, 0.14), (0.28, 0.06), (0.14, 0.16)], [(-0.06, -0.04), (0.07, -0.05), (0.03, 0.07), (-0.02, 0.07)],
          [(-0.62, -0.20), (-0.48, -0.16), (-0.40, -0.30), (-0.30, -0.15), (-0.20, -0.32), (-0.10, -0.15), (0.0, -0.33), (0.10, -0.15), (0.20, -0.32), (0.31, -0.16), (0.40, -0.31), (0.49, -0.15), (0.63, -0.21),
           (0.52, -0.42), (0.42, -0.36), (0.33, -0.53), (0.23, -0.38), (0.13, -0.56), (0.03, -0.39), (-0.08, -0.56), (-0.17, -0.38), (-0.28, -0.53), (-0.37, -0.36), (-0.50, -0.42)]],
    "c": [[(-0.36 + 0.15 * math.cos(k / 14 * TAU), 0.24 + 0.17 * math.sin(k / 14 * TAU)) for k in range(14)],
          [(0.33 + 0.12 * math.cos(k / 14 * TAU), 0.27 + 0.13 * math.sin(k / 14 * TAU)) for k in range(14)],
          [(0.02 + (0.36 + 0.03 * TRI(k / 22 * 5)) * math.cos(k / 22 * TAU), -0.30 + (0.19 + 0.03 * TRI(k / 22 * 5)) * math.sin(k / 22 * TAU)) for k in range(22)]],
}


def lantern(name, g, face, region, seed, wall=0.017):
    """Hollow, with a lid cut in a zigzag, a face cut through the front, and a candle inside."""
    seg, rows = 72, 24
    cut = lambda u: 0.235 + 0.017 * TRI(u * 11)
    end = 0.985

    def part(name, a, b, turn):
        m = Make(name)
        at = lambda i, j, inner: turn @ g.at(i / seg, a(i / seg) + (b(i / seg) - a(i / seg)) * j / n, inner)
        n = rows if name.endswith("body") else 6
        span = (0, 1, a(0.25), b(0.25))
        out = m.grid([[at(i, j, 0) for i in range(seg)] for j in range(n + 1)], region, "skin", span=span, inset=1)
        inn = m.grid([[at(i, j, wall) for i in range(seg)] for j in range(n + 1)], "flesh", "glow", flip=True, span=span)
        top, low = (0, n) if name.endswith("body") else (n, 0)
        for i in range(seg):
            k = (i + 1) % seg
            q = [out[top][i], out[top][k], inn[top][k], inn[top][i]]
            t = [lay("flesh", x, y) for x, y in ((i / seg, 0.1), ((i + 1) / seg, 0.1), ((i + 1) / seg, 0.2), (i / seg, 0.2))]
            m.face(q if top == 0 else q[::-1], t if top == 0 else t[::-1], "glow")
        m.cap(out[low], region if low else "stem", "skin" if low else "dull", low == 0)
        m.cap(inn[low], "flesh", "glow", low != 0)
        return m

    body = part(name + "_body", cut, lambda u: end, Matrix.Identity(4))
    mid = g.at(0, 0.235)
    turn = Matrix.Translation((0.004, 0.002, 0.004)) @ Matrix.Translation(Vector((0, 0, mid.z))) @ Matrix.Rotation(0.05, 4, "X") @ Matrix.Rotation(0.09, 4, "Z") @ Matrix.Translation(Vector((0, 0, -mid.z)))
    lid = part(name + "_lid", lambda u: 0.0, lambda u: cut(u) - 0.010, turn)
    ob = body.object()
    # the face: cutters pushed through the front
    c = Make(name + "_cut")
    centre = g.at(0.75, 0.52).z
    rng = random.Random(seed)
    for poly in FACES[face]:
        area = sum(poly[i - 1][0] * poly[i][1] - poly[i][0] * poly[i - 1][1] for i in range(len(poly)))
        if area < 0:
            poly = poly[::-1]
        r = g.r
        pts = [(x * r + rng.uniform(-0.002, 0.002), centre + z * r * 0.92 + rng.uniform(-0.002, 0.002)) for x, z in poly]
        near = [c.point((x * 1.06, -g.r * 1.5, centre + (z - centre) * 1.06)) for x, z in pts]
        far = [c.point((x * 0.95, -g.r * 0.18, centre + (z - centre) * 0.95)) for x, z in pts]
        n = len(pts)
        c.face(near, [lay("flesh", 0.5 + x / r * 0.4, 0.5 + z / r * 0.1) for x, z in pts], "glow", False)
        c.face(far[::-1], [lay("flesh", 0.5 + x / r * 0.4, 0.5) for x, z in pts][::-1], "glow", False)
        for i in range(n):
            j = (i + 1) % n
            c.face([near[j], near[i], far[i], far[j]], [lay("flesh", *t) for t in ((j / n, 0.1), (i / n, 0.1), (i / n, 0.5), (j / n, 0.5))], "glow", False)
    cutter = c.object()
    mod = ob.modifiers.new("face", "BOOLEAN")
    mod.operation, mod.object, mod.solver = "DIFFERENCE", cutter, "EXACT"
    if hasattr(mod, "material_mode"):
        mod.material_mode = "TRANSFER"
    bpy.context.view_layer.objects.active = ob
    ob.select_set(True)
    before = len(ob.data.polygons)
    bpy.ops.object.modifier_apply(modifier="face")
    bpy.data.objects.remove(cutter)
    top = lid.object()
    s = Make(name + "_stem")
    stem(s, g, seed)
    st = s.object()
    st.data.transform(turn)
    # a stub of candle and its flame
    w = Make(name + "_candle")
    floor = g.at(0, 0.98, wall).z + 0.002
    w.tube([(0, 0, floor), (0, 0, floor + 0.035)], [0.019, 0.018], "wax", 12)
    w.tube([(0, 0, floor + 0.034), (0.001, 0, floor + 0.043)], 0.0012, "soot", 4)
    join([ob, top, st, w.object()], name)
    f = Make(name + "_flame")
    z = floor + 0.042
    f.tube([(0, 0, z - 0.004), (0, 0, z + 0.003), (0, 0, z + 0.010), (0, 0, z + 0.020), (0, 0, z + 0.034)], [0.0015, 0.0050, 0.0062, 0.0040, 0.0004], "wax", 8, "flame")
    f.object()
    print("  ", name, "faces", before, "->", len(ob.data.polygons), "candle", round(z, 3), "tall", round(max(v.co.z for v in ob.data.vertices), 3))
    return ob


def join(objects, name):
    for o in bpy.context.selected_objects:
        o.select_set(False)
    for o in objects:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objects[0]
    bpy.ops.object.join()
    objects[0].name = objects[0].data.name = name
    return objects[0]


def sunk(src, name):
    """A lantern weeks later: fallen in on itself, gone soft and grey."""
    o = src.copy()
    o.data = src.data.copy()
    o.name = o.data.name = name
    bpy.context.scene.collection.objects.link(o)
    high = max(v.co.z for v in o.data.vertices)
    for v in o.data.vertices:
        t = max(v.co.z / high, 0.0)
        n = noise.noise(v.co * 9.0)
        v.co.z *= 1 - 0.42 * t * (1.0 + 0.5 * n)
        v.co.z -= 0.040 * t * max(-v.co.y, 0) / 0.15
        v.co.x *= 1 + 0.16 * math.sin(math.pi * min(t * 1.2, 1.0)) - 0.12 * t
        v.co.y = v.co.y * (1 + 0.10 * math.sin(math.pi * min(t * 1.2, 1.0)) - 0.12 * t) - 0.012 * t
    x0, y0, x1, y1 = REGIONS["orange"]
    layer = o.data.uv_layers.active.data
    skin = [i for i, m in enumerate(o.data.materials) if m.name == "skin"][0]
    for p in o.data.polygons:
        if p.material_index == skin:
            for k in p.loop_indices:
                x, y = layer[k].uv
                layer[k].uv = lay("rotten", min(max((x * SIZE - x0) / (x1 - x0), 0), 1), min(max(((1 - y) * SIZE - y0) / (y1 - y0), 0), 1))
    return o


def shards(g, region):
    """The pieces it breaks into, each about its own middle."""
    rng = random.Random(5)
    for k, (u, wide, t0, t1) in enumerate(((0.0, 0.20, 0.05, 0.50), (0.21, 0.15, 0.10, 0.62), (0.40, 0.22, 0.02, 0.44), (0.10, 0.17, 0.52, 0.95), (0.55, 0.14, 0.45, 0.80), (0.75, 0.10, 0.20, 0.45))):
        m = Make(f"shard_{k}")
        a, b = 10, 8
        side = [rng.uniform(-0.03, 0.03) for _ in range(40)]
        at = lambda i, j, inner: g.at(u + wide * i / a + side[j] * (0.5 if i in (0, a) else 0) + side[20 + j] * 0.5, t0 + (t1 - t0) * j / b + side[i] * (1.2 if j in (0, b) else 0), inner)
        out = [[at(i, j, 0) for i in range(a + 1)] for j in range(b + 1)]
        inn = [[at(i, j, 0.017) for i in range(a + 1)] for j in range(b + 1)]
        mid = sum((p for r in out for p in r), Vector()) / ((a + 1) * (b + 1))
        out, inn = [[p - mid for p in r] for r in out], [[p - mid for p in r] for r in inn]
        o = m.grid(out, region, "skin", False, span=(u % 1, u % 1 + wide, t0, t1))
        i_ = m.grid(inn, "flesh", "glow", False, True)
        rim = [(0, i) for i in range(a)] + [(j, a) for j in range(b)] + [(b, i) for i in range(a, 0, -1)] + [(j, 0) for j in range(b, 0, -1)]
        for n in range(len(rim)):
            (j0, i0), (j1, i1) = rim[n], rim[(n + 1) % len(rim)]
            m.face([o[j0][i0], o[j1][i1], i_[j1][i1], i_[j0][i0]], [lay("flesh", x, y) for x, y in ((0.1, 0.1), (0.3, 0.1), (0.3, 0.2), (0.1, 0.2))], "glow", False)
        m.object()


# --- Straw and corn ----------------------------------------------------------------------------

def bale():
    rng = random.Random(9)
    m = Make("hay_bale")
    X, Y, Z = 0.94, 0.46, 0.38

    def out(p):
        q = Vector((max(-1, min(1, p.x / (X / 2))), max(-1, min(1, p.y / (Y / 2))), max(-1, min(1, (p.z - Z / 2) / (Z / 2)))))
        edge = sorted(abs(c) for c in q)[1]
        s = 1 - 0.055 * max(edge - 0.72, 0) / 0.28
        n = noise.noise(p * 7.0) * 0.016 + noise.noise(p * 23.0) * 0.007
        tie = sum(math.exp(-((p.x - t) / 0.03) ** 2) for t in (-0.17, 0.17)) * 0.020              # pulled in by the twine
        d = Vector((q.x if abs(q.x) == 1 else 0, q.y if abs(q.y) == 1 else 0, q.z if abs(q.z) == 1 else 0))
        c = Vector((0, 0, Z / 2))
        return c + (p - c) * s + d.normalized() * (n - tie)

    def side(a, b, o, region, na, nb, span):
        m.grid([[out(Vector(o) + Vector(a) * (i / na) + Vector(b) * (j / nb)) for i in range(na + 1)] for j in range(nb + 1)], region, "dull", False, span=span)

    x, y = X / 2, Y / 2
    side((X, 0, 0), (0, 0, -Z), (-x, -y, Z), "hay", 28, 8, (0, 0.95, 0, 0.74))
    side((-X, 0, 0), (0, 0, -Z), (x, y, Z), "hay", 28, 8, (0.05, 1, 0.26, 1))
    side((X, 0, 0), (0, -Y, 0), (-x, y, Z), "hay", 28, 10, (0.02, 0.97, 0.05, 0.95))
    side((X, 0, 0), (0, Y, 0), (-x, -y, 0), "hay", 8, 4, (0, 1, 0, 1))
    side((0, -Y, 0), (0, 0, -Z), (-x, y, Z), "hay_end", 10, 8, (0, 1, 0, 0.85))
    side((0, Y, 0), (0, 0, -Z), (x, -y, Z), "hay_end", 10, 8, (0, 1, 0.1, 0.95))
    for t in (-0.17, 0.17):
        ring = []
        for k in range(24):
            a = k / 24 * TAU
            c, s = math.cos(a), math.sin(a)
            e = 0.12
            ring.append(Vector((t + 0.004 * math.sin(k), math.copysign(abs(c) ** e, c) * (y - 0.016), Z / 2 + math.copysign(abs(s) ** e, s) * (Z / 2 - 0.016))))
        m.tube(ring + ring[:1], 0.0035, "twine", 4, ends=False)
    for _ in range(170):                                             # loose straws
        f = rng.randrange(5)
        p = Vector((rng.uniform(-x, x), rng.uniform(-y, y), rng.uniform(0.03, Z)))
        n = [Vector((0, -1, 0)), Vector((0, 1, 0)), Vector((0, 0, 1)), Vector((1, 0, 0)), Vector((-1, 0, 0))][f]
        p = Vector((p.x if f < 3 else n.x * x, p.y if f > 1 else n.y * y, p.z if f != 2 else Z))
        straw(m, out(p) - n * 0.01, (n * rng.uniform(0.15, 0.9) + Vector((rng.uniform(-1, 1), rng.uniform(-1, 1), rng.uniform(-0.9, 0.5)))).normalized(), rng.uniform(0.04, 0.13), rng)
    return m.object()


def straw(m, p, d, long, rng, wide=0.0016, region="straw"):
    s = d.orthogonal().normalized()
    s = (Matrix.Rotation(rng.uniform(0, TAU), 3, d) @ s) * wide
    bend = Vector((rng.uniform(-1, 1), rng.uniform(-1, 1), rng.uniform(-1.2, 0.2))) * long * 0.18
    rows = [[p - s, p + s], [p + d * long * 0.5 + bend * 0.4 - s, p + d * long * 0.5 + bend * 0.4 + s], [p + d * long + bend - s * 0.5, p + d * long + bend + s * 0.5]]
    m.grid(rows, region, "dull", False, span=(0.2, 0.5, 0.1, 0.9))


def corn(seed):
    """A shock of dry stalks, tied where a porch post takes the string."""
    rng = random.Random(seed)
    m = Make(f"corn_{seed}")
    for k in range(9):
        a = k / 9 * TAU + rng.uniform(-0.25, 0.25)
        r = 0.17 if k else 0.03
        foot = Vector((math.cos(a) * r, math.sin(a) * r, 0))
        tie = Vector((math.cos(a) * 0.055, math.sin(a) * 0.055, 1.15))
        tall = rng.uniform(1.75, 2.25)
        top = tie + (tie - foot).normalized() * (tall - 1.15) + Vector((math.cos(a), math.sin(a), 0)) * rng.uniform(0.05, 0.22)
        path = [foot.lerp(tie, t / 4) for t in range(4)] + [tie.lerp(top, t / 4) + Vector((math.cos(a), math.sin(a), 0)) * 0.05 * (t / 4) ** 2 for t in range(5)]
        m.tube(path, [0.013, 0.0125, 0.012, 0.011, 0.010, 0.009, 0.008, 0.006, 0.004], "corn", 6, span=(0, 0.3, 0, 1))
        for n in range(7):
            t = 0.12 + 0.80 * n / 6 + rng.uniform(-0.04, 0.04)
            i = min(int(t * 8), 7)
            p = path[i].lerp(path[i + 1], t * 8 - i)
            b = a + rng.uniform(-1.3, 1.3) + (n % 2) * 0.9
            d = Vector((math.cos(b), math.sin(b), 0))
            long = rng.uniform(0.42, 0.78) * (1 - 0.25 * abs(t - 0.5))
            lift, droop = rng.uniform(0.25, 0.75), rng.uniform(1.0, 1.9)
            twist = rng.uniform(-1.6, 1.6)
            pts = [p + d * long * 0.62 * math.sin(s / 7 * 1.45) + Vector((0, 0, long * (lift * s / 7 - droop * (s / 7) ** 2.1 * 0.75))) for s in range(8)]
            for q in pts:
                q.z = max(q.z, 0.012)
            m.strip(pts, lambda s: 0.030 * math.sin(math.pi * min(0.18 + s * 0.86, 1.0)) ** 0.8 + 0.001,
                    lambda s, d=d, tw=twist: Matrix.Rotation(tw * s, 3, d) @ Vector((-d.y, d.x, 0)), "corn", fold=0.35, span=(0, 0.25, 0, 1) if n % 2 else (0.5, 0.75, 0, 1))
        for n in range(6):                                          # tassel
            b = rng.uniform(0, TAU)
            d = (path[-1] - path[-2]).normalized() + Vector((math.cos(b), math.sin(b), 0)) * 0.35
            straw(m, path[-1], d.normalized(), rng.uniform(0.12, 0.22), rng, 0.0035, "corn")
    for z in (1.12, 1.16):
        ring = [Vector((math.cos(i / 14 * TAU) * 0.074, math.sin(i / 14 * TAU) * 0.074, z + 0.01 * math.sin(i))) for i in range(15)]
        m.tube(ring, 0.006, "twine", 5, ends=False)
    return m.object()


def vine(seed):
    """What frost leaves of a pumpkin plant: runners on the ground and wilted leaves."""
    rng = random.Random(seed)
    m = Make(f"vine_{seed}")
    for k in range(4):
        a = k / 4 * TAU + rng.uniform(-0.4, 0.4)
        p = Vector((0, 0, 0.02))
        path = [p.copy()]
        for i in range(9):
            a += rng.uniform(-0.45, 0.45)
            p += Vector((math.cos(a), math.sin(a), 0)) * rng.uniform(0.12, 0.19)
            path.append(Vector((p.x, p.y, 0.016 + 0.012 * math.sin(i * 1.9))))
        m.tube(path, [0.009 - 0.0006 * i for i in range(10)], "stem", 5, span=(0, 0.4, 0, 1))
        for i in range(1, 10):
            if rng.random() < 0.3:
                continue
            b = a + rng.uniform(-2.6, 2.6)
            q = path[i]
            top = q + Vector((math.cos(b) * 0.06, math.sin(b) * 0.06, rng.uniform(0.02, 0.10)))
            m.tube([q, q.lerp(top, 0.6) + Vector((0, 0, 0.02)), top], [0.004, 0.003, 0.0025], "stem", 4, ends=False, span=(0, 0.4, 0, 0.3))
            size = rng.uniform(0.10, 0.17)
            lean = Matrix.Translation(top) @ Matrix.Rotation(b - math.pi / 2, 4, "Z") @ Matrix.Rotation(rng.uniform(-1.0, 0.1), 4, "X") @ Matrix.Rotation(rng.uniform(-0.5, 0.5), 4, "Y") @ Matrix.Scale(size, 4)
            n = 13
            crumple = [rng.uniform(-0.22, 0.10) for _ in range(n)]
            out = [(0.55 * math.sin(j / (n - 1) * TAU) * (1 + 0.16 * (j % 2)), 0.42 - 0.50 * math.cos(j / (n - 1) * TAU) * (1 + 0.10 * (j % 2))) for j in range(n - 1)]
            mid = m.point(lean @ Vector((0, 0.35, 0.02)))
            ids = [m.point(lean @ Vector((x, max(y, -0.02), crumple[j]))) for j, (x, y) in enumerate(out)]
            region = rng.choice(["leaf_brown", "leaf_brown", "mum_leaf", "corn"])
            for j in range(len(ids)):
                g = (j + 1) % len(ids)
                m.face([mid, ids[j], ids[g]], [lay(region, 0.5, 0.5), lay(region, 0.5 + out[j][0] * 0.6, 0.1 + out[j][1] * 0.6), lay(region, 0.5 + out[g][0] * 0.6, 0.1 + out[g][1] * 0.6)], "dull", True)
    return m.object()


# --- The straw man -----------------------------------------------------------------------------

def scarecrow():
    rng = random.Random(4)
    m = Make("scarecrow")
    wob = lambda p, k, a: noise.noise(Vector(p) * k) * a
    m.tube([(0.0, 0.07, -0.25), (0.012, 0.07, 0.6), (-0.006, 0.075, 1.3), (0.004, 0.07, 1.86)], [0.028, 0.026, 0.026, 0.022], "wood", 8)
    m.tube([(-0.82, 0.05, 1.46), (-0.3, 0.06, 1.43), (0.3, 0.06, 1.42), (0.83, 0.05, 1.37)], [0.017, 0.021, 0.021, 0.016], "wood", 7)

    def cloth(rings, region, span, sides=22, fold=0.018, mat="dull"):
        """rings: middle, two half axes; hung cloth with creases across the pull."""
        rows = []
        for j, (c, ax, ay) in enumerate(rings):
            row = []
            for i in range(sides):
                a = i / sides * TAU
                q = Vector(c) + Vector(ax) * math.cos(a) + Vector(ay) * math.sin(a)
                d = (Vector(ax) * math.cos(a) + Vector(ay) * math.sin(a)).normalized()
                row.append(q + d * (wob(q, 9.0, fold) + wob(q + Vector((5, 0, 0)), 24.0, fold * 0.45)))
            rows.append(row)
        return m.grid(rows, region, mat, True, True, span)

    V = Vector
    n = 13                                                            # the shirt, shoulders to the belt
    body = []
    for j in range(n + 1):
        t = j / n
        z = 1.52 - 0.60 * t
        w = 0.075 + 0.135 * min(t * 4.5, 1) ** 0.6 + 0.02 * math.sin(t * 5) - 0.03 * max(t - 0.8, 0) * 5
        body.append((V((0.01 * math.sin(t * 6), 0.045 - 0.01 * t, z)), V((w, 0, 0.012)), V((0, 0.055 + 0.055 * min(t * 3, 1) + 0.02 * math.sin(t * 3), 0))))
    ids = cloth(body, "plaid", (0, 1, 0, 1), 28)
    m.cap(ids[0], "burlap")
    for s in (-1, 1):                                                 # sleeves along the crossbar, sagging
        arm = []
        for j in range(12):
            t = j / 11
            x = s * (0.10 + 0.56 * t)
            hang = 0.05 * math.sin(math.pi * min(t * 1.1, 1))
            r = 0.080 - 0.018 * t + (0.012 if j == 10 else 0)
            arm.append((V((x, 0.055, 1.445 - hang * 0.6 - (0.035 if s > 0 else -0.005) * t)), V((0, r * 0.8, 0)), V((0, 0, r + hang * 0.5))))
        cloth(arm if s > 0 else [(c, -ax, ay) for c, ax, ay in arm], "plaid", (0, 0.5, 0, 0.8), 16, 0.016)
        for _ in range(46):                                           # straw hands
            p = V((s * 0.63, 0.055 + rng.uniform(-0.03, 0.03), 1.43 - (0.035 if s > 0 else -0.005) + rng.uniform(-0.035, 0.03)))
            straw(m, p, V((s * 1.0, rng.uniform(-0.5, 0.5), rng.uniform(-0.75, 0.35))).normalized(), rng.uniform(0.10, 0.22), rng, 0.0024)
        leg = []                                                      # trousers, half full
        for j in range(13):
            t = j / 12
            r = 0.088 - 0.030 * t + 0.012 * math.sin(t * 7 + s)
            leg.append((V((s * (0.075 + 0.035 * t), 0.045 + 0.02 * math.sin(t * 4 + s), 0.95 - 0.66 * t)), V((r, 0, 0)), V((0, r * 0.75, 0))))
        cloth(leg, "denim", (0, 1, 0, 1), 18, 0.016)
        for _ in range(40):
            p = V((s * 0.11 + rng.uniform(-0.03, 0.03), 0.05 + rng.uniform(-0.03, 0.03), 0.30))
            straw(m, p, V((rng.uniform(-0.4, 0.4), rng.uniform(-0.4, 0.4), -1)).normalized(), rng.uniform(0.08, 0.20), rng, 0.0024)
    for z in (0.945, 0.935):
        m.tube([V((math.cos(i / 20 * TAU) * 0.192, 0.036 + math.sin(i / 20 * TAU) * 0.118, z + 0.006 * math.sin(i * 1.7))) for i in range(21)], 0.006, "twine", 5, ends=False)
    for _ in range(40):
        a = rng.uniform(0, TAU)
        straw(m, V((math.cos(a) * 0.16, 0.036 + math.sin(a) * 0.09, 0.94)), V((math.cos(a), math.sin(a), rng.uniform(-1.2, 0.8))).normalized(), rng.uniform(0.05, 0.13), rng, 0.0022)
    # the head: a feed sack, tied at the neck, hung a little to one side
    tilt = Matrix.Translation((0.0, 0.045, 1.53)) @ Matrix.Rotation(0.20, 4, "Y") @ Matrix.Rotation(0.16, 4, "X")
    prof = [(0.080, -0.075), (0.066, -0.045), (0.040, -0.012), (0.052, 0.018), (0.098, 0.060), (0.122, 0.120), (0.121, 0.185), (0.100, 0.245), (0.060, 0.285), (0.012, 0.298)]
    rows = []
    for r, z in prof:
        row = []
        for i in range(24):
            a = i / 24 * TAU
            q = V((math.cos(a) * r, math.sin(a) * r * 0.90, z))
            pleat = 0.10 * math.cos(a * 9) * max(0, 1 - abs(z - 0.0) / 0.06)
            row.append(tilt @ (q * (1 + pleat + wob(q, 14.0, 0.10))))
        rows.append(row)
    ids = m.grid(rows, "burlap", "dull", True, False, (0, 1, 1, 0))
    m.cap(ids[-1], "burlap", "dull")
    m.tube([tilt @ V((math.cos(i / 14 * TAU) * 0.044, math.sin(i / 14 * TAU) * 0.040, -0.012 + 0.003 * math.sin(i * 2.1))) for i in range(15)], 0.0065, "twine", 5, ends=False)
    skin = lambda x, z: tilt @ V((x, -0.112 * math.sqrt(max(1 - (x / 0.125) ** 2, 0.05)) * (1 - 0.10 * abs(z - 0.15) / 0.1) - 0.006, z))
    for ex, k in ((-0.046, 1.0), (0.047, 0.85)):                       # stitched eyes: crosses
        for s in (-1, 1):
            m.tube([skin(ex - 0.020 * k, 0.165 - s * 0.018 * k), skin(ex, 0.165), skin(ex + 0.020 * k, 0.165 + s * 0.018 * k)], 0.0042, "stitch", 5)
    mouth = [skin(-0.062 + 0.124 * i / 10, 0.088 - 0.020 * math.sin(math.pi * i / 10) + 0.004 * (i % 2)) for i in range(11)]
    m.tube(mouth, 0.0035, "stitch", 5)
    for i in range(1, 10):
        x = -0.062 + 0.124 * i / 10
        z = 0.088 - 0.020 * math.sin(math.pi * i / 10)
        m.tube([skin(x - 0.002, z - 0.012), skin(x + 0.002, z + 0.012)], 0.0025, "stitch", 4)
    m.shape([(-0.35, 0.1), (0.35, 0.05), (0.45, 0.75), (0.0, 1.0), (-0.42, 0.8)], tilt @ Matrix.Translation((0.03, -0.118, 0.185)) @ Matrix.Rotation(math.radians(78), 4, "X") @ Matrix.Scale(0.045, 4), "plaid")
    # an old felt hat
    hat = tilt @ Matrix.Translation((0.004, 0.0, 0.222)) @ Matrix.Rotation(-0.12, 4, "Y") @ Matrix.Rotation(-0.10, 4, "X")
    rows = []
    for r, z in ((0.215, 0.0), (0.205, 0.004), (0.165, 0.010), (0.125, 0.012), (0.122, 0.030), (0.118, 0.070), (0.108, 0.105), (0.085, 0.122), (0.040, 0.112), (0.006, 0.106)):
        row = []
        for i in range(30):
            a = i / 30 * TAU
            brim = max(0, (r - 0.125) / 0.09)
            dip = -0.045 * brim * (0.5 + 0.5 * math.cos(2 * a + 0.6)) - 0.012 * brim * math.sin(3 * a) - 0.030 * brim * max(0, math.sin(-a)) ** 2
            q = V((math.cos(a) * r, math.sin(a) * r * 0.94, z + dip - (0.022 * math.exp(-(math.cos(a) * r / 0.03) ** 2) if z > 0.1 else 0)))
            row.append(hat @ (q + V((0, 0, wob(q, 20.0, 0.008)))))
        rows.append(row)
    ids = m.grid(rows, "felt", "dull", True, True, (0.05, 0.95, 0.05, 0.95))
    m.cap(ids[-1], "felt", "dull", True)
    m.tube([hat @ V((math.cos(i / 24 * TAU) * 0.127, math.sin(i / 24 * TAU) * 0.119, 0.022)) for i in range(25)], 0.0075, "leaf_brown", 5, ends=False)
    for _ in range(26):                                               # straw under the hat
        a = rng.uniform(0, TAU)
        straw(m, tilt @ V((math.cos(a) * 0.112, math.sin(a) * 0.10, 0.212)), (tilt.to_3x3() @ V((math.cos(a), math.sin(a), rng.uniform(-1.8, -0.4)))).normalized(), rng.uniform(0.06, 0.13), rng, 0.0022)
    return m.object()


# --- Doors and steps -----------------------------------------------------------------------------

MAPLE = [(0.03, 0.0), (0.12, 0.20), (0.42, 0.10), (0.36, 0.28), (0.60, 0.46), (0.40, 0.54), (0.36, 0.72), (0.17, 0.62), (0.13, 0.80), (0.0, 1.0),
         (-0.13, 0.80), (-0.17, 0.62), (-0.36, 0.72), (-0.40, 0.54), (-0.60, 0.46), (-0.36, 0.28), (-0.42, 0.10), (-0.12, 0.20), (-0.03, 0.0)]


def wreath():
    rng = random.Random(12)
    m = Make("wreath")
    R = 0.185
    m.tube([(math.cos(i / 24 * TAU) * R, -0.02, math.sin(i / 24 * TAU) * R) for i in range(25)], 0.017, "wood", 6, ends=False)
    for k in range(96):
        a = k / 96 * TAU + rng.uniform(-0.05, 0.05)
        out = V3 = Vector((math.cos(a), 0, math.sin(a)))
        along = Vector((-math.sin(a), 0, math.cos(a)))
        lean = rng.uniform(-1.0, 1.0)
        d = (along + out * lean * 0.9 + Vector((0, -0.35, 0))).normalized()
        nrm = (Vector((0, -1, 0)) + out * lean * 0.7 + Vector((rng.uniform(-0.4, 0.4), 0, rng.uniform(-0.4, 0.4)))).normalized()
        side = d.cross(nrm).normalized()
        nrm = side.cross(d)
        size = rng.uniform(0.055, 0.085)
        mt = Matrix.Translation(V3 * (R + lean * 0.022) + Vector((0, -0.024 - rng.uniform(0, 0.022), 0))) @ Matrix((side, d, nrm)).transposed().to_4x4() @ Matrix.Scale(size, 4)
        m.shape(MAPLE, mt, rng.choice(["leaf_red", "leaf_orange", "leaf_orange", "leaf_yellow", "leaf_brown", "leaf_red"]), fold=0.10)
    for k in range(34):
        a = rng.uniform(0, TAU)
        p = Vector((math.cos(a) * (R + rng.uniform(-0.03, 0.03)), -0.055 - rng.uniform(0, 0.012), math.sin(a) * (R + rng.uniform(-0.03, 0.03))))
        m.tube([p + Vector((0, 0.006, 0)), p + Vector((0, 0.002, 0)), p - Vector((0, 0.005, 0))], [0.002, 0.0062, 0.002], "leaf_red", 5)
    for s in (-1, 1):                                                 # a burlap bow
        pts = [Vector((s * 0.085 * math.sin(t / 8 * math.pi) * (1 - 0.25 * t / 8), -0.062 - 0.018 * math.sin(t / 8 * TAU), -R - 0.02 + 0.055 * math.sin(t / 8 * TAU) * 0.8)) for t in range(9)]
        m.strip(pts, 0.020, Vector((0, 0.8, 0.6)).normalized(), "burlap", span=(0, 0.2, 0, 0.5))
        pts = [Vector((s * (0.01 + 0.035 * t / 5), -0.060 + 0.006 * math.sin(t * 1.4), -R - 0.02 - 0.135 * t / 5)) for t in range(6)]
        m.strip(pts, 0.017, Vector((1, 0, 0.2 * s)).normalized(), "burlap", span=(0.3, 0.5, 0, 0.5))
    m.tube([(-0.014, -0.068, -R - 0.02), (0.014, -0.068, -R - 0.02)], 0.013, "burlap", 7, span=(0, 0.2, 0, 0.1))
    return m.object()


def mums(colour):
    rng = random.Random(colour)
    m = Make("mums_" + colour)
    prof = [(0.075, 0.0), (0.098, 0.115), (0.112, 0.118), (0.116, 0.150), (0.104, 0.152), (0.100, 0.135)]
    ids = m.grid([[(math.cos(i / 18 * TAU) * r, math.sin(i / 18 * TAU) * r, z) for i in range(18)] for r, z in prof], "clay", flip=True, span=(0.05, 0.95, 0.05, 0.95))
    m.cap(ids[-1], "soot", flip=True)
    c, R = Vector((0, 0, 0.215)), 0.175
    rows = [[(math.cos(i / 16 * TAU) * R * 0.86 * math.sin(t), math.sin(i / 16 * TAU) * R * 0.86 * math.sin(t), c.z + R * 0.62 * math.cos(t)) for i in range(16)]
            for t in (0.05, 0.5, 0.95, 1.4, 1.85, 2.2)]
    m.grid(rows, "mum_leaf", span=(0.05, 0.95, 0.05, 0.95))                   # the dark of the leaves between them
    for k in range(210):                                              # flowers on a dome, leaves below
        z = 1 - 1.35 * (k + 0.5) / 210
        a = k * 2.39996
        s = math.sqrt(max(1 - z * z, 0))
        n = Vector((math.cos(a) * s, math.sin(a) * s, z))
        p = c + Vector((n.x * R, n.y * R, n.z * R * 0.72)) * rng.uniform(0.92, 1.05)
        n = (n + Vector((rng.uniform(-0.3, 0.3), rng.uniform(-0.3, 0.3), 0.25))).normalized()
        if z < -0.12 or rng.random() < 0.13:
            side = n.orthogonal().normalized()
            mt = Matrix.Translation(p - n * 0.02) @ Matrix((side, n, side.cross(n))).transposed().to_4x4() @ Matrix.Rotation(rng.uniform(0, TAU), 4, "Y") @ Matrix.Scale(rng.uniform(0.04, 0.06), 4)
            m.shape([(0.05, 0), (0.24, 0.3), (0.30, 0.6), (0.12, 0.8), (0, 1), (-0.12, 0.8), (-0.30, 0.6), (-0.24, 0.3), (-0.05, 0)], mt, "mum_leaf", fold=0.1)
            continue
        side = n.orthogonal().normalized()
        up = n.cross(side)
        r = rng.uniform(0.015, 0.021)
        for ring, lift, count in ((r, 0.0, 8), (r * 0.62, 0.006, 6)):
            mid = m.point(p + n * (lift - 0.003))
            pts = [m.point(p + (side * math.cos(i / count * TAU + lift * 90) + up * math.sin(i / count * TAU + lift * 90)) * ring + n * (lift + 0.007)) for i in range(count)]
            for i in range(count):
                m.face([mid, pts[i], pts[(i + 1) % count]], [lay("mum_" + colour, *t) for t in ((0.5, 0.5), (0.2 + 0.6 * i / count, 0.1), (0.3 + 0.6 * i / count, 0.1))], "dull", False)
    return m.object()


def main():
    bpy.ops.wm.read_homefile(use_empty=True)
    OUT.mkdir(parents=True, exist_ok=True)
    pumpkin("pumpkin_a", Gourd(1, 0.165, 0.86, 0.085, 0.05), "orange", 1)
    pumpkin("pumpkin_b", Gourd(2, 0.205, 0.66, 0.12, -0.04, 0.72), "red", 2, long=0.07, thick=0.019)
    pumpkin("pumpkin_c", Gourd(3, 0.118, 0.72, 0.10, 0.03), "orange", 3, 48, 16, long=0.045, thick=0.012)
    pumpkin("pumpkin_d", Gourd(4, 0.150, 0.62, 0.13, 0.0, 0.72), "pale", 4, long=0.05, thick=0.016)
    big = Gourd(5, 0.175, 0.88, 0.075, 0.03)
    lantern("jack_a", big, "a", "orange", 5)
    b = lantern("jack_b", Gourd(6, 0.158, 0.96, 0.080, -0.04), "b", "orange", 6)
    lantern("jack_c", Gourd(7, 0.130, 0.84, 0.085, 0.02), "c", "orange", 7, 0.014)
    sunk(b, "jack_old")
    shards(big, "orange")
    bale()
    corn(1)
    corn(2)
    vine(1)
    vine(2)
    scarecrow()
    wreath()
    for c in ("rust", "yellow", "plum"):
        mums(c)
    for o in bpy.data.objects:
        o.data.validate()
        print(f"  {o.name:14s} {sum(len(p.vertices) - 2 for p in o.data.polygons):6d} triangles  {tuple(round(x, 2) for x in o.dimensions)}")
    for i, o in enumerate(sorted(bpy.data.objects, key=lambda o: o.name)):       # set out in rows, for the .blend only
        o["place"] = i
    bpy.ops.export_scene.gltf(filepath=str(OUT / "autumn.glb"), export_format="GLB", export_yup=True, export_apply=True, export_image_format="NONE",
                              export_materials="EXPORT", export_animations=False, export_normals=True, export_tangents=False)
    row = 0.0
    for i, o in enumerate(sorted(bpy.data.objects, key=lambda o: o.name)):
        o.location = (i % 8 * 1.1, i // 8 * 1.4, 0.3 if o.name in ("wreath",) or o.name.startswith("shard") else 0)
    bpy.ops.wm.save_as_mainfile(filepath=str(HERE / "autumn.blend"), compress=True, relative_remap=True)
    print("  ", OUT / "autumn.glb", (OUT / "autumn.glb").stat().st_size // 1000, "kB")


if __name__ == "__main__":
    main()
