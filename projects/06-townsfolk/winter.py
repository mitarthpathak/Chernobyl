"""What the townspeople put on when it gets cold, made to measure for each of them.

    python3 projects/06-townsfolk/knit.py                             # wool and tweed
    blender -b --python projects/06-townsfolk/winter.py               # everybody
    blender -b --python projects/06-townsfolk/winter.py -- walter     # only a look: these people, into assets/cache/winter

Reads game/assets/people/<name>.glb (build.py) and the "winter" part of
cast.json, writes game/assets/people/winter_f.glb and winter_m.glb: one mesh to
a person, on the skeleton that everybody of that sex shares.

- A cap is laid over the head: rays from the middle of the skull find how far
  out head and hair reach, and the wool goes over that.
- A scarf is a strip of cloth put loosely round the neck, which then falls and
  settles on the shoulders in Blender's cloth simulation. It is turned with the
  part of the body it lies on.
- Gloves are the hands once more, a little larger, with a cuff.

A finished scarf is kept in assets/cache/winter, since a simulation takes a
minute; `again` as an argument makes them all new.
"""

import json
import math
import random
import sys
from pathlib import Path

import bmesh
import bpy
import numpy as np
from mathutils import Matrix, Vector, noise
from mathutils.bvhtree import BVHTree

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
OUT = ROOT / "game/assets/people"
CACHE = ROOT / "assets/cache/winter"
CAST = json.loads((HERE / "cast.json").read_text())
FALL = 4                       # changes when the simulation below does: kept scarves are made again
BOARD = 0.118                  # how far from the middle of the chest the ends of a scarf may hang
TILE = 0.10                    # metres of wool on one side of the picture (knit.py)

DYES = {                       # as light sends them back, not as a picture shows them
    "charcoal": (0.150, 0.155, 0.168), "black": (0.056, 0.056, 0.062), "navy": (0.080, 0.110, 0.200), "bottle": (0.070, 0.165, 0.105),
    "burgundy": (0.290, 0.055, 0.070), "rust": (0.430, 0.150, 0.060), "mustard": (0.480, 0.285, 0.055), "oatmeal": (0.560, 0.475, 0.355),
    "cream": (0.700, 0.640, 0.535), "grey": (0.300, 0.307, 0.315), "brown": (0.210, 0.128, 0.078), "red": (0.480, 0.055, 0.050),
    "teal": (0.050, 0.200, 0.215), "plum": (0.230, 0.105, 0.190), "sky": (0.240, 0.360, 0.480), "olive": (0.185, 0.172, 0.078),
}


def empty():
    bpy.ops.wm.read_homefile(use_empty=True)


class Person:
    """The game's own model of somebody, and where its surface is."""

    def __init__(self, name):
        before = set(bpy.data.objects)
        bpy.ops.import_scene.gltf(filepath=str(OUT / f"{name}.glb"), bone_heuristic="BLENDER")
        self.name = name
        self.new = [o for o in bpy.data.objects if o not in before]
        self.arm = next(o for o in self.new if o.type == "ARMATURE")
        self.mesh = max((o for o in self.new if o.type == "MESH"), key=lambda o: len(o.data.polygons))
        me = self.mesh.data
        world = self.mesh.matrix_world
        self.co = [world @ v.co for v in me.vertices]
        self.slot = [me.materials[p.material_index].name.split(".")[0] for p in me.polygons]
        self.faces = [tuple(p.vertices) for p in me.polygons]
        groups = {g.index: g.name for g in self.mesh.vertex_groups}
        self.weights = [{groups[g.group]: g.weight for g in v.groups if g.weight > 0.0} for v in me.vertices]
        self.bone = {b.name[6:]: self.arm.matrix_world @ b.head_local for b in self.arm.data.bones}
        self.eye = (self.bone["LEye"] + self.bone["REye"]) / 2

    def tree(self, *parts, where=None):
        keep = [f for f, s in zip(self.faces, self.slot) if s in parts and (where is None or any(where(self.co[i]) for i in f))]
        return BVHTree.FromPolygons(self.co, keep), keep

    def remove(self):
        for o in self.new:
            bpy.data.objects.remove(o)


class Piece:
    """Points, faces, wool co-ordinates, dye and weights, gathered into one mesh at the end."""

    def __init__(self):
        self.co, self.faces, self.uv, self.dye, self.weights, self.cloth = [], [], [], [], [], []

    def add(self, co, faces, uv, dye, weights, cloth="knit"):
        """uv and dye by corner of each face, weights by point."""
        n = len(self.co)
        self.co += [Vector(c) for c in co]
        self.faces += [tuple(i + n for i in f) for f in faces]
        self.uv += uv
        self.dye += dye
        self.weights += weights
        self.cloth += [cloth] * len(faces)


# --- Caps -------------------------------------------------------------------------

def farthest(tree, at, way, reach):
    """How far out along a ray the last surface is."""
    best, start = 0.0, 0.0
    while True:
        hit = tree.ray_cast(at + way * start, way, reach - start)
        if hit[0] is None:
            return best
        best = start + hit[3]
        start = best + 0.0008
        if start >= reach:
            return best


def around(phi):
    """0 is ahead, a quarter turn is to the left hand."""
    return Vector((math.sin(phi), -math.cos(phi), 0.0))


def dome(p, brim, cols=44, rows=13, reach=0.19, nape=None):
    """How far head and hair reach from the middle of the skull: [row][col], rows from the brim up to the crown.
    With a bun or a ponytail, `nape` is where the skull itself ends at the back."""
    tree, _ = p.tree("head", "opacity")
    head, _ = p.tree("head")
    back = max(p.co[i].y for f, s in zip(p.faces, p.slot) if s == "head" for i in f if p.co[i].z > p.eye.z)
    front = min(p.co[i].y for f, s in zip(p.faces, p.slot) if s == "head" for i in f if p.co[i].z > p.eye.z + 0.04)
    middle = Vector((0.0, (front + (nape or back)) / 2, p.eye.z + 0.018))
    out, tight, ways = np.zeros((rows + 1, cols)), np.zeros((rows + 1, cols)), []
    for r in range(rows + 1):
        line = []
        for c in range(cols):
            phi = math.tau * c / cols
            low = math.atan2(p.eye.z + brim(phi) - middle.z, 0.10)
            up = low + (math.pi / 2 - low) * r / rows
            way = around(phi) * math.cos(up) + Vector((0, 0, math.sin(up)))
            line.append(way)
            out[r, c] = farthest(tree, middle, way, reach) or farthest(head, middle, way, reach)
            tight[r, c] = min(out[r, c], ((way.y / (nape - middle.y)) ** 2 + (1 - way.y ** 2) / 0.112 ** 2) ** -0.5) if nape and way.y > 0 else out[r, c]
        ways.append(line)
    def spanned(d):                                  # wool spans the hollows and does not show every lock
        d[-1, :] = d[-1].max()
        raw = d.copy()
        for step in range(14):
            near = (np.roll(d, 1, 1) + np.roll(d, -1, 1)) / 2
            up = np.vstack([d[1:], d[-1:]])
            down = np.vstack([d[:1], d[:-1]])
            d = np.maximum(d * 0.4 + near * 0.35 + (up + down) * 0.125, raw - 0.0012)
            d[-1, :] = d[-1].max()
        return d
    return middle, ways, spanned(out), spanned(tight)


def knit_cap(p, spec, piece):
    """A watch cap: ribbed, the edge turned up, more or less room at the crown."""
    ahead, side, behind = spec.get("brim", [0.040, 0.010, -0.014])

    def brim(phi):
        c = math.cos(phi)
        return side + (ahead - side) * max(c, 0.0) ** 1.5 + (behind - side) * max(-c, 0.0) ** 1.2
    band = spec.get("band", False)                   # only the edge: a headband
    cols, rows = 44, 13
    middle, ways, full, d = dome(p, brim, cols, rows, nape=spec.get("nape"))
    rng = random.Random(p.name)
    slack, cuff = spec.get("slack", 0.012), spec.get("cuff", 0.052)
    lean = rng.uniform(-0.5, 0.5)
    per = float(np.mean(d[0])) * math.pi / 2 / rows  # metres from one row to the next, about
    high = cuff / per                                # rows the cuff covers
    if spec.get("nape") and not band:                # the cuff goes round below the bun, the rest over it
        for r in range(rows + 1):
            x = min(max((r - high + 0.4) / 1.8, 0.0), 1.0)
            d[r] += (full[r] - d[r]) * x * x * (3 - 2 * x)

    def at(row, c, out):
        i = min(int(row), rows - 1)
        f = row - i
        way = (ways[i][c].lerp(ways[i + 1][c], f)).normalized()
        return middle + way * (d[i, c] * (1 - f) + d[i + 1, c] * f + out)

    def fold(c, x):                                  # gathered at the crown
        phi = math.tau * c / cols
        return 0.0022 * x * math.cos(9 * phi + 1.3 * math.sin(phi * 2 + lean)) + 0.0018 * noise.noise(Vector((math.cos(phi) * 2, math.sin(phi) * 2, x * 3 + lean)))
    profile = [(0.9, lambda c: 0.0004), (0.25, lambda c: 0.0010), (0.0, lambda c: 0.0040), (0.12, lambda c: 0.0078), (0.5, lambda c: 0.0092 + fold(c, 0.2)),
               (high * 0.55, lambda c: 0.0096 + fold(c, 0.3)), (high - 0.18, lambda c: 0.0088 + fold(c, 0.3)), (high, lambda c: 0.0070), (high - 0.05, lambda c: 0.0038)]
    if band:
        profile = profile[:-1] + [(high - 0.1, lambda c: 0.0008)]
    else:
        row = high + 0.35
        while row < rows - 0.2:
            x = (row - high) / (rows - high)
            room = slack * math.sin(math.pi * min(x * 0.62 + 0.08, 1.0)) ** 0.8
            profile.append((row, lambda c, x=x, room=room: 0.0042 + room * (1.0 + 0.30 * lean * math.cos(math.tau * c / cols) + 0.35 * -math.cos(math.tau * c / cols + math.pi)) + fold(c, x)))
            row += 0.95 if x < 0.6 else 0.75
    grid = [[at(max(r, 0.0), c, out(c)) for c in range(cols)] for r, out in profile]
    turns = round(sum((grid[4][c] - grid[4][c - 1]).length for c in range(cols)) / TILE)
    co = [v for line in grid for v in line]
    faces, uv, long = [], [], [0.0]
    for r in range(1, len(grid)):
        long.append(long[-1] + sum((grid[r][c] - grid[r - 1][c]).length for c in range(0, cols, 4)) / (cols / 4))
    for r in range(len(grid) - 1):
        for c in range(cols):
            e = (c + 1) % cols
            faces.append((r * cols + c, r * cols + e, (r + 1) * cols + e, (r + 1) * cols + c))
            u0, u1 = turns * c / cols, turns * (c + 1) / cols
            v0, v1 = long[r] / TILE, long[r + 1] / TILE
            uv.append([(u0, v0), (u1, v0), (u1, v1), (u0, v1)])
    if not band:
        co.append(sum((grid[-1][c] for c in range(cols)), Vector()) / cols + Vector((0, 0, 0.0015)))
        tip = len(co) - 1
        last = (len(grid) - 1) * cols
        for c in range(cols):
            faces.append((last + c, last + (c + 1) % cols, tip))
            u0, u1 = turns * c / cols, turns * (c + 1) / cols
            uv.append([(u0, long[-1] / TILE), (u1, long[-1] / TILE), ((u0 + u1) / 2, long[-1] / TILE + 0.2)])
    dye, edge = DYES[spec["dye"]], DYES[spec.get("edge", spec["dye"])]
    n_cuff = 8 * cols
    colours = []
    for i, f in enumerate(faces):
        r = i // cols
        hue = edge if i < n_cuff else dye
        if spec.get("stripe") and not band and r in (10, 11):
            hue = DYES[spec["stripe"]]
        colours.append([hue] * len(f))
    head = [{"Bip01 Head": 1.0}] * len(co)
    piece.add(co, faces, uv, colours, head)
    if spec.get("bobble"):
        bobble(piece, co[tip] + Vector((0, 0.004, 0.014)), 0.030, DYES[spec["bobble"]], rng)


def bobble(piece, at, r, dye, rng):
    """A pom-pom: a ball of short wool ends."""
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=3, radius=1.0)
    co = [at + v.co * r * (0.90 + 0.22 * noise.noise(v.co * 4.3) + rng.uniform(-0.07, 0.09)) for v in bm.verts]
    faces = [tuple(v.index for v in f.verts) for f in bm.faces]
    uv = [[(bm.verts[i].co.x * 0.4 + bm.verts[i].co.z * 0.2, bm.verts[i].co.y * 0.4) for i in f] for f in [tuple(v.index for v in g.verts) for g in bm.faces]] if not bm.verts.ensure_lookup_table() else []
    shade = [[tuple(k * (0.62 + 0.5 * max(0.0, (co[i] - at).length / r - 0.75) * 2.4) for k in dye) for i in f] for f in faces]
    bm.free()
    piece.add(co, faces, uv, shade, [{"Bip01 Head": 1.0}] * len(co))


def flat_cap(p, spec, piece):
    """A flat cap in tweed: the cloth runs from the back of the head out onto a short stiff peak."""
    def brim(phi):
        c = math.cos(phi)
        return 0.020 + 0.028 * max(c, 0.0) ** 1.2 - 0.022 * max(-c, 0.0)
    cols, rows = 48, 12
    middle, ways, d, _ = dome(p, brim, cols, rows)
    top = max((middle + ways[r][c] * d[r, c]).z for r in range(rows + 1) for c in range(cols))
    dye = DYES[spec["dye"]]
    rng = random.Random(p.name)
    face_y = (middle + ways[0][0] * d[0, 0]).y
    edge_z = p.eye.z + brim(0.0)
    peak = 0.052

    def rim(phi):
        """The edge of the peak, how far beyond the forehead."""
        a = abs((phi + math.pi) % math.tau - math.pi)
        return peak * max(0.0, math.cos(min(a / 1.12, 1.0) * math.pi / 2)) ** 0.75
    grid = []
    for r in range(rows + 1):
        x = r / rows
        line = []
        for c in range(cols):
            phi = math.tau * c / cols
            room = 0.0045 + 0.011 * math.sin(math.pi * min(1.0, x * 0.85 + 0.1)) + 0.010 * max(0.0, -math.cos(phi)) * math.sin(math.pi * min(1.0, x * 1.3 + 0.06))
            v = middle + ways[r][c] * (d[r, c] + room)
            out = rim(phi)
            if out > 0.0:                            # drawn forward and down over the peak
                share = (1.0 - x) ** 1.35
                flat = v + around(phi) * out * 0.94
                flat.z = edge_z + 0.012 + (v.z - edge_z) * (0.32 + 0.68 * x)
                v = v.lerp(flat, share * min(1.0, out / peak * 1.4))
            v.z = min(v.z, top + 0.013 - 0.010 * max(0.0, math.cos(phi)) * (1 - x))
            v += ways[r][c] * 0.0016 * noise.noise(Vector((v.x * 28, v.y * 28, rng.random() * 0.05)))
            line.append(v)
        grid.append(line)
    # inside, back to the head
    hem = [[middle + ways[0][c] * (d[0, c] + 0.0004) + Vector((0, 0, 0.012)) for c in range(cols)],
           [middle + ways[0][c] * (d[0, c] + 0.0030) for c in range(cols)]]
    lower = []
    for c in range(cols):
        phi = math.tau * c / cols
        out = rim(phi)
        v = middle + ways[0][c] * (d[0, c] + 0.0045) + around(phi) * out
        v.z -= 0.0015 + 0.010 * (1 - out / peak) * (out > 0) + 0.004 * (out / peak)
        lower.append(v)
    grid = hem + [lower] + grid
    co = [v for line in grid for v in line]
    ahead = [0.0] * len(co)                          # how far ahead of the crown, along the cloth
    for c in range(cols):
        way = 0.0
        for r in range(len(grid) - 1, -1, -1):
            if r < len(grid) - 1:
                way += (grid[r][c] - grid[r + 1][c]).length
            ahead[r * cols + c] = way * math.cos(math.tau * c / cols)
    faces, uv = [], []
    for r in range(len(grid) - 1):
        for c in range(cols):
            e = (c + 1) % cols
            f = (r * cols + c, r * cols + e, (r + 1) * cols + e, (r + 1) * cols + c)
            faces.append(f)
            if 2 <= r < 7 and 1.0 < math.tau * (c + 0.5) / cols < math.tau - 1.0:      # the side is a piece of its own
                uv.append([(math.tau * (c + k) / cols * 0.105 / TILE, co[i].z / TILE) for i, k in zip(f, (0, 1, 1, 0))])
            else:
                uv.append([(co[i].x / TILE, ahead[i] / TILE) for i in f])
    co.append(sum((grid[-1][c] for c in range(cols)), Vector()) / cols)
    last = (len(grid) - 1) * cols
    for c in range(cols):
        f = (last + c, last + (c + 1) % cols, len(co) - 1)
        faces.append(f)
        uv.append([(co[i].x / TILE, (ahead[i] if i < len(ahead) else 0.0) / TILE) for i in f])
    piece.add(co, faces, uv, [[dye] * len(f) for f in faces], [{"Bip01 Head": 1.0}] * len(co), "tweed")
    # the button
    n, rings = 10, ((0.0098, -0.003), (0.0096, 0.0018), (0.0070, 0.0036))
    bco = [co[-1] + Vector((math.cos(math.tau * k / n) * r, math.sin(math.tau * k / n) * r, h)) for r, h in rings for k in range(n)] + [co[-1] + Vector((0, 0, 0.0042))]
    bfaces = [(i * n + k, i * n + (k + 1) % n, (i + 1) * n + (k + 1) % n, (i + 1) * n + k) for i in range(2) for k in range(n)] + [(2 * n + k, 2 * n + (k + 1) % n, 3 * n) for k in range(n)]
    piece.add(bco, bfaces, [[(bco[i].x / TILE, bco[i].y / TILE) for i in f] for f in bfaces], [[dye] * len(f) for f in bfaces], [{"Bip01 Head": 1.0}] * len(bco), "tweed")


# --- Scarves ----------------------------------------------------------------------

def proxy(p):
    """Neck, shoulders and chest as one closed smooth thing, for the cloth to lie on."""
    neck = p.bone["Neck"]
    keep = [f for f, s in zip(p.faces, p.slot) if s in ("body", "head") and all(p.co[i].z > neck.z - 0.42 and abs(p.co[i].x) < 0.30 and p.co[i].z < p.eye.z + 0.10 for i in f)]
    used = sorted({i for f in keep for i in f})
    new = {i: k for k, i in enumerate(used)}
    me = bpy.data.meshes.new("proxy")
    me.from_pydata([p.co[i] for i in used], [], [[new[i] for i in f] for f in keep])
    ob = bpy.data.objects.new("proxy", me)
    bpy.context.scene.collection.objects.link(ob)
    bpy.context.view_layer.objects.active = ob
    ob.select_set(True)
    m = ob.modifiers.new("solid", "SOLIDIFY")          # open edges of collars get a body
    m.thickness = 0.012
    m.offset = -1.0
    m = ob.modifiers.new("one", "REMESH")
    m.mode = "VOXEL"
    m.voxel_size = 0.0065
    m = ob.modifiers.new("smooth", "SMOOTH")
    m.iterations = 3
    dg = bpy.context.evaluated_depsgraph_get()
    done = bpy.data.meshes.new_from_object(ob.evaluated_get(dg))
    # a board down each side of the chest: the coat's lapels and the arms keep the
    # ends in front, but the body's arms are out sideways here and hold nothing back
    bm = bmesh.new()
    bm.from_mesh(done)
    front = min(p.co[i].y for f in keep for i in f)
    for side in (-1, 1):
        at = Matrix.Translation((side * BOARD, (front + neck.y) / 2 - 0.05, neck.z - 0.285))
        size = Matrix.Diagonal((0.012, neck.y - front + 0.10, 0.43, 1.0))
        bmesh.ops.create_cube(bm, size=1.0, matrix=at @ size)
    bm.to_mesh(done)
    bm.free()
    ob.modifiers.clear()
    ob.data = done
    return ob


def smooth_path(points, n):
    """Even steps along a curve through the points (Catmull-Rom). Each is (place, way out)."""
    def cr(a, b, c, d, t):
        return ((b * 2) + (c - a) * t + (a * 2 - b * 5 + c * 4 - d) * t * t + (b * 3 - a - c * 3 + d) * t ** 3) / 2
    fine = []
    for i in range(len(points) - 1):
        q = [points[max(i - 1, 0)], points[i], points[i + 1], points[min(i + 2, len(points) - 1)]]
        for k in range(24):
            fine.append(tuple(cr(*[x[j] for x in q], k / 24) for j in (0, 1)))
    fine.append(points[-1])
    way = [0.0]
    for a, b in zip(fine, fine[1:]):
        way.append(way[-1] + (b[0] - a[0]).length)
    out, j = [], 0
    for k in range(n):
        s = way[-1] * k / (n - 1)
        while j < len(way) - 2 and way[j + 1] < s:
            j += 1
        f = (s - way[j]) / max(way[j + 1] - way[j], 1e-9)
        out.append((fine[j][0].lerp(fine[j + 1][0], f), fine[j][1].lerp(fine[j + 1][1], f).normalized()))
    return out, way[-1]


def way_round(p, body, spec):
    """The middle line of the strip before it falls, and which way its outside looks."""
    tree = BVHTree.FromObject(body, bpy.context.evaluated_depsgraph_get())
    neck, chin = p.bone["Neck"], p.bone["Head"]
    centre = Vector((0.0, (neck.y + chin.y) / 2 + 0.004, 0.0))
    low = neck.z + 0.018

    def ring(phi, gap, lift=0.0):
        z = low + 0.016 * (1 - math.cos(phi)) / 2 * 1.4 + lift
        at = Vector((centre.x, centre.y, z))
        r = max(farthest(tree, at + Vector((0, 0, h)), around(phi), 0.135) for h in (-0.022, 0.0, 0.022))
        return at + around(phi) * (r + gap), around(phi).copy()

    def chest(x, down, gap):
        z = neck.z - down
        hit = tree.ray_cast(Vector((x, centre.y - 0.6, z)), Vector((0, 1, 0)), 0.8)
        y = hit[0].y if hit[0] else centre.y - 0.12
        return Vector((x, y - gap, z)), Vector((0, -1, 0))
    side = 1 if spec.get("side", "left") == "left" else -1
    a, b = spec.get("ends", [0.26, 0.20])              # how far down each end hangs
    q = math.radians
    points = []
    style = spec.get("style", "round")
    if style == "drape":                               # over the shoulders, both ends down in front
        for down in np.linspace(a, 0.05, 5):
            points.append(chest(-side * (0.050 + 0.008 * (1 - down / a)), down, 0.022))
        for deg in (-62, -92, -122, -152, -180, -208, -238, -268, -298):
            points.append(ring(q(deg * side), 0.026))
        for down in np.linspace(0.05, b, 5):
            points.append(chest(side * (0.050 + 0.008 * (1 - down / b)), down, 0.022))
    elif style == "round":                             # once round, one end over the other
        for down in np.linspace(a, 0.07, 5):
            points.append(chest(-side * 0.030, down, 0.020))
        for deg in (-48, -78, -108, -138, -168, -198, -228, -258, -288, -318, -346):
            points.append(ring(q(deg * side), 0.022))
        for i, deg in enumerate((-376, -406, -436, -466, -496, -526, -556, -586, -616, -646)):
            points.append(ring(q(deg * side), 0.022 + 0.034 * min(1.0, (i + 1) / 2.5), 0.004))
        for down in np.linspace(0.06, b, 5):
            points.append(chest(side * 0.035, down, 0.050 - 0.020 * down / b))
    else:                                              # a closed ring: the ends are tucked away
        for deg in range(0, 360, 24):
            points.append(ring(q(deg), 0.028))
        points.append(points[0])
    return points, tree


def scarf_cloth(p, spec):
    """Put the strip round the neck and let it fall. Returns the points as a grid [along][across] and the length."""
    kept = CACHE / f"{p.name}.npz"
    if kept.exists() and "again" not in sys.argv:
        z = np.load(kept)
        if str(z["spec"]) == json.dumps([FALL, spec], sort_keys=True):
            return z["grid"], float(z["long"])
    body = proxy(p)
    points, tree = way_round(p, body, spec)
    ringed = spec.get("style") == "ring"
    wide, across = spec.get("wide", 0.17), 12
    path, long = smooth_path(points, 200)
    along = int(long / 0.0150) + 1
    path, long = smooth_path(points, along)
    rng = random.Random(p.name + "scarf")
    folds, tight = spec.get("folds", 5), spec.get("tight", 0.42)
    phase = rng.uniform(0, 1)
    co = []
    for i, (at, out) in enumerate(path):
        a, b = path[max(i - 1, 0)][0], path[min(i + 1, along - 1)][0]
        if ringed and i in (0, along - 1):
            a, b = path[along - 2][0], path[1][0]
        t = (b - a).normalized()
        out = (out - t * out.dot(t)).normalized()
        up = out.cross(t)
        end = min(i, along - 1 - i) / 12.0
        c = tight if ringed or end >= 1.0 else tight + (0.55 - tight) * (1 - end)
        deep = math.sqrt(1 - c * c)
        for k in range(across + 1):
            w = k / across - 0.5
            x = (k / across) * folds + phase * 0.25 + 0.5 * math.sin(i * 0.05 + phase * 6)
            tri = abs((x % 2.0) - 1.0) - 0.5
            co.append(at + up * w * wide * c + out * (tri * wide / folds * deep + rng.uniform(-0.0006, 0.0006)))
    n = across + 1
    faces = [(i * n + k, i * n + k + 1, (i + 1) * n + k + 1, (i + 1) * n + k) for i in range(along - 1) for k in range(across)]
    if ringed:                                         # the last row is the first
        last = (along - 1) * n
        co = co[:last]
        faces = [tuple(v - last if v >= last else v for v in f) for f in faces]
    me = bpy.data.meshes.new("scarf")
    me.from_pydata(co, [], faces)
    ob = bpy.data.objects.new("scarf", me)
    bpy.context.scene.collection.objects.link(ob)
    body.modifiers.new("hold", "COLLISION")
    body.collision.thickness_outer = 0.004
    body.collision.cloth_friction = 80.0
    body.collision.damping = 0.6
    cloth = ob.modifiers.new("cloth", "CLOTH")
    s = cloth.settings
    s.quality = 9
    s.mass = 0.35
    s.air_damping = 3.0
    s.tension_stiffness = s.compression_stiffness = 12.0
    s.shear_stiffness = 6.0
    s.bending_stiffness = spec.get("stiff", 0.9)
    s.tension_damping = s.compression_damping = 8.0
    s.bending_damping = 1.2
    s.shrink_min = spec.get("shrink", 0.10)
    c = cloth.collision_settings
    c.collision_quality = 4
    c.distance_min = 0.0035
    c.use_self_collision = True
    c.self_distance_min = 0.0050
    c.self_friction = 12.0
    frames = spec.get("frames", 50)
    cloth.point_cache.frame_end = frames
    scene = bpy.context.scene
    for f in range(1, frames + 1):
        scene.frame_set(f)
    dg = bpy.context.evaluated_depsgraph_get()
    e = ob.evaluated_get(dg)
    done = np.array([ob.matrix_world @ v.co for v in e.data.vertices])
    if ringed:
        done = np.vstack([done, done[:n]])
    grid = done.reshape(along, n, 3)
    for step in range(2):                              # take out what the solver leaves of its own grain
        inner = grid[1:-1].copy()
        grid[1:-1] = inner * 0.6 + (grid[:-2] + grid[2:]) * 0.2
        grid[:, 1:-1] = grid[:, 1:-1] * 0.7 + (grid[:, :-2] + grid[:, 2:]) * 0.15
        if ringed:
            grid[0] = grid[-1] = grid[0] * 0.6 + (grid[1] + grid[-2]) * 0.2
    bpy.data.objects.remove(ob)
    bpy.data.objects.remove(body)
    CACHE.mkdir(parents=True, exist_ok=True)
    np.savez_compressed(kept, grid=grid, long=long, spec=json.dumps([FALL, spec], sort_keys=True))
    return grid, long


def outside(p, grid, gap=0.0046):
    """The simulation knew the body only roughly: whatever sank into the coat comes out again."""
    tree, _ = p.tree("body", "head")
    for step in range(3):
        for i in range(grid.shape[0]):
            for k in range(grid.shape[1]):
                c = Vector(grid[i, k])
                at, n, _, _ = tree.find_nearest(c, 0.03)
                if at is not None and -0.022 < (c - at).dot(n) < gap:
                    grid[i, k] = c + n * (gap - (c - at).dot(n))
        if step < 2:
            grid[1:-1] = grid[1:-1] * 0.7 + (grid[:-2] + grid[2:]) * 0.15
    return grid


def scarf(p, spec, piece):
    grid, long = scarf_cloth(p, spec)
    grid = outside(p, grid)
    along, n = grid.shape[:2]
    ringed = spec.get("style") == "ring"
    thick = 0.0042
    wide = spec.get("wide", 0.17)
    # which way each point faces
    da = np.gradient(grid, axis=0)
    dc = np.gradient(grid, axis=1)
    if ringed:
        da[0] = da[-1] = grid[1] - grid[-2]
    nor = np.cross(da, dc)
    nor /= np.maximum(np.linalg.norm(nor, axis=2, keepdims=True), 1e-9)
    outer, inner = grid + nor * thick / 2, grid - nor * thick / 2
    outer[:, 0] = inner[:, 0] = grid[:, 0]             # the long edges close
    outer[:, -1] = inner[:, -1] = grid[:, -1]
    co = [Vector(v) for v in outer.reshape(-1, 3)] + [Vector(v) for v in inner.reshape(-1, 3)]
    half = along * n
    main, stripe = DYES[spec["dye"]], DYES[spec.get("stripe", spec["dye"])]
    design = spec.get("design", "plain")

    def colour(i, k):
        s = i / (along - 1) * long
        near = min(s, long - s)
        if design == "ends":
            return stripe if (0.030 < near < 0.055 or 0.075 < near < 0.100) else main
        if design == "bands":
            return stripe if int(s / 0.052) % 2 else main
        if design == "college":
            return stripe if k in (3, 4, 9, 10) else main
        return main
    faces, uv, dye = [], [], []
    turns = max(1, round(long / TILE)) if ringed else long / TILE
    for i in range(along - 1):
        for k in range(n - 1):
            a = [(i, k), (i, k + 1), (i + 1, k + 1), (i + 1, k)]
            w = [(k2 / (n - 1) * wide / TILE, i2 / (along - 1) * turns) for i2, k2 in a]
            hue = colour(i, k)
            faces.append(tuple(i2 * n + k2 for i2, k2 in reversed(a)))
            uv.append(w[::-1])
            dye.append([hue] * 4)
            faces.append(tuple(half + i2 * n + k2 for i2, k2 in a))
            uv.append(w)
            dye.append([hue] * 4)
    # nobody sees what lies against the neck or inside a fold
    skin, _ = p.tree("body", "head")
    own = BVHTree.FromPolygons(co, faces)
    rays = [Vector((math.cos(t) * math.sqrt(1 - h * h), math.sin(t) * math.sqrt(1 - h * h), h)) for h in (0.25, 0.6, 0.9) for t in np.arange(8) * math.tau / 8 + h]
    keep = []
    for f in faces:
        a, b, c = co[f[0]], co[f[1]], co[f[3]]
        m = (b - a).cross(c - a)
        if m.length < 1e-10:
            keep.append(False)
            continue
        m.normalize()
        at = sum((co[i] for i in f), Vector()) / 4 + m * 0.0010
        x = m.orthogonal().normalized()
        y = m.cross(x)
        seen = False
        for r in rays:
            way = x * r.x + y * r.y + m * r.z
            if own.ray_cast(at, way, 0.30)[0] is None and skin.ray_cast(at, way, 0.30)[0] is None:
                seen = True
                break
        keep.append(seen)
    at_point = {}                                      # and one row more, so that no gap shows at the turn of a fold
    for f, k in zip(faces, keep):
        for i in f:
            at_point[i] = at_point.get(i, False) or k
    keep = [k or sum(at_point[i] for i in f) >= 2 for f, k in zip(faces, keep)]
    faces, uv, dye = ([v for v, k in zip(x, keep) if k] for x in (faces, uv, dye))
    if not ringed:
        rng = random.Random(p.name + "fringe")
        for row, back in ((0, 1), (along - 1, along - 2)):
            hang = (Vector(grid[row].mean(0)) - Vector(grid[back].mean(0))).normalized()
            hang = (hang + Vector((0, 0, -0.7))).normalized()
            for k in np.linspace(0.3, n - 1.3, 15):
                j = int(k)
                at = Vector(grid[row][j] * (1 - (k - j)) + grid[row][j + 1] * (k - j))
                side = (Vector(grid[row][min(j + 1, n - 1)]) - Vector(grid[row][j])).normalized()
                out = side.cross(hang).normalized()
                size, tip = rng.uniform(0.0030, 0.0042), rng.uniform(0.040, 0.056)
                bend = hang + side * rng.uniform(-0.10, 0.10) + out * rng.uniform(-0.08, 0.08)
                first = len(co)
                for f, r in ((-0.1, 0.8), (0.35, 1.0), (0.9, 0.75)):
                    c = at + hang * tip * f * 0.5 + bend * tip * f * 0.5
                    co += [c + (side * math.cos(t) + out * math.sin(t)) * size * r for t in (0.5, 2.6, 4.7)]
                co.append(at + hang * tip * 0.5 + bend * tip * 0.5)
                hue = colour(row, 0)
                for r in range(2):
                    for t in range(3):
                        e = (t + 1) % 3
                        faces.append((first + r * 3 + t, first + r * 3 + e, first + r * 3 + 3 + e, first + r * 3 + 3 + t))
                        uv.append([(t * 0.05, r * 0.2), (t * 0.05 + 0.05, r * 0.2), (t * 0.05 + 0.05, r * 0.2 + 0.2), (t * 0.05, r * 0.2 + 0.2)])
                        dye.append([hue] * 4)
                for t in range(3):
                    faces.append((first + 6 + t, first + 6 + (t + 1) % 3, first + 9))
                    uv.append([(t * 0.05, 0.4), (t * 0.05 + 0.05, 0.4), (t * 0.05, 0.5)])
                    dye.append([hue] * 3)
    # it goes with the part of the body it lies on; nothing of it with the face
    used = sorted({i for f in faces for i in f})
    new = {i: k for k, i in enumerate(used)}
    co = [co[i] for i in used]
    faces = [tuple(new[i] for i in f) for f in faces]
    piece.add(co, faces, uv, dye, lying_on(p, co))


def lying_on(p, co):
    """The weights of the nearest skin or cloth of the body, evened out. An arm that
    goes up lifts what lies on the shoulder, but not the ends that hang on the chest."""
    tree, keep = p.tree("body", "head", where=lambda v: v.z < p.bone["Head"].z + 0.03)
    allowed = {"Bip01 Neck", "Bip01 Spine", "Bip01 Spine1", "Bip01 Spine2", "Bip01 L Clavicle", "Bip01 R Clavicle"}
    out = []
    for c in co:
        at, _, f, _ = tree.find_nearest(c)
        tri = keep[f][:3]
        a, b, d = (p.co[i] for i in tri)
        area = (b - a).cross(d - a).length or 1e-9
        w = [(b - at).cross(d - at).length / area, (d - at).cross(a - at).length / area, (a - at).cross(b - at).length / area]
        mix = {}
        top = p.bone["Neck"].z
        lifts = min(max((c.z - (top - 0.13)) / 0.10, 0.0), 1.0) * 0.6
        for i, share in zip(tri, w):
            for bone, x in p.weights[i].items():
                bone = bone if bone in allowed else ("Bip01 Neck" if p.co[i].z > top - 0.01 else "Bip01 Spine2")
                if bone.endswith("Clavicle"):
                    mix["Bip01 Spine2"] = mix.get("Bip01 Spine2", 0.0) + x * share * (1 - lifts)
                    x *= lifts
                mix[bone] = mix.get(bone, 0.0) + x * share
        out.append(mix)
    # over the 4 cm round about
    from mathutils.kdtree import KDTree
    kd = KDTree(len(co))
    for i, c in enumerate(co):
        kd.insert(c, i)
    kd.balance()
    even = []
    for c in co:
        mix = {}
        for _, i, d in kd.find_n(c, 24):
            k = math.exp(-(d / 0.028) ** 2)
            for bone, x in out[i].items():
                mix[bone] = mix.get(bone, 0.0) + x * k
        best = sorted(mix.items(), key=lambda x: -x[1])[:4]
        total = sum(x for _, x in best)
        even.append({bone: x / total for bone, x in best})
    return even


# --- Gloves -----------------------------------------------------------------------

def cuff(p, bm, weights, side, mine):
    """At the wrist the glove goes on up the arm: into the sleeve, or with a cuff of
    its own over it, where hand and sleeve (or bare arm) are one piece."""
    wrist, elbow = p.bone[f"{side} Hand"], p.bone[f"{side} Forearm"]
    arm = (elbow - wrist).normalized()
    clothes, _ = p.tree("body", where=lambda v: (v - wrist).length < 0.18)

    def split(co):                                   # along the arm, and out from its middle
        up = (co - wrist).dot(arm)
        off = co - wrist - arm * up
        return up, off.normalized(), off.length

    def sleeve(up, way):
        turned = arm.cross(way) * 0.14
        return max(farthest(clothes, wrist + arm * (up + a), (way + turned * b).normalized(), 0.12) for a in (-0.006, 0.0, 0.006) for b in (-1, 0, 1))
    rim = [e for e in bm.edges if e.is_boundary]
    if not rim:
        return
    edge = [split(v.co) for v in {v for e in rim for v in e.verts}]
    high = max(up for up, _, _ in edge)
    rim = [e for e in rim if all(split(v.co)[0] > high - 0.045 for v in e.verts)]
    edge = [split(v.co) for v in {v for e in rim for v in e.verts}]
    over = sum(sleeve(up, way) - r < 0.004 for up, way, r in edge) > 0.35 * len(edge)
    if not over:
        for go, slim in ((0.003, 0.97), (0.014, 0.80)):          # (narrower inside, so that it never shows through the cloth)
            new = bmesh.ops.extrude_edge_only(bm, edges=rim)["geom"]
            rim = [g for g in new if isinstance(g, bmesh.types.BMEdge) and g.is_boundary]
            for v in [g for g in new if isinstance(g, bmesh.types.BMVert)]:
                weights[v] = next(weights[e.other_vert(v)] for e in v.link_edges if e.other_vert(v) in weights)
                _, way, r = split(v.co)
                v.co = wrist + arm * (high + go) + way * min(r * slim, sleeve(high + go, way) - 0.004)
        return
    glove = BVHTree.FromBMesh(bm)
    low = min(up for up, _, _ in edge) - 0.004
    high = max(high + 0.010, low + 0.026)
    worn = [f for f, s in zip(p.faces, p.slot) if s == "body" and not all(i in mine for i in f) and all((p.co[i] - wrist).length < 0.18 for i in f)]
    nearest = BVHTree.FromPolygons(p.co, worn)
    x = arm.orthogonal().normalized()
    ways = [x * math.cos(t) + arm.cross(x) * math.sin(t) for t in np.arange(22) * math.tau / 22]
    rings = []
    for up, out in ((low - 0.004, None), (low, 0.0052), ((low + high) / 2, 0.0056), (high - 0.002, 0.0054), (high, 0.0018)):
        ring = []
        for way in ways:
            r = farthest(glove, wrist + arm * up, way, 0.12) - 0.0004 if out is None else sleeve(up, way) + out
            v = bm.verts.new(wrist + arm * up + way * r)
            f = worn[nearest.find_nearest(v.co)[2]]
            mix = {}
            for i in f:
                for bone, w in p.weights[i].items():
                    mix[bone] = mix.get(bone, 0.0) + w / len(f)
            weights[v] = mix
            ring.append(v)
        rings.append(ring)
    for low_, high_ in zip(rings, rings[1:]):
        for k in range(len(ways)):
            e = (k + 1) % len(ways)
            bm.faces.new((low_[k], low_[e], high_[e], high_[k]))
    bm.normal_update()


def gloves(p, spec, piece):
    dye = DYES[spec["dye"]]
    thick = 0.0024
    for side in "LR":
        mine = {i for i, w in enumerate(p.weights) if sum(x for b, x in w.items() if b.startswith((f"Bip01 {side} Hand", f"Bip01 {side} Finger"))) > 0.5}
        faces = [f for f, s in zip(p.faces, p.slot) if s == "body" and all(i in mine for i in f)]
        bm = bmesh.new()
        made = {}
        for f in faces:
            for i in f:
                key = tuple(round(c, 5) for c in p.co[i])
                if key not in made:
                    v = bm.verts.new(p.co[i])
                    made[key] = (v, i)
        for f in faces:
            vs = [made[tuple(round(c, 5) for c in p.co[i])][0] for i in f]
            if len(set(vs)) == len(vs):
                try:
                    bm.faces.new(vs)
                except ValueError:
                    pass
        weights = {v: p.weights[i] for v, i in made.values()}
        # only the hand itself, not a scrap of sleeve
        seen, parts = set(), []
        for v in bm.verts:
            if v in seen:
                continue
            stack, part = [v], []
            seen.add(v)
            while stack:
                q = stack.pop()
                part.append(q)
                for e in q.link_edges:
                    o = e.other_vert(q)
                    if o not in seen:
                        seen.add(o)
                        stack.append(o)
            parts.append(part)
        tip = p.bone[f"{side} Finger22"]
        parts.sort(key=lambda x: (min((v.co - tip).length for v in x) > 0.025, -len(x)))          # (nails and rings are parts of their own)
        loose = [v for part in parts[1:] for v in part]
        for v in loose:
            del weights[v]
        bmesh.ops.delete(bm, geom=loose, context="VERTS")
        bm.normal_update()
        for v in bm.verts:
            v.co += v.normal * thick
        cuff(p, bm, weights, side, mine)
        arm = (p.bone[f"{side} Forearm"] - p.bone[f"{side} Hand"]).normalized()
        verts = list(bm.verts)
        for i, v in enumerate(verts):
            v.index = i
        co = [v.co.copy() for v in verts]
        fs, uv = [], []
        flat = arm.orthogonal().normalized()
        other = arm.cross(flat)
        for f in bm.faces:
            ids = tuple(v.index for v in f.verts)
            n = f.normal
            a, b = (flat, arm) if abs(n.dot(other)) > abs(n.dot(flat)) else (other, arm)
            fs.append(ids)
            uv.append([(co[i].dot(a) / TILE * 1.9, co[i].dot(b) / TILE * 1.9) for i in ids])
        keep = [{b: x for b, x in weights[v].items()} for v in verts]
        bm.free()
        piece.add(co, fs, uv, [[dye] * len(f) for f in fs], keep)


# --- Together ---------------------------------------------------------------------

def dress(p):
    piece = Piece()
    spec = CAST["people"][p.name]["winter"]
    if "cap" in spec:
        (flat_cap if spec["cap"].get("kind") == "flat" else knit_cap)(p, spec["cap"], piece)
    if "scarf" in spec:
        scarf(p, spec["scarf"], piece)
    if "gloves" in spec:
        gloves(p, spec["gloves"], piece)
    return piece


def material(name):
    return bpy.data.materials.get(name) or bpy.data.materials.new(name)


def make(p, piece, arm):
    me = bpy.data.meshes.new(p.name)
    me.from_pydata(piece.co, [], piece.faces)
    for cloth in sorted(set(piece.cloth)):
        me.materials.append(material(cloth))
    order = sorted(set(piece.cloth))
    uv = me.uv_layers.new(name="UVMap")
    dye = me.color_attributes.new("dye", "BYTE_COLOR", "CORNER")
    for poly in me.polygons:
        poly.use_smooth = True
        poly.material_index = order.index(piece.cloth[poly.index])
        for k, corner in enumerate(poly.loop_indices):
            uv.data[corner].uv = piece.uv[poly.index][k]
            dye.data[corner].color = (*piece.dye[poly.index][k], 1.0)
    me.validate()
    ob = bpy.data.objects.new(p.name, me)
    bpy.context.scene.collection.objects.link(ob)
    for bone in sorted({b for w in piece.weights for b in w}):
        g = ob.vertex_groups.new(name=bone)
        for i, w in enumerate(piece.weights):
            if w.get(bone, 0.0) > 0.004:
                g.add([i], w[bone], "REPLACE")
    ob.parent = arm
    ob.modifiers.new("Armature", "ARMATURE").object = arm
    me.calc_loop_triangles()
    print(f"  {p.name:8} {len(me.vertices):5} points {len(me.loop_triangles):5} triangles, {', '.join(CAST['people'][p.name]['winter'])}")
    return ob


def main():
    asked = [a for a in sys.argv[sys.argv.index("--") + 1:] if a != "again"] if "--" in sys.argv else []
    for sex in "mf":
        names = [k for k, v in CAST["people"].items() if v["sex"] == sex and "winter" in v and (not asked or k in asked or sex in asked)]
        if not names:
            continue
        empty()
        with bpy.context.temp_override(window=bpy.context.window_manager.windows[0]):
            arm = None
            for name in names:
                p = Person(name)
                piece = dress(p)
                if arm is None:
                    arm = p.arm
                    p.new.remove(arm)
                    arm.name = arm.data.name = "Rig"
                make(p, piece, arm)
                p.remove()
            for o in [o for o in bpy.data.objects if o.type == "MESH" and o.name not in names]:
                bpy.data.objects.remove(o)
            path = (CACHE if asked and sex not in asked else OUT) / f"winter_{sex}.glb"
            bpy.ops.export_scene.gltf(filepath=str(path), export_format="GLB", export_yup=True, export_apply=False, export_materials="EXPORT",
                                      export_image_format="NONE", export_skins=True, export_tangents=False, export_morph=False, export_animations=False,
                                      export_vertex_color="ACTIVE", export_all_influences=False)
            print("wrote", path.relative_to(ROOT), path.stat().st_size // 1024, "KB")


if __name__ == "__main__":
    main()
