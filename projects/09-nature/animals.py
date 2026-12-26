"""Build the animals: deer, a stray dog, cats, rabbits, squirrels, owls and small birds.

    projects/09-nature/fetch.sh                             # the source models, into assets/cache/animals
    blender -b --python projects/09-nature/animals.py       # all of them
    blender -b --python projects/09-nature/animals.py -- deer cat

The bodies are models other people made and share (CC-BY 4.0, credited in
game/assets/animals/CREDITS.md). Here they are turned to face -Y, brought to
their size in metres, thinned out, given one skeleton (beast.py), painted
where they had no coat, and given the clips the game plays. Every animal ends
up as <name>.glb with its clips and one <name>.jpg; the speeds at which the
feet of the walks and runs do not slide are in animals.json.
"""

import json
import math
import sys
from pathlib import Path

import bpy
import bmesh
import numpy as np
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
sys.path.insert(0, str(HERE))
from beast import Frame, Rig, build, bump, parts, smooth, step, wave        # noqa: E402

SOURCE = ROOT / "assets/cache/animals"
OUT = ROOT / "game/assets/animals"
LEGS = ["hind_L", "hind_R", "fore_L", "fore_R"]


# --- Getting a model ready -------------------------------------------------------------------

def load(key, height, turn=0.0, top=None):
    """Import a source model. Returns its meshes, facing -Y with their feet on z = 0, `height` metres up to `top`."""
    bpy.ops.wm.read_homefile(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=str(SOURCE / f"{key}.glb"))
    for o in list(bpy.data.objects):
        o.animation_data_clear()
        if o.name.startswith("Icosphere"):
            bpy.data.objects.remove(o)
    for a in list(bpy.data.actions):
        bpy.data.actions.remove(a)
    for o in bpy.data.objects:
        if o.type == "ARMATURE":
            for pb in o.pose.bones:
                pb.matrix_basis = Matrix.Identity(4)
    bpy.context.view_layer.update()
    meshes = [o for o in bpy.data.objects if o.type == "MESH"]
    for o in meshes:
        m = o.matrix_world.copy()
        o.parent = None
        o.matrix_world = m
        o.modifiers.clear()
        o.vertex_groups.clear()
        if o.data.users > 1:
            o.data = o.data.copy()
    for o in list(bpy.data.objects):
        if o not in meshes:
            bpy.data.objects.remove(o)
    spin = Matrix.Rotation(turn, 4, "Z")
    pts = np.array([spin @ (o.matrix_world @ v.co) for o in meshes for v in o.data.vertices])
    low, high = pts.min(0), pts.max(0)
    size = height / ((high[2] if top is None else top) - low[2])
    fit = Matrix.Scale(size, 4) @ Matrix.Translation((-(low[0] + high[0]) / 2, -(low[1] + high[1]) / 2, -low[2])) @ spin
    for o in meshes:
        o.data.transform(fit @ o.matrix_world)
        o.matrix_world = Matrix.Identity(4)
        bm = bmesh.new()                                   # the file splits every seam; close them again
        bm.from_mesh(o.data)
        bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=height * 2e-5)
        bm.to_mesh(o.data)
        bm.free()
    return meshes


def join(meshes, name):
    """One mesh of them all; every face remembers which it came from ("from")."""
    for i, o in enumerate(meshes):
        a = o.data.attributes.new("from", "INT", "FACE")
        a.data.foreach_set("value", np.full(len(o.data.polygons), i, np.int32))
        if not o.data.uv_layers:
            o.data.uv_layers.new(name="old")
        o.data.uv_layers[0].name = "old"
        for k in list(o.data.uv_layers)[1:]:
            o.data.uv_layers.remove(k)
    bpy.ops.object.select_all(action="DESELECT")
    for o in meshes:
        o.select_set(True)
    bpy.context.view_layer.objects.active = meshes[0]
    if len(meshes) > 1:
        bpy.ops.object.join()
    o = bpy.context.view_layer.objects.active
    o.name = o.data.name = name
    return o


def thin(o, faces):
    """Fewer triangles, keeping the shape."""
    have = sum(len(p.vertices) - 2 for p in o.data.polygons)
    if have <= faces:
        return
    m = o.modifiers.new("thin", "DECIMATE")
    m.ratio = faces / have
    m.use_collapse_triangulate = True
    bpy.context.view_layer.objects.active = o
    bpy.ops.object.modifier_apply(modifier=m.name)


def picture(o_mesh):
    """The base colour picture of a mesh's first material that has one, as linear RGB rows from the bottom, or None."""
    for m in o_mesh.materials:
        if m and m.node_tree:
            for n in m.node_tree.nodes:
                if n.type == "BSDF_PRINCIPLED" and n.inputs["Base Color"].is_linked:
                    todo = [n.inputs["Base Color"].links[0].from_node]
                    while todo:
                        k = todo.pop()
                        if k.type == "TEX_IMAGE" and k.image:
                            im = k.image
                            a = np.empty(im.size[0] * im.size[1] * 4, np.float32)
                            im.pixels.foreach_get(a)
                            return linear(a.reshape(im.size[1], im.size[0], 4)[..., :3])
                        todo += [l.from_node for i in k.inputs for l in i.links]
    return None


def linear(v):
    return np.where(v <= 0.04045, v / 12.92, ((v + 0.055) / 1.055) ** 2.4)


def srgb(v):
    v = np.clip(v, 0, 1)
    return np.where(v <= 0.0031308, v * 12.92, 1.055 * v ** (1 / 2.4) - 0.055)


def sample(img, uv):
    h, w = img.shape[:2]
    x, y = (uv[:, 0] % 1.0) * w - 0.5, (uv[:, 1] % 1.0) * h - 0.5
    x0, y0 = np.floor(x).astype(int), np.floor(y).astype(int)
    fx, fy = (x - x0)[:, None], (y - y0)[:, None]
    at = lambda i, j: img[j % h, i % w]
    return (at(x0, y0) * (1 - fx) + at(x0 + 1, y0) * fx) * (1 - fy) + (at(x0, y0 + 1) * (1 - fx) + at(x0 + 1, y0 + 1) * fx) * fy


def coat(o, name, size, pictures, colour, own_uv=False, keep_old=False, apart=()):
    """One picture for the whole animal. colour(p, n, s, k): linear RGB for arrays of places and normals (metres),
    s what the source picture has there (or None) and k which mesh it came from."""
    me = o.data
    layer = "old" if own_uv else "UVMap"
    if not own_uv and layer not in me.uv_layers:
        me.uv_layers.active = me.uv_layers.new(name=layer)
        unwrap = True
    else:
        unwrap = False
    apart = list(apart)
    if unwrap:
        bpy.ops.object.select_all(action="DESELECT")
        o.select_set(True)
        bpy.context.view_layer.objects.active = o
        from_mesh = np.array([a.value for a in me.attributes["from"].data])
        for chosen, corner, share in ((~np.isin(from_mesh, apart), 0.06 if apart else 0.0, 0.94 if apart else 1.0), (np.isin(from_mesh, apart), 0.0, 0.05)):
            if not chosen.any():                           # the eyes get a corner of their own, away from the fur
                continue
            bpy.context.tool_settings.mesh_select_mode = (False, False, True)
            me.vertices.foreach_set("select", np.zeros(len(me.vertices), bool))
            me.edges.foreach_set("select", np.zeros(len(me.edges), bool))
            me.polygons.foreach_set("select", chosen)
            bpy.ops.object.mode_set(mode="EDIT")
            bpy.ops.uv.smart_project(angle_limit=math.radians(70), island_margin=0.005, area_weight=0.0, correct_aspect=True, scale_to_bounds=False)
            bpy.ops.object.mode_set(mode="OBJECT")
            me = o.data
            uvs = np.empty(len(me.loops) * 2, np.float32)
            me.uv_layers[layer].data.foreach_get("uv", uvs)
            uvs = uvs.reshape(-1, 2)
            loops = np.concatenate([np.arange(p.loop_start, p.loop_start + p.loop_total) for p, c in zip(me.polygons, chosen) if c])
            uvs[loops] = uvs[loops] * share + (corner if share > 0.5 else 0.0)
            me.uv_layers[layer].data.foreach_set("uv", uvs.ravel())
    bm = bmesh.new()
    bm.from_mesh(me)
    bmesh.ops.triangulate(bm, faces=bm.faces)
    uv, old = bm.loops.layers.uv[layer], bm.loops.layers.uv["old"]
    kind = bm.faces.layers.int["from"]
    img = np.zeros((size, size, 3), np.float32)
    have = np.zeros((size, size), bool)
    for f in bm.faces:
        q = np.array([l[uv].uv for l in f.loops]) * size
        lo = np.maximum(np.floor(q.min(0)).astype(int) - 1, 0)
        hi = np.minimum(np.ceil(q.max(0)).astype(int) + 1, size - 1)
        det = (q[1, 1] - q[2, 1]) * (q[0, 0] - q[2, 0]) + (q[2, 0] - q[1, 0]) * (q[0, 1] - q[2, 1])
        if abs(det) < 1e-9 or (hi < lo).any():
            continue
        yy, xx = np.mgrid[lo[1]:hi[1] + 1, lo[0]:hi[0] + 1] + 0.5
        a = ((q[1, 1] - q[2, 1]) * (xx - q[2, 0]) + (q[2, 0] - q[1, 0]) * (yy - q[2, 1])) / det
        b = ((q[2, 1] - q[0, 1]) * (xx - q[2, 0]) + (q[0, 0] - q[2, 0]) * (yy - q[2, 1])) / det
        c = 1 - a - b
        edge = 0.7 / max(abs(det) ** 0.5, 1.0)
        inside = (a > -edge) & (b > -edge) & (c > -edge)
        if not inside.any():
            continue
        w = np.stack([a[inside], b[inside], c[inside]], -1)
        rows, cols = yy[inside].astype(int), xx[inside].astype(int)
        k = f[kind]
        src = sample(pictures[k], w @ np.array([l[old].uv for l in f.loops])) if pictures[k] is not None else None
        img[rows, cols] = colour(w @ np.array([l.vert.co for l in f.loops]), w @ np.array([l.vert.normal for l in f.loops]), src, k)
        have[rows, cols] = True
    bm.free()
    mean = img[have].mean(0)
    for _ in range(8):                                     # past the seams
        for dy, dx in ((0, 1), (0, -1), (1, 0), (-1, 0)):
            r, h = np.roll(np.roll(img, dy, 0), dx, 1), np.roll(np.roll(have, dy, 0), dx, 1)
            fresh = h & ~have
            img[fresh] = r[fresh]
            have |= fresh
    img[~have] = mean
    save(name, img)
    if not own_uv and not keep_old:
        me.uv_layers.remove(me.uv_layers["old"])
    return img


def save(name, rgb):
    OUT.mkdir(parents=True, exist_ok=True)
    h, w = rgb.shape[:2]
    im = bpy.data.images.new("out", w, h)
    im.colorspace_settings.name = "Non-Color"
    full = np.ones((h, w, 4), np.float32)
    full[..., :3] = srgb(rgb)
    im.pixels.foreach_set(full.ravel())
    im.filepath_raw = str(OUT / f"{name}.jpg")
    im.file_format = "JPEG"
    im.save(quality=93)
    bpy.data.images.remove(im)


class Noise:
    """Smooth noise in space, for coats."""

    def __init__(self, seed):
        self.g = np.random.default_rng(seed).random((32, 32, 32)).astype(np.float32)

    def __call__(self, p):
        p = np.asarray(p, np.float32)
        i = np.floor(p).astype(int)
        f = p - i
        f = f * f * (3 - 2 * f)
        out = 0
        for dx in (0, 1):
            for dy in (0, 1):
                for dz in (0, 1):
                    w = np.abs(1 - dx - f[..., 0]) * np.abs(1 - dy - f[..., 1]) * np.abs(1 - dz - f[..., 2])
                    out = out + w * self.g[(i[..., 0] + dx) % 32, (i[..., 1] + dy) % 32, (i[..., 2] + dz) % 32]
        return out


def ramp(x, a, b):
    """0 up to a, 1 from b on (a > b turns it round), as a column."""
    t = np.clip((x - a) / (b - a), 0, 1)
    return (t * t * (3 - 2 * t))[..., None]


def near(p, at, r0, r1):
    """1 within r0 of a place, 0 beyond r1; both sides of the animal."""
    d = np.sqrt((np.abs(p[:, 0]) - abs(at[0])) ** 2 + (p[:, 1] - at[1]) ** 2 + (p[:, 2] - at[2]) ** 2)
    return ramp(d, r1, r0)


def mix(a, b, w):
    return a * (1 - w) + np.asarray(b, np.float32) * w


def eyes(o, which):
    """Two materials: the coat, and the eyes, which the game makes shine."""
    o.data.materials.clear()
    for n in ("coat", "eye"):
        o.data.materials.append(bpy.data.materials.new(n))
    k = np.empty(len(o.data.polygons), np.int32)
    o.data.attributes["from"].data.foreach_get("value", k)
    o.data.polygons.foreach_set("material_index", np.isin(k, which).astype(np.int32))
    o.data.update()


def export(name, o, rig=None, more=None, also=()):
    for x in (o, *also):
        for m in x.data.materials:
            m.use_nodes = True
    if "from" in o.data.attributes:
        o.data.attributes.remove(o.data.attributes["from"])
    for p in o.data.polygons:
        p.use_smooth = True
    bpy.ops.object.select_all(action="DESELECT")
    o.select_set(True)
    for x in also:
        x.select_set(True)
        for p in x.data.polygons:
            p.use_smooth = True
    if rig:
        rig.arm.select_set(True)
    OUT.mkdir(parents=True, exist_ok=True)
    clips = dict(export_animations=True, export_animation_mode="NLA_TRACKS", export_force_sampling=True, export_frame_step=2,
                 export_optimize_animation_size=True) if rig else dict(export_animations=False)
    bpy.ops.export_scene.gltf(filepath=str(OUT / f"{name}.glb"), export_format="GLB", use_selection=True, export_yup=True, export_apply=False,
                              export_materials="EXPORT", export_image_format="NONE", export_skins=rig is not None, export_tangents=False,
                              export_morph=False, export_def_bones=False, **clips)
    info = {"triangles": sum(len(p.vertices) - 2 for p in o.data.polygons)}
    if rig:
        info["speeds"] = {k: v for k, v in rig.speeds.items() if v}
        info["clips"] = list(rig.speeds)
    info.update(more or {})
    file = OUT / "animals.json"
    known = json.loads(file.read_text()) if file.exists() else {}
    known[name] = info
    file.write_text(json.dumps(dict(sorted(known.items())), indent="\t") + "\n")
    print("ANIMAL", name, info, (OUT / f"{name}.glb").stat().st_size // 1024, "KB")


def gait(fr, t, order, duty, travel, lift, off=0.35, fold=0.7, fore_fold=None, spread=0.0):
    """All four feet. order: when in the cycle each foot is set down."""
    for k in LEGS:
        hind = k.startswith("hind")
        f = fold if hind or fore_fold is None else fore_fold
        b = step(t - order[k], duty, travel, lift * (1.0 if hind else 0.9), off, f)
        fr.feet[k] = (b[0], b[1], b[2], spread * (1 if k.endswith("L") else -1))


def planted(fr, moved=None):
    for k in LEGS:
        fr.feet[k] = (moved or {}).get(k, (0.0, 0.0, 0.0, 0.0))


WALK = {"hind_L": 0.0, "fore_L": 0.25, "hind_R": 0.5, "fore_R": 0.75}
TROT = {"hind_L": 0.0, "fore_R": 0.03, "hind_R": 0.5, "fore_L": 0.53}


# --- White-tailed deer -------------------------------------------------------------------------

def deer():
    """A whitetail in its grey-brown winter coat. The antlers are a mesh of their own: does go without."""
    size = 1.12                                            # to the top of the skull
    o = join(load("deer", 1.0, 0.0, 150.0), "deer")
    o.data.transform(Matrix.Scale(size, 4) @ Matrix.Translation((-0.015, 0, 0)) @ Matrix.Rotation(math.radians(5.1), 4, "Z"))
    antlers = _antlers(o, 1.128)
    body, *eye = parts(o.data)
    lids = np.zeros(len(o.data.vertices), bool)
    lids[np.concatenate(eye)] = True
    kinds = np.array([1 if lids[p.vertices[0]] else 0 for p in o.data.polygons], np.int32)
    o.data.attributes["from"].data.foreach_set("value", kinds)
    _thin_some(o, lids, 0.1)
    thin(o, 7600)
    thin(antlers, 900)
    n1, n2 = Noise(3), Noise(4)
    s = size

    def colour(p, n, src, k):
        if k == 1:
            return np.tile(np.float32([0.018, 0.012, 0.009]), (len(p), 1))
        q = p / s
        x, y, z = np.abs(q[:, 0]), q[:, 1], q[:, 2]
        hair = n1(q * [260, 45, 150])
        fine = n2(q * [420, 120, 420])
        c = mix(np.float32([[0.165, 0.112, 0.071]]), [0.096, 0.066, 0.045], ramp(z + n[:, 2] * 0.06, 0.74, 0.86))       # flanks to back
        c = mix(c, [0.205, 0.142, 0.092], ramp(z, 0.62, 0.40) * 0.55)                                                     # legs
        belly = ramp(-n[:, 2], 0.25, 0.75) * ramp(np.abs(y - 0.12), 0.32, 0.20) * ramp(z, 0.50, 0.56)
        c = mix(c, [0.50, 0.44, 0.36], belly)
        inner = ramp(-n[:, 0] * np.sign(q[:, 0]), 0.25, 0.8) * ramp(z, 0.12, 0.3) * ramp(z, 0.66, 0.54)
        c = mix(c, [0.44, 0.37, 0.29], inner * 0.8)
        rump = ramp(y + np.abs(n[:, 1]) * 0.02, 0.425, 0.455) * ramp(z, 0.80, 0.74) * ramp(x, 0.085, 0.05)
        c = mix(c, [0.56, 0.52, 0.46], rump)
        tail = ramp(y, 0.47, 0.50) * ramp(z, 0.76, 0.80)
        c = mix(c, [0.62, 0.59, 0.54], tail * ramp(-n[:, 1] * 0.8 + 0.15 + fine * 0.2, 0.1, 0.35))                        # white under the tail
        head = ramp(y, -0.36, -0.42) * ramp(z, 0.78, 0.82)
        c = mix(c, [0.135, 0.092, 0.062], head * ramp(n[:, 2], 0.0, 0.7))                                                 # forehead
        throat = ramp(y, -0.33, -0.36) * ramp(z, 0.74, 0.77) * ramp(z, 0.885, 0.85) * ramp(-n[:, 2] - n[:, 1] * 0.3, 0.05, 0.4) * ramp(x, 0.07, 0.045)
        c = mix(c, [0.58, 0.53, 0.46], throat)
        ring = near(q, (0.075, -0.445, 0.917), 0.019, 0.030)
        c = mix(c, [0.30, 0.225, 0.16], ring * 0.6)
        muzzle = ramp(y, -0.520, -0.540) * ramp(z, 0.905, 0.880)
        c = mix(c, [0.27, 0.215, 0.165], muzzle * 0.8)
        c = mix(c, [0.60, 0.55, 0.48], ramp(y, -0.50, -0.53) * ramp(-n[:, 2], 0.2, 0.6))                                   # chin
        c = mix(c, [0.016, 0.014, 0.014], ramp(y, -0.566, -0.574) * ramp(z, 0.842, 0.850))                                # nose
        ear = ramp(x, 0.085, 0.10) * ramp(z, 0.93, 0.95) * ramp(y, -0.32, -0.36)
        c = mix(c, mix(np.float32([[0.13, 0.09, 0.062]]), [0.40, 0.33, 0.27], ramp(-n[:, 1], 0.1, 0.6)), ear)
        hoof = np.where(y < 0.1, ramp(z, 0.034, 0.026)[:, 0], ramp(z, 0.102, 0.094)[:, 0])[:, None]
        c = mix(c, [0.020, 0.017, 0.015], hoof)
        return c * (0.68 + 0.64 * (hair * 0.65 + fine * 0.35))[:, None]

    coat(o, "deer", 1024, [None, None], colour, apart=[1])
    eyes(o, [1])
    J = dict(P=(0.30, 0.76), B1=(0.15, 0.775), B2=(-0.06, 0.755), N0=(-0.235, 0.735), N1=(-0.315, 0.84), H=(-0.385, 0.935), nose=(-0.57, 0.86),
             J=(-0.415, 0.872), chin=(-0.555, 0.832), ear0=(0.066, -0.385, 0.955), ear1=(0.17, -0.40, 1.03), tail=[(0.445, 0.80), (0.515, 0.83), (0.565, 0.90), (0.53, 0.965)],
             hip=(0.062, 0.335, 0.715), stifle=(0.078, 0.295, 0.545), hock=(0.077, 0.435, 0.375), hball=(0.077, 0.350, 0.115), htip=(0.077, 0.275, 0.074),
             blade=(0.045, -0.125, 0.775), shoulder=(0.068, -0.215, 0.635), elbow=(0.070, -0.085, 0.535), carpus=(0.072, -0.075, 0.295), fball=(0.074, -0.062, 0.065), ftip=(0.074, -0.122, 0.010))
    J = {k: ([tuple(c * s for c in v) for v in vs] if k == "tail" else tuple(c * s for c in vs)) for k, vs in J.items()}
    rig = build(o, J, 0.016)
    antlers.parent = rig.arm
    antlers.vertex_groups.clear()
    antlers.vertex_groups.new(name="head").add(list(range(len(antlers.data.vertices))), 1.0, "REPLACE")
    antlers.modifiers.new("Armature", "ARMATURE").object = rig.arm
    rig.stand(0.345 * s, -0.13 * s, 0.010 * s)
    rig.slides = ("neck2", "head")
    drop = 0.02 * s                                        # the legs of the model are half folded; this lets them nearly straighten
    hang = lambda fr, much=1.0: [fr.add([b], pitch=-w * much) for b, w in zip(rig.tail, (1.75, 0.75, 1.1))]

    def still(t):
        fr = Frame()
        fr.shift = Vector((0.004 * wave(t), 0, drop + 0.003 * wave(t, 3)))
        planted(fr, {"fore_L": (-0.05, 0, 0, 0), "hind_R": (0.06, 0, 0, 0)})
        hang(fr, 1.0 - 0.10 * bump(t, 0.55, 0.62) - 0.12 * bump(t, 0.64, 0.70))
        fr.add(["chest"], pitch=0.008 * wave(t, 3))
        fr.add(["neck", "neck2"], pitch=-0.10 + 0.02 * wave(t), yaw=0.05 * wave(t, 1, 0.3))
        fr.add(["head"], pitch=0.08)
        fr.add(["ear_L"], yaw=0.5 * bump(t, 0.15, 0.24) + 0.3 * bump(t, 0.7, 0.9))
        fr.add(["ear_R"], yaw=-0.5 * bump(t, 0.4, 0.48) - 0.25 * bump(t, 0.72, 0.95))
        return fr

    def graze(t):
        fr = Frame()
        fr.shift = Vector((0, 0, drop - 0.02 * s))
        fr.turn = (0.15, 0, 0)
        planted(fr, {"fore_L": (-0.17, 0, 0, 0.02), "fore_R": (0.09, 0, 0, 0.01), "hind_R": (0.05, 0, 0, 0)})
        hang(fr, 1.0 - 0.15 * bump(t, 0.3, 0.36) - 0.15 * bump(t, 0.38, 0.44))
        tug = max(0.0, wave(t, 6)) ** 3
        fr.slide = {"neck2": 0.045 * s, "head": 0.045 * s}
        fr.add(["chest"], pitch=0.22)
        fr.add(["neck", "neck2"], pitch=1.80 - 0.10 * tug + 0.05 * wave(t), yaw=0.16 * wave(t) + 0.06 * wave(t, 2))
        fr.add(["head"], pitch=-0.98 + 0.05 * wave(t, 3) + 0.08 * tug)
        fr.add(["jaw"], pitch=0.10 * (0.5 + 0.5 * wave(t, 12)))
        fr.add(["ear_L"], yaw=0.45 * bump(t, 0.5, 0.58))
        fr.add(["ear_R"], yaw=-0.45 * bump(t, 0.12, 0.2))
        return fr

    def walk(t):
        fr = Frame()
        gait(fr, t, WALK, 0.63, 0.52, 0.075, 0.30, 0.75, 0.55)
        fr.shift = Vector((0.010 * wave(t, 1, 0.1), 0, drop + 0.008 * wave(t, 2, 0.05)))
        fr.turn = (0.012 * wave(t, 2, 0.3), 0.035 * wave(t, 1, 0.25), 0.02 * wave(t, 1, 0.1))
        fr.add(["spine", "chest"], yaw=-0.06 * wave(t, 1, 0.25))
        hang(fr, 0.95 + 0.05 * wave(t, 2))
        fr.add(["neck", "neck2"], pitch=0.18 + 0.045 * wave(t, 2, 0.2))
        fr.add(["head"], pitch=-0.14 - 0.03 * wave(t, 2, 0.25))
        return fr

    def bound(t):
        fr = Frame()
        order = {"hind_L": 0.0, "hind_R": 0.07, "fore_L": 0.45, "fore_R": 0.56}
        gait(fr, t, order, 0.21, 0.80, 0.20, 0.5, 0.9, 0.7)
        up = bump(t, 0.14, 0.52)
        fr.shift = Vector((0, 0, drop + 0.13 * up - 0.05 * bump(t, -0.12, 0.16) - 0.05 * bump(t, 0.88, 1.16) - 0.03 * bump(t, 0.5, 0.8)))
        fr.turn = (-0.16 * bump(t, 0.02, 0.42) + 0.17 * bump(t, 0.40, 0.88), 0, 0)
        tuck = bump(t, 0.68, 1.12) + bump(t, -0.32, 0.12)
        fr.add(["spine", "chest"], pitch=0.20 * tuck - 0.10 * bump(t, 0.12, 0.5))
        fr.add(["hips"], pitch=0)
        fr.add(["neck", "neck2"], pitch=0.10 - 0.18 * tuck + 0.12 * up)
        fr.add(["head"], pitch=0.05 - 0.05 * tuck)
        for b, w in zip(rig.tail, (0.0, 0.15, 0.2)):       # the white flag
            fr.add([b], pitch=-w + 0.12 * wave(t, 1, 0.2), yaw=0.25 * wave(t, 1))
        fr.add(["ear_L", "ear_R"], pitch=-0.8)
        return fr

    rig.clip("stand", 5.0, still)
    rig.clip("graze", 7.0, graze)
    rig.clip("walk", 1.10, walk, speed=0.52 / (0.63 * 1.10))
    rig.clip("bound", 0.56, bound, speed=0.80 / (0.21 * 0.56))
    export("deer", o, rig, also=[antlers])


def _antlers(o, z):
    """Cut everything above z that hangs together with the highest point of each side off the mesh, and close the skull."""
    bm = bmesh.new()
    bm.from_mesh(o.data)
    high = [v for v in bm.verts if v.co.z > z]
    left = set(high)
    keep = set()
    while left:
        todo = [left.pop()]
        part = set(todo)
        while todo:
            for e in todo.pop().link_edges:
                for w in e.verts:
                    if w in left:
                        left.discard(w)
                        part.add(w)
                        todo.append(w)
        if max(v.co.z for v in part) > z + 0.12:
            keep |= part
    faces = [f for f in bm.faces if all(v in keep for v in f.verts)]
    mesh = bpy.data.meshes.new("antlers")
    horn = bmesh.new()
    twin = {v: horn.verts.new(v.co) for v in {v for f in faces for v in f.verts}}
    for f in faces:
        horn.faces.new([twin[v] for v in f.verts])
    horn.to_mesh(mesh)
    horn.free()
    bmesh.ops.delete(bm, geom=faces, context="FACES")
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context="VERTS")
    rim = [e for e in bm.edges if e.is_boundary and min(v.co.z for v in e.verts) > z - 0.05 * 1.12]
    bmesh.ops.holes_fill(bm, edges=rim, sides=60)
    bm.to_mesh(o.data)
    bm.free()
    a = bpy.data.objects.new("antlers", mesh)
    bpy.context.scene.collection.objects.link(a)
    mesh.materials.append(bpy.data.materials.new("antler"))
    print("  antlers", len(mesh.vertices), "vertices, rim", len(rim))
    return a


def _thin_some(o, which, ratio):
    """Thin only the vertices in `which` (a mask)."""
    g = o.vertex_groups.new(name="thin")
    g.add([int(i) for i in np.flatnonzero(which)], 1.0, "REPLACE")
    bpy.ops.object.select_all(action="DESELECT")
    o.select_set(True)
    bpy.context.view_layer.objects.active = o
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="DESELECT")
    bpy.ops.object.vertex_group_set_active(group="thin")
    bpy.ops.object.vertex_group_select()
    bpy.ops.mesh.decimate(ratio=ratio)
    bpy.ops.object.mode_set(mode="OBJECT")
    o.vertex_groups.clear()


# --- The stray dog -------------------------------------------------------------------------------

def dog():
    """Nobody's dog: a big tan mongrel with a dark back, white on the chest and paws. The model was a wolf."""
    meshes = load("dog", 0.72, math.radians(90))
    o, pics, names = _atlas(meshes, "dog")
    thin(o, 8200)
    n1 = Noise(8)
    for v in o.data.vertices:                              # a dog's ears, not a wolf's: longer
        x, y, z = v.co.x, v.co.y / 0.923, v.co.z / 0.923
        if z > 0.715 and -0.53 < y < -0.43 and abs(x) > 0.026:
            base = Vector((math.copysign(0.047, x), -0.462 * 0.923, 0.716 * 0.923))
            much = smooth((z - 0.715) / 0.022)
            v.co = v.co.lerp(base + Vector(((v.co.x - base.x) * 1.45, (v.co.y - base.y) * 1.45, (v.co.z - base.z) * 1.75)), much)
    k = 0.72 / 0.78                                        # the joints below were read off at 0.78 m
    grey = lambda src: (src @ np.float32([0.30, 0.55, 0.15]))

    def colour(p, n, src, m):
        kind = names[m]
        if kind != "body":
            return src * np.float32([0.30, 0.17, 0.08]) if kind == "eye" else src * 0.7      # brown eyes
        q = p / k
        x, y, z = np.abs(q[:, 0]), q[:, 1], q[:, 2]
        g = grey(src)
        fur = np.clip(g / 0.115, 0.30, 1.9)[:, None] ** 0.55               # the strands of the wolf's coat
        blotch = n1(q * [9, 7, 9])
        c = np.tile(np.float32([0.235, 0.135, 0.062]), (len(p), 1))        # tan
        back = ramp(z + n[:, 2] * 0.05 + (blotch - 0.5) * 0.10, 0.545, 0.625) * ramp(y, -0.36, -0.26)
        c = mix(c, [0.036, 0.028, 0.023], back * 0.92)
        c = mix(c, [0.036, 0.028, 0.023], ramp(y, 0.36, 0.42) * ramp(n[:, 2], -0.5, 0.3) * 0.8)                          # top of the tail
        c = mix(c, [0.30, 0.20, 0.115], ramp(z, 0.42, 0.30) * 0.6)                                                       # legs
        c = mix(c, [0.55, 0.47, 0.37], ramp(-n[:, 1] - n[:, 2] * 0.5, 0.25, 0.75) * ramp(y, -0.13, -0.20) * ramp(z, 0.55, 0.50) * ramp(x, 0.085, 0.05))   # chest
        c = mix(c, [0.52, 0.45, 0.36], ramp(-n[:, 2], 0.3, 0.8) * ramp(z, 0.30, 0.34) * ramp(y, 0.26, 0.20) * 0.8)       # belly
        c = mix(c, [0.55, 0.49, 0.40], ramp(z + (blotch - 0.5) * 0.06, 0.085, 0.055))                                    # socks
        face = ramp(y, -0.42, -0.47)
        c = mix(c, [0.25, 0.150, 0.075], face * 0.8)
        c = mix(c, [0.045, 0.033, 0.027], face * ramp(np.abs(z - 0.565 - (y + 0.55) * -0.28), 0.052, 0.030) * ramp(y, -0.525, -0.56) * 0.9)     # muzzle
        c = mix(c, [0.050, 0.036, 0.028], near(q, (0.045, -0.528, 0.642), 0.016, 0.028) * 0.8)                           # round the eyes
        c = mix(c, [0.042, 0.032, 0.026], ramp(z, 0.735, 0.752) * ramp(y, -0.42, -0.45))                                 # ears
        c = mix(c, [0.012, 0.011, 0.011], near(q, (0.0, -0.632, 0.568), 0.020, 0.028))                                   # nose
        return c * (0.35 + 0.65 * fur)

    coat(o, "dog", 1024, pics, colour, apart=[i for i, n in enumerate(names) if n != "body"])
    eyes(o, [i for i, n in enumerate(names) if n == "eye"])
    J = dict(P=(0.27, 0.55), B1=(0.12, 0.57), B2=(-0.08, 0.565), N0=(-0.235, 0.575), N1=(-0.34, 0.625), H=(-0.445, 0.665), nose=(-0.63, 0.565),
             J=(-0.475, 0.565), chin=(-0.57, 0.497), ear0=(0.050, -0.465, 0.725), ear1=(0.062, -0.49, 0.775), tail=[(0.335, 0.53), (0.42, 0.435), (0.52, 0.365), (0.63, 0.35)],
             hip=(0.055, 0.275, 0.50), stifle=(0.075, 0.235, 0.335), hock=(0.072, 0.398, 0.215), hball=(0.070, 0.392, 0.045), htip=(0.070, 0.335, 0.012),
             blade=(0.045, -0.155, 0.61), shoulder=(0.068, -0.245, 0.465), elbow=(0.070, -0.140, 0.365), carpus=(0.070, -0.165, 0.145), fball=(0.070, -0.183, 0.045), ftip=(0.070, -0.243, 0.012))
    J = {n: ([tuple(c * k for c in v) for v in vs] if n == "tail" else tuple(c * k for c in vs)) for n, vs in J.items()}
    rig = build(o, J, 0.011)
    rig.stand(0.325 * k, -0.235 * k, 0.012 * k)
    rig.slides = ("neck2", "head")
    shut = -0.30                                           # the wolf was modelled with its mouth open

    def base(pant=0.0, t=0.0):
        fr = Frame()
        fr.add(["jaw"], pitch=shut + 0.24 * pant + 0.035 * pant * wave(t))
        return fr

    def tail(fr, lift, wag=0.0, curl=0.0):
        fr.add(rig.tail, pitch=-lift, yaw=wag)
        fr.add(rig.tail[1:], pitch=-curl)

    def still(t):
        fr = base(0.10, t * 14)
        fr.shift = Vector((0, 0, 0.002 * wave(t, 4)))
        planted(fr, {"fore_R": (0.03, 0, 0, 0), "hind_L": (0.05, 0, 0, 0)})
        fr.add(["chest"], pitch=0.010 * wave(t, 4))
        fr.add(["neck", "neck2"], pitch=-0.42 + 0.03 * wave(t), yaw=0.10 * wave(t, 1, 0.2))
        fr.add(["head"], pitch=0.30, yaw=0.12 * wave(t, 1, 0.1))
        tail(fr, 0.35, 0.30 * wave(t, 9) * (0.4 + 0.6 * bump(t, 0.2, 0.9)), 0.4)
        return fr

    def sit(t, talk=0.0):
        fr = base(0.12, t * 14)
        fr.shift = Vector((0, -0.145 * k, -0.375 * k + 0.002 * wave(t, 4)))
        fr.turn = (-0.80, 0, 0)
        for side, s in (("L", 1), ("R", -1)):
            fr.lie["hind_" + side] = ((164, -36, 176, 181), 9 * s)
            fr.feet["fore_" + side] = (0.02 * k, 0.0, 0.0, -0.008 * s)
        fr.add(["spine"], pitch=-0.10)
        fr.add(["chest"], pitch=0.18 + 0.010 * wave(t, 4))
        fr.add(["neck", "neck2"], pitch=0.10 + 0.03 * wave(t), yaw=0.16 * wave(t, 1, 0.15))
        fr.add(["head"], pitch=0.42, yaw=0.18 * wave(t, 1, 0.1), roll=0.10 * bump(t, 0.55, 0.8))
        fr.add(["tail1"], pitch=1.52)
        fr.add(["tail2"], pitch=0.05, yaw=0.45 * wave(t, 7) * bump(t, 0.3, 0.95))
        fr.add(["tail3"], pitch=0.0, yaw=0.30 * wave(t, 7, -0.1) * bump(t, 0.3, 0.95))
        return fr

    def lie(t):
        fr = base(0.0)
        fr.shift = Vector((0, 0, -0.337 * k + 0.004 * wave(t, 2)))
        fr.turn = (0.0, 0, 0.10)
        for side, s in (("L", 1), ("R", -1)):
            fr.lie["hind_" + side] = ((196, -22, 178, 180), 24 * s)
            fr.lie["fore_" + side] = ((-140, -20, 188, 181, 180), 5 * s)
        fr.add(["spine", "chest"], pitch=0.05 + 0.010 * wave(t, 2))
        fr.add(["neck", "neck2"], pitch=0.66, yaw=0.20)
        fr.add(["head"], pitch=-0.36, roll=0.05)
        fr.add(["ear_L"], pitch=-0.3 * bump(t, 0.4, 0.46))
        fr.add(["tail1"], pitch=0.45, yaw=0.5)
        fr.add(["tail2", "tail3"], pitch=0.45, yaw=1.3)
        return fr

    def walk(t):
        fr = base(0.10, t * 3)
        gait(fr, t, WALK, 0.62, 0.36, 0.055, 0.45, 0.8, 0.75)
        fr.shift = Vector((0.007 * wave(t, 1, 0.1), 0, 0.006 * wave(t, 2, 0.05)))
        fr.turn = (0.012 * wave(t, 2, 0.3), 0.05 * wave(t, 1, 0.25), 0.03 * wave(t, 1, 0.1))
        fr.add(["spine", "chest"], yaw=-0.09 * wave(t, 1, 0.25))
        fr.add(["neck", "neck2"], pitch=-0.18 + 0.04 * wave(t, 2, 0.2))
        fr.add(["head"], pitch=0.20 - 0.03 * wave(t, 2, 0.25))
        tail(fr, 0.25, 0.16 * wave(t, 1, 0.4), 0.3)
        return fr

    def sniff(t):
        fr = base(0.0)
        gait(fr, t, WALK, 0.66, 0.24, 0.035, 0.40, 0.7, 0.7)
        fr.shift = Vector((0.006 * wave(t, 1, 0.1), 0, -0.035 * k + 0.004 * wave(t, 2)))
        fr.turn = (0.20, 0.04 * wave(t, 1, 0.25), 0.02 * wave(t, 1))
        fr.slide = {"neck2": 0.03, "head": 0.03}
        fr.add(["spine", "chest"], pitch=0.34, yaw=-0.08 * wave(t, 1, 0.25))
        fr.add(["neck", "neck2"], pitch=0.66 + 0.03 * wave(t, 4), yaw=0.34 * wave(t))
        fr.add(["head"], pitch=-0.24 + 0.05 * wave(t, 5), yaw=0.10 * wave(t, 2))
        tail(fr, 0.45, 0.35 * wave(t, 4), 0.3)
        return fr

    def trot(t):
        fr = base(0.35, t * 2)
        gait(fr, t, TROT, 0.44, 0.40, 0.085, 0.55, 0.95, 0.9)
        fr.shift = Vector((0, 0, 0.016 * wave(t, 2, -0.02)))
        fr.turn = (0.0, 0.03 * wave(t, 1, 0.25), 0.02 * wave(t))
        fr.add(["spine", "chest"], yaw=-0.05 * wave(t, 1, 0.25))
        fr.add(["neck", "neck2"], pitch=-0.16 + 0.03 * wave(t, 2, 0.3))
        fr.add(["head"], pitch=0.18 - 0.03 * wave(t, 2, 0.35))
        tail(fr, 0.55, 0.12 * wave(t, 1, 0.3), 0.5)
        fr.add(["ear_L", "ear_R"], pitch=-0.12 - 0.12 * wave(t, 2, 0.1))
        return fr

    def run(t):
        fr = base(0.3, t)
        order = {"hind_L": 0.0, "hind_R": 0.09, "fore_L": 0.44, "fore_R": 0.56}
        gait(fr, t, order, 0.23, 0.62, 0.13, 0.7, 1.1, 1.0)
        up = bump(t, 0.16, 0.50)
        tuck = bump(t, 0.68, 1.12) + bump(t, -0.32, 0.12)
        fr.shift = Vector((0, 0, 0.05 * up - 0.04 * tuck - 0.02 * bump(t, 0.45, 0.8)))
        fr.turn = (-0.10 * bump(t, 0.05, 0.45) + 0.14 * bump(t, 0.42, 0.9) - 0.16 * tuck, 0, 0)
        fr.add(["spine", "chest"], pitch=0.52 * tuck - 0.16 * up)
        fr.add(["neck", "neck2"], pitch=0.05 - 0.30 * tuck + 0.12 * up)
        fr.add(["head"], pitch=0.12 - 0.08 * tuck)
        tail(fr, 0.35 + 0.25 * wave(t, 1, 0.1), 0.0, 0.2)
        fr.add(["ear_L", "ear_R"], pitch=-0.45)
        return fr

    def bark(t):
        fr = still(0.0)
        a = bump(t, 0.10, 0.26) + bump(t, 0.36, 0.52) + 0.8 * bump(t, 0.70, 0.86)
        fr.bend["jaw"] = (shut + 0.62 * a, 0, 0)
        fr.shift = Vector((0, 0.020 * a, 0.012 * a))
        fr.add(["chest"], pitch=-0.05 * a)
        fr.add(["neck", "neck2"], pitch=-0.05 - 0.22 * a)
        fr.add(["head"], pitch=0.05 - 0.10 * a)
        fr.add(["ear_L", "ear_R"], pitch=-0.2 * a)
        fr.bend.pop("tail1", None), fr.bend.pop("tail2", None), fr.bend.pop("tail3", None)
        tail(fr, 0.75, 0.10 * wave(t, 6), 0.4)
        return fr

    def shake(t):
        """The wet off its coat: a twist that runs from the head to the tail."""
        fr = base(0.0)
        a = math.sin(math.pi * t) ** 0.6
        planted(fr, {"fore_L": (-0.02, 0, 0, 0.03), "fore_R": (-0.02, 0, 0, -0.03), "hind_L": (0.02, 0, 0, 0.03), "hind_R": (0.02, 0, 0, -0.03)})
        fr.shift = Vector((0, 0, -0.025 * a))
        w = lambda d: wave(t, 9, -d)
        fr.turn = (0, 0, 0.16 * a * w(0.45))
        fr.add(["spine"], roll=0.20 * a * w(0.30))
        fr.add(["chest"], roll=0.26 * a * w(0.18))
        fr.add(["neck", "neck2"], pitch=0.10, roll=0.60 * a * w(0.08))
        fr.add(["head"], roll=0.35 * a * w(0.0), pitch=0.05)
        fr.add(["ear_L", "ear_R"], roll=0.8 * a * w(0.05))
        fr.add(rig.tail, yaw=0.8 * a * w(0.7), pitch=-0.3)
        return fr

    rig.clip("stand", 4.0, still)
    rig.clip("sit", 5.0, sit)
    rig.clip("lie", 5.0, lie)
    rig.clip("walk", 0.86, walk, speed=0.36 / (0.62 * 0.86))
    rig.clip("sniff", 1.10, sniff, speed=0.24 / (0.66 * 1.10))
    rig.clip("trot", 0.46, trot, speed=0.40 / (0.44 * 0.46))
    rig.clip("run", 0.40, run, speed=0.62 / (0.23 * 0.40))
    rig.clip("bark", 1.10, bark, loop=False)
    rig.clip("shake", 1.30, shake, loop=False)
    export("dog", o, rig)


def _atlas(meshes, name):
    """Join a model's meshes. Returns the mesh, the pictures of each, and what each is (body, eye, claw, ...)."""
    words = {"eye": "eye", "claw": "claw", "tooth": "teeth", "teeth": "teeth", "tongue": "tongue", "tounge": "tongue", "gum": "gums"}
    pics, names = [], []
    for o in meshes:
        t = " ".join([o.name, o.data.name] + [m.name for m in o.data.materials if m]).lower()
        names.append(next((v for w, v in words.items() if w in t), "body"))
        pics.append(picture(o.data))
        print("  mesh", o.name, [m.name for m in o.data.materials], names[-1], len(o.data.polygons), None if pics[-1] is None else pics[-1].shape)
    return join(meshes, name), pics, names


# --- Cats ----------------------------------------------------------------------------------------

def cat():
    """A black cat as it came, and the same cat in ginger and in grey tabby with
    white paws: Toby, who is missing on the poster (docs/TOWN.md)."""
    meshes = load("cat", 0.45)
    o, pics, names = _atlas(meshes, "cat")
    lids = np.array([names[f.value] == "eye" for f in o.data.attributes["from"].data])
    mask = np.zeros(len(o.data.vertices), bool)
    for p, l in zip(o.data.polygons, lids):
        if l:
            mask[list(p.vertices)] = True
    if mask.any():
        _thin_some(o, mask, 0.12)
    thin(o, 6000)
    n1, n2 = Noise(5), Noise(6)

    def iris(src, to):
        """The eyes come in a loud green: keep their drawing, give them a cat's colour."""
        return (src @ np.float32([0.3, 0.55, 0.15]))[:, None] * np.float32(to)

    def black(p, n, src, m):
        return src * 1.35 if names[m] != "eye" else iris(src, [1.15, 0.66, 0.10])

    def tabby(dark, mid, pale, eye):
        def colour(p, n, src, m):
            if names[m] == "eye":
                return iris(src, eye)
            x, y, z = p[:, 0], p[:, 1], p[:, 2]
            hair = np.clip((src @ np.float32([0.3, 0.55, 0.15])) / 0.010, 0.3, 2.4)[:, None]
            bend = (n1(p * [16, 14, 16]) - 0.5) * 1.5
            stripe = np.sin((y * 1.0 + np.abs(x) * 0.25 + (z - 0.2) * 0.25 + bend * 0.030) * math.tau / 0.026)
            tail = (y > 0.13) & (z > 0.24)
            stripe = np.where(tail, np.sin((z + y * 0.4) * math.tau / 0.042), stripe)
            legs = (z < 0.13)
            stripe = np.where(legs, np.sin((z + bend * 0.004) * math.tau / 0.030), stripe)
            head = (y < -0.135) & (z > 0.26)
            stripe = np.where(head, np.sin(np.abs(x) * math.tau / 0.017 + 1.2) * (n[:, 2] > 0.2), stripe)
            broken = 0.35 + 0.65 * ramp(n2(p * [55, 38, 22]), 0.30, 0.60)
            c = mix(np.tile(np.float32(mid), (len(p), 1)), dark, ramp(stripe + (n2(p * 90) - 0.5) * 1.3, 0.15, 0.95) * broken * 0.72)
            c = mix(c, dark, ramp(n[:, 2], 0.6, 0.95) * ramp(z, 0.22, 0.25) * 0.45)
            c = mix(c, pale, ramp(-n[:, 2], 0.2, 0.8) * ramp(z, 0.05, 0.12) * 0.85)
            c = mix(c, pale, ramp(-n[:, 1], 0.4, 0.9) * ramp(z, 0.27, 0.24) * ramp(z, 0.15, 0.18) * 0.7)
            c = mix(c, [0.62, 0.58, 0.52], np.maximum(ramp(z + bend * 0.01, 0.045, 0.030), ramp(-n[:, 1], 0.3, 0.8) * ramp(z, 0.275, 0.255) * ramp(z, 0.14, 0.17)))      # paws and bib
            c = mix(c, pale, near(p, (0.012, -0.214, 0.279), 0.010, 0.020) * 0.9)
            c = mix(c, [0.24, 0.10, 0.085], near(p, (0.0, -0.223, 0.291), 0.0045, 0.0075))
            return c * (0.55 + 0.45 * hair)
        return colour

    for name, colour in (("cat_ginger", tabby([0.30, 0.105, 0.030], [0.50, 0.215, 0.075], [0.62, 0.42, 0.25], [1.0, 0.55, 0.12])),
                         ("cat_grey", tabby([0.030, 0.027, 0.024], [0.135, 0.118, 0.098], [0.30, 0.265, 0.225], [0.72, 0.74, 0.22])), ("cat", black)):
        coat(o, name, 1024, pics, colour, keep_old=name != "cat", apart=[i for i, n in enumerate(names) if n == "eye"])
    eyes(o, [i for i, n in enumerate(names) if n == "eye"])
    J = dict(P=(0.105, 0.212), B1=(0.045, 0.225), B2=(-0.045, 0.220), N0=(-0.118, 0.222), N1=(-0.143, 0.254), H=(-0.152, 0.288), nose=(-0.222, 0.288),
             ear0=(0.028, -0.137, 0.316), ear1=(0.041, -0.131, 0.341), tail=[(0.137, 0.25), (0.165, 0.32), (0.192, 0.385), (0.208, 0.425), (0.190, 0.447)],
             hip=(0.021, 0.115, 0.200), stifle=(0.028, 0.080, 0.128), hock=(0.022, 0.112, 0.066), hball=(0.022, 0.070, 0.016), htip=(0.022, 0.044, 0.008),
             blade=(0.020, -0.100, 0.235), shoulder=(0.028, -0.152, 0.183), elbow=(0.027, -0.110, 0.135), carpus=(0.021, -0.124, 0.056), fball=(0.020, -0.137, 0.022), ftip=(0.018, -0.161, 0.016))
    rig = build(o, J, 0.0042)
    rig.stand(0.060, -0.150, 0.007, 0.007)

    def sit(t):
        fr = Frame()
        fr.shift = Vector((0, -0.088, -0.166 + 0.0008 * wave(t, 3)))
        fr.turn = (-0.86, 0, 0)
        for side, s in (("L", 1), ("R", -1)):
            fr.lie["hind_" + side] = ((168, -34, 178, 181), 10 * s)
            fr.feet["fore_" + side] = (0.004, 0.0, 0.0, -0.007 * s)
        fr.add(["spine"], pitch=-0.12)
        fr.add(["chest"], pitch=0.28 + 0.012 * wave(t, 3))
        fr.add(["neck", "neck2"], pitch=0.16, yaw=0.22 * wave(t, 1, 0.15))
        fr.add(["head"], pitch=0.50 + 0.03 * wave(t, 2), yaw=0.26 * wave(t, 1, 0.1), roll=0.08 * bump(t, 0.5, 0.7))
        fr.add(["ear_L"], yaw=0.5 * bump(t, 0.2, 0.25))
        fr.add(["ear_R"], yaw=-0.5 * bump(t, 0.62, 0.68))
        fr.add(["tail1"], pitch=-0.20, yaw=0.5)
        fr.add(["tail2"], pitch=-0.18, yaw=0.9)
        fr.add(["tail3"], yaw=0.7, pitch=0.0)
        fr.add(["tail4"], yaw=0.5 + 0.35 * bump(t, 0.35, 0.45) + 0.4 * bump(t, 0.75, 0.85), pitch=0.10)
        return fr

    def loaf(t):
        fr = Frame()
        fr.shift = Vector((0, 0, -0.118 + 0.002 * wave(t, 2)))
        for side, s in (("L", 1), ("R", -1)):
            fr.lie["hind_" + side] = ((196, -24, 178, 180), 14 * s)
            fr.lie["fore_" + side] = ((-126, -22, 184, 184, 184), 4 * s)
        fr.add(["spine", "chest"], pitch=0.03 + 0.010 * wave(t, 2))
        fr.add(["neck", "neck2"], pitch=0.22 + 0.06 * wave(t))
        fr.add(["head"], pitch=0.05 + 0.10 * bump(t, 0.3, 0.6))
        fr.add(["tail1"], pitch=-1.50, yaw=0.7)
        fr.add(["tail2"], pitch=-0.15, yaw=0.9)
        fr.add(["tail3", "tail4"], yaw=1.0, pitch=0.2)
        return fr

    def stroll(t):
        fr = Frame()
        gait(fr, t, WALK, 0.64, 0.19, 0.026, 0.40, 0.8, 0.85)
        fr.shift = Vector((0.003 * wave(t, 1, 0.1), 0, -0.006 + 0.003 * wave(t, 2, 0.05)))
        fr.turn = (0.01 * wave(t, 2, 0.3), 0.07 * wave(t, 1, 0.25), 0.03 * wave(t, 1, 0.1))
        fr.add(["spine", "chest"], yaw=-0.13 * wave(t, 1, 0.25))
        fr.add(["neck", "neck2"], pitch=0.16 + 0.02 * wave(t, 2, 0.2))
        fr.add(["head"], pitch=-0.08)
        fr.add(["tail1", "tail2"], pitch=-0.20, yaw=0.16 * wave(t))
        fr.add(["tail3", "tail4"], pitch=-0.30 + 0.10 * wave(t, 1, 0.2), yaw=0.30 * wave(t, 1, -0.15))
        return fr

    def stalk(t):
        """Low, the tail held out behind."""
        fr = stroll(t)
        fr.shift.z -= 0.035
        fr.add(["neck", "neck2"], pitch=0.30)
        fr.add(["head"], pitch=-0.25)
        fr.add(["tail1"], pitch=-0.95)
        return fr

    def run(t):
        fr = Frame()
        order = {"hind_L": 0.0, "hind_R": 0.10, "fore_L": 0.45, "fore_R": 0.57}
        gait(fr, t, order, 0.24, 0.32, 0.055, 0.7, 1.1, 1.0)
        up = bump(t, 0.16, 0.50)
        tuck = bump(t, 0.68, 1.12) + bump(t, -0.32, 0.12)
        fr.shift = Vector((0, 0, -0.012 + 0.028 * up - 0.018 * tuck))
        fr.turn = (-0.12 * bump(t, 0.05, 0.45) + 0.14 * bump(t, 0.42, 0.9) - 0.20 * tuck, 0, 0)
        fr.add(["spine", "chest"], pitch=0.68 * tuck - 0.20 * up)
        fr.add(["neck", "neck2"], pitch=0.25 - 0.36 * tuck + 0.12 * up)
        fr.add(["head"], pitch=-0.05 - 0.10 * tuck)
        fr.add(["tail1"], pitch=-0.85 + 0.2 * wave(t))
        fr.add(["tail2", "tail3", "tail4"], pitch=-0.4 + 0.3 * wave(t, 1, -0.2))
        fr.add(["ear_L", "ear_R"], pitch=-0.6)
        return fr

    def wash(t):
        """Sitting, licking a front paw and wiping its face with it."""
        fr = sit(0.0)
        lick = wave(t, 10)
        wipe = bump(t, 0.55, 0.95)
        fr.feet.pop("fore_L")
        fr.lie["fore_L"] = ((-128, -62, 158 - 8 * lick * (1 - wipe) - 42 * wipe, 118 - 30 * wipe, 80 - 20 * wipe), -8 - 10 * wipe)
        fr.bend["neck"] = fr.bend["neck2"] = (0.20 + 0.05 * wipe, 0.05, 0)
        fr.bend["head"] = (0.72 + 0.05 * lick * (1 - wipe), 0.16 + 0.10 * wipe, 0.28 * wipe * wave(t, 6))
        return fr

    rig.clip("sit", 6.0, sit)
    rig.clip("wash", 4.0, wash)
    rig.clip("loaf", 6.0, loaf)
    rig.clip("walk", 0.62, stroll, speed=0.19 / (0.64 * 0.62))
    rig.clip("stalk", 0.95, stalk, speed=0.19 / (0.64 * 0.95))
    rig.clip("run", 0.32, run, speed=0.32 / (0.24 * 0.32))
    export("cat", o, rig)


# --- Cottontails -----------------------------------------------------------------------------------

def rabbit():
    meshes = load("rabbit", 0.235)
    o, pics, names = _atlas(meshes, "rabbit")
    names[1] = "eye"
    mask = np.zeros(len(o.data.vertices), bool)
    for p, f in zip(o.data.polygons, o.data.attributes["from"].data):
        if names[f.value] == "eye":
            mask[list(p.vertices)] = True
    if mask.any():
        _thin_some(o, mask, 0.12)
    thin(o, 3600)
    k = 0.235 / 0.24

    def colour(p, n, src, m):
        if names[m] == "eye":
            return np.tile(np.float32([0.022, 0.012, 0.008]), (len(p), 1))
        y, z = p[:, 1] / k, p[:, 2] / k
        c = src * np.float32([1.02, 0.96, 0.86])
        tail = ramp(y, 0.176, 0.186) * ramp(z, 0.030, 0.036) * ramp(z, 0.112, 0.105)
        return mix(c, np.float32([[0.62, 0.59, 0.54]]) * (0.7 + 2.2 * src[:, 1:2]), tail * 0.85)       # the cotton tail

    coat(o, "rabbit", 1024, pics, colour, apart=[1])
    eyes(o, [i for i, n in enumerate(names) if n == "eye"])
    J = dict(P=(0.125, 0.125), B1=(0.075, 0.145), B2=(0.005, 0.137), N0=(-0.072, 0.117), N1=(-0.103, 0.120), H=(-0.130, 0.137), nose=(-0.203, 0.104),
             J=(-0.150, 0.100), chin=(-0.192, 0.088), ear0=(0.018, -0.124, 0.166), ear1=(0.055, -0.034, 0.236), tail=[(0.166, 0.050), (0.187, 0.070), (0.201, 0.106)],
             hip=(0.045, 0.125, 0.115), stifle=(0.054, 0.060, 0.070), hock=(0.060, 0.140, 0.023), hball=(0.062, 0.036, 0.013), htip=(0.062, -0.002, 0.008),
             blade=(0.028, -0.030, 0.145), shoulder=(0.040, -0.085, 0.095), elbow=(0.052, -0.020, 0.064), carpus=(0.052, -0.057, 0.028), fball=(0.052, -0.100, 0.017), ftip=(0.052, -0.127, 0.014))
    J = {n: ([tuple(c * k for c in v) for v in vs] if n == "tail" else tuple(c * k for c in vs)) for n, vs in J.items()}
    rig = build(o, J, 0.0042)
    rig.stand(J["htip"][1], J["ftip"][1], 0.007, 0.012)

    def ears(fr, back, t=0.0):
        fr.add(["ear_L"], pitch=-back, yaw=0.5 * bump(t, 0.3, 0.36))
        fr.add(["ear_R"], pitch=-back, yaw=-0.5 * bump(t, 0.6, 0.66))

    def sit(t):
        fr = Frame()
        planted(fr)
        chew = 1.0 if t < 0.62 else 0.0
        fr.shift = Vector((0, 0, 0.0008 * wave(t, 6)))
        fr.add(["chest"], pitch=0.010 * wave(t, 6))
        fr.add(["neck", "neck2"], pitch=0.42 * smooth(t * 8) * smooth((0.66 - t) * 8) + 0.02 * wave(t, 2), yaw=0.08 * wave(t))
        fr.add(["head"], pitch=0.05 + 0.03 * chew * wave(t, 18))
        fr.add(["jaw"], pitch=0.10 * chew * (0.5 + 0.5 * wave(t, 18)))
        ears(fr, 0.12, t)
        return fr

    def alert(t):
        """Up on its haunches, the ears turning."""
        fr = Frame()
        for side in "LR":
            fr.feet["hind_" + side] = (0.0, 0.0, 0.0, 0.0)
            fr.lie["fore_" + side] = ((-96, -62, -146, -112, -96), (3 if side == "L" else -3))
        fr.shift = Vector((0, -0.012, -0.018 + 0.0008 * wave(t, 8)))
        fr.turn = (-0.62, 0, 0)
        fr.add(["spine", "chest"], pitch=-0.40)
        fr.add(["neck", "neck2"], pitch=0.45, yaw=0.10 * wave(t))
        fr.add(["head"], pitch=0.42, yaw=0.22 * wave(t, 1, 0.1))
        ears(fr, -0.45, t)
        return fr

    def leap(seconds, travel, duty, height, stretch):
        def make(t):
            fr = Frame()
            order = {"hind_L": 0.0, "hind_R": 0.02, "fore_L": 0.46, "fore_R": 0.54}
            gait(fr, t, order, duty, travel, height * 1.1, 0.95, 1.0, 0.9)
            up = bump(t, 0.10, 0.52)
            tuck = bump(t, 0.70, 1.16) + bump(t, -0.30, 0.16)
            fr.shift = Vector((0, -0.01, 0.014 + height * up + 0.020 * bump(t, 0.45, 0.95)))
            fr.turn = (-0.30 * bump(t, 0.0, 0.40) + 0.24 * bump(t, 0.38, 0.92), 0, 0)
            fr.add(["spine", "chest"], pitch=0.10 * tuck - (0.30 + stretch) * up)
            fr.add(["neck", "neck2"], pitch=0.10 - 0.25 * tuck + 0.10 * up)
            fr.add(["head"], pitch=0.05)
            fr.add(["tail1"], pitch=0.5)
            ears(fr, 0.35 + stretch + 0.25 * wave(t, 1, 0.1))
            return fr
        return make

    rig.clip("sit", 5.0, sit)
    rig.clip("alert", 4.0, alert)
    rig.clip("hop", 0.50, leap(0.50, 0.15, 0.26, 0.045, 0.0), speed=0.15 / (0.26 * 0.50))
    rig.clip("run", 0.30, leap(0.30, 0.24, 0.17, 0.075, 0.25), speed=0.24 / (0.17 * 0.30))
    export("rabbit", o, rig)


# --- Squirrels, owls: a few bones, set by hand ------------------------------------------------------

def _bones(o, bones, weights):
    """bones: (name, parent, head, tail); weights: name -> one number per vertex."""
    data = bpy.data.armatures.new("Rig")
    arm = bpy.data.objects.new("Rig", data)
    bpy.context.scene.collection.objects.link(arm)
    bpy.ops.object.select_all(action="DESELECT")
    arm.select_set(True)
    bpy.context.view_layer.objects.active = arm
    bpy.ops.object.mode_set(mode="EDIT")
    for n, p, a, b in bones:
        e = data.edit_bones.new(n)
        e.head, e.tail = a, b
        e.parent = data.edit_bones[p] if p else None
    bpy.ops.object.mode_set(mode="OBJECT")
    w = np.stack([weights[b[0]] for b in bones], 1).astype(np.float64)
    w /= np.maximum(w.sum(1, keepdims=True), 1e-6)
    o.vertex_groups.clear()
    for i, b in enumerate(bones):
        g = o.vertex_groups.new(name=b[0])
        for v in np.flatnonzero(w[:, i] > 0.01):
            g.add([int(v)], float(w[v, i]), "REPLACE")
    o.parent = arm
    o.modifiers.new("Armature", "ARMATURE").object = arm
    return Rig(arm, bones[0][0], {}, 0)


BRUSH = [(0.054, 0.034), (0.098, 0.048), (0.121, 0.098), (0.113, 0.158), (0.115, 0.210), (0.146, 0.240)]      # a squirrel's tail, (y, z) from the rump up


def _line(points, n):
    """n places along a smooth line through the points, and which way it goes there."""
    p = np.array(points, np.float64)
    p = np.vstack([2 * p[0] - p[1], p, 2 * p[-1] - p[-2]])
    out = []
    for t in np.linspace(0, len(points) - 1, n):
        i = min(int(t), len(points) - 2)
        f = t - i
        a, b, c, d = p[i:i + 4]
        out.append(0.5 * (2 * b + (c - a) * f + (2 * a - 5 * b + 4 * c - d) * f ** 2 + (3 * b - a - 3 * c + d) * f ** 3))
    out = np.array(out)
    way = np.gradient(out, axis=0)
    return out, way / np.linalg.norm(way, axis=1, keepdims=True)


def _brush_width(t):
    return np.interp(t, [0, 0.12, 0.35, 0.65, 0.88, 1.0], [0.007, 0.016, 0.025, 0.026, 0.018, 0.003])


def _brush():
    """What is under the hair of the tail: flat like a feather. (Dense: it is thinned out with the rest.)"""
    rings, sides = 80, 40
    at, way = _line(BRUSH, rings)
    co, faces = [], []
    for i in range(rings):
        w = _brush_width(i / (rings - 1))
        for k in range(sides):
            a = math.tau * k / sides
            up = math.sin(a) * w * 0.62
            co.append((math.cos(a) * w, at[i][0] - way[i][1] * up, at[i][1] + way[i][0] * up))
    for i in range(rings - 1):
        for k in range(sides):
            m = (k + 1) % sides
            faces.append((i * sides + k, i * sides + m, (i + 1) * sides + m, (i + 1) * sides + k))
    faces += [tuple(reversed(range(sides))), tuple(range((rings - 1) * sides, rings * sides))]
    me = bpy.data.meshes.new("brush")
    me.from_pydata(co, [], faces)
    bm = bmesh.new()
    bm.from_mesh(me)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(me)
    bm.free()
    o = bpy.data.objects.new("brush", me)
    bpy.context.scene.collection.objects.link(o)
    return o


def _hairs(o, many, seed=3):
    """Hair standing out of the tail, long at its sides: narrow triangles that take their colour from the strip
    at the left edge of the picture."""
    rng = np.random.default_rng(seed)
    at, way = _line(BRUSH, 200)
    me = o.data
    n, loops = len(me.vertices), len(me.loops)
    co, uv = [], []
    for k in range(many):
        t = 0.05 + 0.95 * rng.random() ** 0.85
        i = min(int(t * 199), 199)
        a = rng.choice([0.0, math.pi]) + rng.normal(0, 0.55)               # most of them at the two sides
        side, front = math.cos(a), math.sin(a)
        w = _brush_width(t)
        along = np.array([0, way[i][0], way[i][1]])
        depth = np.array([0, -way[i][1], way[i][0]])
        out = np.array([side, 0, 0]) + depth * front
        foot = np.array([0, *at[i]]) + np.array([side * w, 0, 0]) * 0.8 + depth * front * w * 0.50
        go = out * (0.62 - 0.40 * t ** 4) + along * (0.88 + 0.4 * t ** 4) + rng.normal(0, 0.09, 3)
        go /= np.linalg.norm(go)
        long = (0.022 + 0.022 * abs(side) + 0.010 * t ** 6) * rng.uniform(0.7, 1.15) * min(1.0, 0.40 + t * 2.0)
        wide = along * rng.uniform(0.0026, 0.0050)
        co += [foot - wide, foot + wide, foot + go * long]
        row = rng.integers(0, 12) / 12.0
        uv += [(0.004, row + 0.012), (0.004, row + 0.070), (0.044, row + 0.041)]
    me.vertices.add(len(co))
    me.vertices.foreach_set("co", np.concatenate([np.array([v.co for v in me.vertices][:n]).ravel(), np.array(co).ravel()]))
    old = len(me.polygons)
    me.loops.add(len(co))
    me.polygons.add(many)
    verts = np.empty(loops + len(co), np.int32)
    me.loops.foreach_get("vertex_index", verts)
    verts[loops:] = n + np.arange(len(co))
    me.loops.foreach_set("vertex_index", verts)
    start = np.empty(old + many, np.int32)
    me.polygons.foreach_get("loop_start", start)
    start[old:] = loops + 3 * np.arange(many)
    me.polygons.foreach_set("loop_start", start)
    me.update(calc_edges=True)
    me.validate()
    assert len(me.polygons) == old + many
    layer = me.uv_layers["UVMap"].data
    for k, q in enumerate(uv):
        layer[loops + k].uv = q
    for k in range(old, old + many):
        me.attributes["from"].data[k].value = 2


def squirrel():
    """A grey squirrel, sitting up with its hands at its mouth. The model's own tail is a thin one, and its photo was
    taken from the side: it gets a brush, and grey fur wherever the photo is drawn out."""
    meshes = load("squirrel", 0.21)
    bpy.data.objects.remove(meshes[2])
    meshes[2] = _brush()
    o, pics, names = _atlas(meshes, "squirrel")
    part = {0: "body", 1: "legs", 2: "tail", 3: "arms", 4: "ears"}
    thin(o, 2700)
    noise = Noise(11)

    def ticked(p, way, across=430.0, along=130.0, soft=0.0):
        """Every hair is banded: light tips over a dark ground, drawn out along the body."""
        way = np.array(way, np.float32) / np.linalg.norm(way)
        run = (p @ way)[:, None] * way
        q = (p - run) * across + run * along
        k = 0.62 * noise(q + 40) + 0.38 * noise(q * 2.3 + 11)
        return smoothstep(k, 0.30 - soft, 0.72 + soft)[:, None]

    def colour(p, n, src, m):
        kind = part[m]
        x, y, z = np.abs(p[:, 0]), p[:, 1], p[:, 2]
        if kind == "tail":
            t = ticked(p, (0, 0.1, 1.0), 520, 110, 0.16)
            c = mix(np.float32([[0.040, 0.033, 0.026]]), [0.165, 0.135, 0.102], t)
            return mix(c, np.float32([0.17, 0.164, 0.155]) * (0.5 + 0.8 * t), ramp(x, 0.012, 0.021) * 0.55)       # greyer to the sides
        t = ticked(p, (0, -0.77, 0.64) if kind == "body" else (0, -1.0, 0.25) if kind == "arms" else (0, 0.2, 1.0), soft=0.0 if kind == "body" else 0.16)
        c = mix(np.float32([[0.045, 0.038, 0.030]]), [0.190, 0.174, 0.150], t)
        c = mix(c, c * np.float32([1.16, 0.96, 0.74]), ramp(n[:, 2] + n[:, 1], 0.2, 0.9) * 0.8)                       # browner along the back
        if kind in ("body", "legs"):
            q = src * 0.58
            g = q.mean(1, keepdims=True)
            q = mix(q, g * np.float32([1.10, 1.0, 0.87]), np.full((len(p), 1), 0.85 if kind == "legs" else 0.60))       # less blue than the photo
            c = mix(c, q, ramp(np.abs(n[:, 0]), 0.42, 0.72))
        pale = np.float32([0.325, 0.305, 0.270]) * (0.80 + 0.25 * t)
        if kind == "body":
            c = mix(c, pale, ramp(-n[:, 1] - n[:, 2] * 0.6, 0.35, 0.85) * ramp(z, 0.140, 0.118) * 0.92)                 # white down the front
            c = mix(c, np.float32([0.185, 0.130, 0.083]) * (0.75 + 0.4 * t), ramp(-y, 0.100, 0.116) * ramp(np.abs(n[:, 0]), 0.75, 0.45) * ramp(z, 0.140, 0.150) * 0.6)
            c = mix(c, [0.022, 0.016, 0.014], ramp(np.sqrt(x ** 2 + (y + 0.127) ** 2 + (z - 0.139) ** 2), 0.0075, 0.0045))   # the nose
        elif kind == "legs":
            c = mix(c, pale, ramp(np.where(p[:, 0] > 0, -n[:, 0], n[:, 0]), 0.45, 0.85) * 0.75)                           # and inside the thighs
            c = mix(c, np.float32([0.20, 0.168, 0.132]) * (0.8 + 0.3 * t), ramp(z, 0.016, 0.008))
        elif kind == "arms":
            c = mix(c, np.float32([0.21, 0.175, 0.138]) * (0.8 + 0.3 * t), ramp(-y, 0.080, 0.096))
            c = mix(c, pale, ramp(-n[:, 2], 0.45, 0.85) * 0.6)
        else:
            c = mix(c, np.float32([0.25, 0.215, 0.175]) * (0.8 + 0.3 * t), ramp(-n[:, 1], 0.2, 0.7) * 0.7)
        return c

    img = coat(o, "squirrel", 512, pics, colour, apart=(9,))
    size = img.shape[0]                                                  # the strip for the hairs: brown, a dark band, silver tips
    wide = int(size * 0.047)
    for r in range(12):
        y0, y1 = r * size // 12, (r + 1) * size // 12
        yy, xx = np.mgrid[y0:y1, 0:wide]
        along = xx / wide
        fine = np.random.default_rng(r).random(y1 - y0)[yy - y0, None]
        c = np.stack([np.interp(along, [0, 0.20, 0.34, 0.46, 0.60, 1.0], v) for v in
                      ([0.060, 0.140, 0.036, 0.042, 0.26, 0.42], [0.050, 0.106, 0.030, 0.036, 0.253, 0.41], [0.040, 0.074, 0.025, 0.031, 0.24, 0.395])], -1)
        img[y0:y1, 0:wide] = c * (0.80 + 0.4 * fine.reshape(y1 - y0, wide, 1))
    img[:, wide:int(size * 0.058)] = [0.17, 0.164, 0.155]
    save("squirrel", img)
    _hairs(o, 950)
    kind = np.zeros(len(o.data.vertices), np.int32)
    for p, f in zip(o.data.polygons, o.data.attributes["from"].data):
        kind[list(p.vertices)] = f.value
    eyes(o, [])
    co = np.array([v.co for v in o.data.vertices])
    foot = (kind == 1) & (co[:, 2] < 0.013) & (co[:, 1] < 0.012)                    # the toes a little wider
    mid = np.where(co[:, 0] > 0, 0.047, -0.047)
    co[foot, 0] = (mid + (co[:, 0] - mid) * (1.0 + 0.7 * smoothstep(-co[:, 1], -0.012, 0.012)))[foot]
    along = (0.05 - co[:, 1]) * 0.77 + (co[:, 2] - 0.05) * 0.64                    # from the rump to the head
    body = kind == 0
    up = smoothstep(along, 0.03, 0.08) * body
    head = smoothstep(along, 0.125, 0.150) * body
    h = np.where(kind == 4, 1.0, head)[:, None]                                    # the model's head is a toy's: smaller and narrower
    neck = np.array([0, -0.055, 0.150])
    co = co * (1 - h) + (neck + (co - neck) * [0.82, 0.93, 0.90]) * h
    o.data.vertices.foreach_set("co", co.ravel())
    tail = kind == 2
    line = _line(BRUSH, 200)[0]
    t = np.argmin(((co[:, None, 1:] - line[None]) ** 2).sum(2), 1) / 199.0
    t2, t3 = smoothstep(t, 0.30, 0.46) * tail, smoothstep(t, 0.60, 0.78) * tail
    left = co[:, 0] > 0
    w = {"rump": body * (1 - up), "chest": body * (up - head).clip(0), "head": np.where(kind == 4, 1.0, head),
         "leg_L": (kind == 1) & left, "leg_R": (kind == 1) & ~left, "arm_L": (kind == 3) & left, "arm_R": (kind == 3) & ~left,
         "tail1": tail * (1 - t2), "tail2": tail * (t2 - t3).clip(0), "tail3": tail * t3}
    j = [(0, *line[int(k * 199)]) for k in (0.03, 0.38, 0.69, 0.97)]
    rig = _bones(o, [("rump", None, (0, 0.05, 0.055), (0, 0.02, 0.085)), ("chest", "rump", (0, 0.02, 0.085), (0, -0.05, 0.145)), ("head", "chest", (0, -0.05, 0.145), (0, -0.12, 0.155)),
                     ("leg_L", "rump", (0.045, 0.03, 0.055), (0.045, 0.0, 0.01)), ("leg_R", "rump", (-0.045, 0.03, 0.055), (-0.045, 0.0, 0.01)),
                     ("arm_L", "chest", (0.045, -0.042, 0.115), (0.03, -0.11, 0.13)), ("arm_R", "chest", (-0.033, -0.042, 0.115), (-0.018, -0.11, 0.13)),
                     ("tail1", "rump", j[0], j[1]), ("tail2", "tail1", j[1], j[2]), ("tail3", "tail2", j[2], j[3])], w)

    def eat(t):
        fr = Frame()
        busy = 1.0 if t < 0.7 else 0.0
        nib = wave(t, 30) * busy
        fr.add(["chest"], pitch=0.05 + 0.015 * wave(t, 3))
        fr.add(["head"], pitch=0.05 * nib - 0.10 * (1 - busy), yaw=0.35 * bump(t, 0.72, 0.98))
        fr.add(["arm_L", "arm_R"], pitch=0.10 * nib)
        flick = bump(t, 0.40, 0.45) + bump(t, 0.47, 0.52) + bump(t, 0.80, 0.86)
        fr.add(["tail1"], pitch=0.10 * flick)
        fr.add(["tail2", "tail3"], pitch=0.45 * flick + 0.05 * wave(t, 2))
        return fr

    def run(t):
        """Bounding along, level with the ground; up a trunk it is the same turned on end."""
        fr = Frame()
        up = bump(t, 0.05, 0.60)
        fold = bump(t, 0.62, 1.05) + bump(t, -0.38, 0.05)
        fr.shift = Vector((0, -0.01, 0.018 + 0.040 * up + 0.022 * fold))
        fr.turn = (0.62 - 0.30 * bump(t, 0.0, 0.4) + 0.28 * bump(t, 0.45, 0.95), 0, 0)
        fr.add(["chest"], pitch=0.16 + 0.35 * fold - 0.15 * up)
        fr.add(["head"], pitch=-0.62 - 0.30 * fold)
        fr.add(["arm_L", "arm_R"], pitch=1.25 - 1.0 * up + 0.7 * fold)
        fr.add(["leg_L", "leg_R"], pitch=-0.75 + 1.25 * up - 0.75 * fold)
        fr.add(["tail1"], pitch=-1.05 + 0.20 * wave(t, 1, 0.1))
        fr.add(["tail2"], pitch=-0.75 + 0.25 * wave(t, 1, -0.05))
        fr.add(["tail3"], pitch=0.10 + 0.30 * wave(t, 1, -0.2))
        return fr

    rig.clip("eat", 4.0, eat)
    rig.clip("run", 0.34, run, speed=2.6)
    export("squirrel", o, rig)


def smoothstep(x, a, b):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def _owl(name, height, plane, neck, low, faces, eye_at=()):
    meshes = load(name, height)
    o, pics, names = _atlas(meshes, name)
    bm = bmesh.new()
    bm.from_mesh(o.data)
    bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], plane_co=(0, 0, low), plane_no=(0, 0, 1), clear_inner=True)
    bm.to_mesh(o.data)
    bm.free()
    o.data.transform(Matrix.Translation((0, 0, -low)))
    thin(o, faces)
    coat(o, name, 512, pics, lambda p, n, src, m: src * 1.25)
    if eye_at:                                             # the faces of the eyes: a material of their own
        k = np.zeros(len(o.data.polygons), np.int32)
        for i, p in enumerate(o.data.polygons):
            if any((p.center - Vector(e) + Vector((0, 0, low))).length < 0.0105 for e in eye_at):
                k[i] = 1
        o.data.attributes["from"].data.foreach_set("value", k)
        print("  eye faces", int(k.sum()))
    eyes(o, [1] if eye_at else [])
    co = np.array([v.co for v in o.data.vertices]) + np.array([0, 0, low])
    w = smoothstep(co[:, 2] - (plane[0] + plane[1] * co[:, 1]), -plane[2], plane[2])
    n = Vector(neck) - Vector((0, 0, low))
    rig = _bones(o, [("body", None, (0, 0, 0.06), (0, 0, 0.12)), ("head", "body", n, n + Vector((0, 0, 0.05)))], {"body": 1 - w, "head": w})

    def still(t):
        fr = Frame()
        fr.turn = (0.012 * wave(t, 2), 0, 0)
        fr.add(["head"], pitch=0.03 * wave(t, 1), roll=0.0)
        return fr
    rig.clip("sit", 4.0, still)
    export(name, o, rig)


def screech_owl():
    _owl("screech_owl", 0.29, (0.213, 0.33, 0.014), (-0.015, -0.015, 0.215), 0.050, 3000, ((-0.042, -0.088, 0.231), (-0.0056, -0.094, 0.230)))


def barn_owl():
    _owl("barn_owl", 0.42, (0.350, 0.25, 0.014), (-0.045, -0.055, 0.335), 0.045, 3200)


# --- Birds that come in flocks: each sitting, and each in the air ---------------------------------------

def birds():
    """crow, pigeon and sparrow, sitting and flying, and geese; one picture for them all. Only the sparrow was made
    with its wings open, so the others fly with its wings, made larger and in their own colours. The wings carry how far
    they are from the shoulder in their second UVs, and the game's shader beats them (flock_bird.gdshader)."""
    pics, all_parts = [], []
    kinds = []                                             # per mesh: (bird, what)

    def take(key, height, turn=0.0):
        """A model by itself, kept as plain data because every load() starts from an empty file."""
        meshes = load(key, height, turn)
        out = []
        for o in meshes:
            me = o.data
            uv = np.zeros((len(me.loops), 2), np.float32)
            if me.uv_layers:
                flat = np.empty(len(me.loops) * 2, np.float32)
                me.uv_layers[0].data.foreach_get("uv", flat)
                uv = flat.reshape(-1, 2)
            out.append(dict(co=np.array([v.co for v in me.vertices]), faces=[list(p.vertices) for p in me.polygons], loops=[list(p.loop_indices) for p in me.polygons], uv=uv, pic=picture(me)))
        return out

    def cut(m, keep):
        """The faces whose every corner is in the mask."""
        ids = [i for i, f in enumerate(m["faces"]) if all(keep[v] for v in f)]
        return dict(m, faces=[m["faces"][i] for i in ids], loops=[m["loops"][i] for i in ids])

    crow, pigeon, sparrow = take("crow", 0.27), take("pigeon", 0.33, math.radians(-90)), take("sparrow", 0.19)
    pigeon = [m for m in pigeon if len(m["co"]) != 61]                              # not the disc it stands on
    sp = sparrow[0]
    x, y, z = np.abs(sp["co"][:, 0]), sp["co"][:, 1], sp["co"][:, 2]
    wing = (x > 0.0215) & (z > 0.072)
    core = ~((x > 0.030) & (z > 0.060))
    wings, trunk = cut(sp, wing), cut(sp, core)
    hinge = np.array([0.022, 0.0, 0.098])

    def spread(at, size):
        """The sparrow's wings for another bird: hinge at `at` (x, y, z), `size` times as large, level."""
        c = wings["co"].copy()
        s = np.sign(c[:, 0])
        d = np.stack([np.abs(c[:, 0]) - hinge[0], c[:, 1] + 0.004, c[:, 2] - hinge[2]], 1) * size
        a = -math.radians(40)                              # it was made with the wings half up
        out = np.stack([d[:, 0] * math.cos(a) - d[:, 2] * math.sin(a), d[:, 1], d[:, 0] * math.sin(a) + d[:, 2] * math.cos(a)], 1)
        co = np.stack([(out[:, 0] + at[0]) * s, out[:, 1] + at[1], out[:, 2] + at[2]], 1)
        return dict(wings, co=co, wing=np.stack([out[:, 0], out[:, 2]], 1))

    def closed(m):
        """The body with the holes shut where its wings were, and a tree to find its skin with."""
        bm = bmesh.new()
        vs = [bm.verts.new(c) for c in m["co"]]
        fs = [bm.faces.new([vs[i] for i in f]) for f in m["faces"]]
        bmesh.ops.holes_fill(bm, edges=[e for e in bm.edges if e.is_boundary], sides=0)
        bm.normal_update()
        bm.verts.index_update()
        tree = BVHTree.FromBMesh(bm)
        new = [[v.index for v in f.verts] for f in bm.faces if f not in set(fs)]
        bm.free()
        first = m["loops"][0]
        return dict(m, faces=m["faces"] + new, loops=m["loops"] + [[first[0]] * len(f) for f in new]), tree

    def folded(tree):
        """Wings laid back along its sides: a leaf-shaped piece on the skin."""
        co, faces, na, nb = [], [], 9, 5
        for s in (1.0, -1.0):
            start = len(co)
            for i in range(na):
                t = i / (na - 1)
                y, z = -0.034 + 0.100 * t, 0.100 - 0.046 * t
                h = 0.0195 * math.sin(math.pi * (0.16 + 0.84 * t) ** 0.85) ** 0.8 + 0.0008
                for j in range(nb):
                    v = j / (nb - 1) * 2 - 1
                    py, pz = y + 0.42 * h * v, z + 0.91 * h * v
                    hit = tree.ray_cast(Vector((0.09 * s, py, pz)), Vector((-s, 0, 0)))[0]
                    skin = abs(hit.x) if hit else 0.0
                    x = max(skin, 0.0255 * (1 - t) ** 0.35 * math.sqrt(max(0.0, 1 - 0.55 * v * v)), 0.008) + 0.0022 * (1 - abs(v) ** 3 * 0.8)
                    co.append((x * s, py, pz))
            for i in range(na - 1):
                for j in range(nb - 1):
                    q = [start + i * nb + j, start + (i + 1) * nb + j, start + (i + 1) * nb + j + 1, start + i * nb + j + 1]
                    faces.append(q if s > 0 else q[::-1])
        return dict(co=np.array(co), faces=faces, loops=[[0] * 4] * len(faces), uv=np.zeros((1, 2), np.float32), pic=None)

    def level(m, about, degrees, lift=0.0):
        r = np.array(Matrix.Rotation(math.radians(degrees), 3, "X"))
        return dict(m, co=(m["co"] - about) @ r.T + about + np.array([0, 0, lift]))

    def no_legs(m, z, y0=-9.0, y1=9.0):
        c = m["co"]
        return cut(m, ~((c[:, 2] < z) & (c[:, 1] > y0) & (c[:, 1] < y1)))

    def goose():
        """A goose as it is seen from below: a long neck, a full body, a short tail."""
        rings, n = [], 10
        for y, r, z in ((-0.50, 0.004, 0.02), (-0.475, 0.018, 0.022), (-0.44, 0.032, 0.022), (-0.40, 0.026, 0.016), (-0.30, 0.024, 0.0), (-0.20, 0.040, -0.006), (-0.10, 0.082, -0.010),
                        (0.02, 0.100, -0.010), (0.14, 0.086, -0.004), (0.24, 0.050, 0.006), (0.34, 0.034, 0.010), (0.40, 0.020, 0.010)):
            flat = 0.35 if y > 0.27 else 0.9
            rings.append([(math.cos(math.tau * i / n) * r * (1.7 if y > 0.27 else 1.0), y, z + math.sin(math.tau * i / n) * r * flat) for i in range(n)])
        co = np.array([p for ring in rings for p in ring])
        faces = [[k * n + i, k * n + (i + 1) % n, (k + 1) * n + (i + 1) % n, (k + 1) * n + i] for k in range(len(rings) - 1) for i in range(n)]
        return dict(co=co, faces=faces, loops=[[0, 0, 0, 0]] * len(faces), uv=np.zeros((1, 2), np.float32), pic=None)

    trunk, skin = closed(trunk)
    plan = [("crow_sit", [(m, "crow") for m in crow], 1300),
            ("crow_fly", [(level(no_legs(m, 0.058, -0.13, 0.02), np.array([0, 0, 0.15]), 20), "crow") for m in crow] + [(spread((0.040, -0.075, 0.165), 3.0), "crow wing")], 1100),
            ("pigeon_sit", [(m, "pigeon") for m in pigeon], 1300),
            ("pigeon_fly", [(level(no_legs(m, 0.088, -0.09, 0.075), np.array([0, 0, 0.17]), 36), "pigeon") for m in pigeon] + [(spread((0.034, -0.05, 0.19), 2.15), "pigeon wing")], 1100),
            ("sparrow_sit", [(trunk, "sparrow"), (folded(skin), "sparrow folded wing")], 900),
            ("sparrow_fly", [(level(no_legs(trunk, 0.034, -0.04, 0.03), np.array([0, 0, 0.08]), 16), "sparrow"), (spread((0.0215, -0.004, 0.092), 1.0), "sparrow wing")], 800),
            ("goose_fly", [(goose(), "goose"), (spread((0.070, -0.07, 0.03), 5.2), "goose wing")], 600)]
    bpy.ops.wm.read_homefile(use_empty=True)
    made = []
    for name, pieces, faces in plan:
        objs = []
        for m, what in pieces:
            me = bpy.data.meshes.new(name)
            used = sorted({v for f in m["faces"] for v in f})
            back = {v: i for i, v in enumerate(used)}
            me.from_pydata([tuple(m["co"][v]) for v in used], [], [[back[v] for v in f] for f in m["faces"]])
            uv = me.uv_layers.new(name="old")
            uv.data.foreach_set("uv", np.array([m["uv"][l] for ls in m["loops"] for l in ls], np.float32).ravel())
            beat = me.uv_layers.new(name="beat")
            if "wing" in m:
                w = m["wing"][[v for f in m["faces"] for v in f]]
                beat.data.foreach_set("uv", np.stack([w[:, 0], 1 - w[:, 1]], 1).astype(np.float32).ravel())
            else:
                beat.data.foreach_set("uv", np.tile(np.float32([0, 1]), len(me.loops)))
            a = me.attributes.new("from", "INT", "FACE")
            a.data.foreach_set("value", np.full(len(me.polygons), len(kinds), np.int32))
            kinds.append((name.split("_")[0], "folded" if "folded" in what else "wing" if "wing" in what else "body", name))
            pics.append(m["pic"])
            o = bpy.data.objects.new(name, me)
            bpy.context.scene.collection.objects.link(o)
            objs.append(o)
        bpy.ops.object.select_all(action="DESELECT")
        for o in objs:
            o.select_set(True)
        bpy.context.view_layer.objects.active = objs[0]
        if len(objs) > 1:
            bpy.ops.object.join()
        o = bpy.context.view_layer.objects.active
        o.name = name
        bm = bmesh.new()
        bm.from_mesh(o.data)
        bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-6)
        bm.to_mesh(o.data)
        bm.free()
        thin(o, faces)
        a = o.data.attributes.new("bird", "INT", "FACE")
        a.data.foreach_set("value", np.full(len(o.data.polygons), len(made), np.int32))
        made.append(o)
    bpy.ops.object.select_all(action="DESELECT")
    for o in made:
        o.select_set(True)
    bpy.context.view_layer.objects.active = made[0]
    bpy.ops.object.join()
    o = bpy.context.view_layer.objects.active
    noise = Noise(21)

    def colour(p, n, src, m):
        bird, what, name = kinds[m]
        grey = (src.mean(1, keepdims=True) if src is not None else np.full((len(p), 1), 0.1))
        if bird == "crow":
            return src * 1.0 if what == "body" else np.float32([[0.013, 0.013, 0.016]]) * (0.4 + 5.0 * grey)
        if bird == "sparrow":
            if what != "folded":
                return src * 1.25
            t = (p[:, 1] + 0.034) / 0.100                  # brown feathers with pale edges, a white bar, dark long ones behind
            across = (p[:, 2] - (0.100 - 0.046 * t)) / 0.018
            c = mix(np.float32([[0.200, 0.115, 0.060]]), [0.055, 0.036, 0.024], ramp(np.sin((across * 2.6 + t * 1.2) * math.tau) + (noise(p * 300) - 0.5), 0.1, 0.7) * 0.85)
            c = mix(c, [0.085, 0.060, 0.042], ramp(t, 0.55, 0.75))
            c = mix(c, [0.46, 0.40, 0.32], ramp(np.abs(t - 0.30 - across * 0.05), 0.030, 0.012) * 0.8)
            return mix(c, [0.30, 0.22, 0.15], ramp(np.sin((across * 3.4) * math.tau), 0.75, 0.95) * ramp(t, 0.35, 0.45) * 0.7)
        if bird == "goose":
            c = np.tile(np.float32([0.115, 0.095, 0.075]), (len(p), 1))
            if what == "wing":
                return c * (0.4 + 4.0 * grey)
            y = p[:, 1]
            c = mix(c, [0.36, 0.32, 0.27], ramp(-n[:, 2], 0.0, 0.8) * ramp(y, -0.16, -0.10))
            c = mix(c, [0.012, 0.012, 0.013], ramp(y, -0.15, -0.18))
            c = mix(c, [0.62, 0.61, 0.58], ramp(np.abs(y + 0.425), 0.022, 0.012) * ramp(n[:, 2], 0.2, -0.3))
            return mix(c, [0.60, 0.59, 0.56], ramp(np.abs(y - 0.25), 0.045, 0.030))
        # a rock dove: slate head, green and purple neck, pale grey back, two dark bars, dark end of the tail
        c = np.tile(np.float32([0.225, 0.245, 0.275]), (len(p), 1))
        c = c * (0.86 + 0.28 * noise(p * 160))[:, None]
        if what == "wing":
            return c * (0.5 + 3.4 * grey)
        x, y, z = np.abs(p[:, 0]), p[:, 1], p[:, 2]
        if name.endswith("fly"):                           # back to where it stood, to find the same places
            r = np.array(Matrix.Rotation(math.radians(-36), 3, "X"))
            q = (p - np.array([0, 0, 0.17])) @ r.T + np.array([0, 0, 0.17])
            y, z = q[:, 1], q[:, 2]
        c = mix(c, [0.060, 0.070, 0.090], ramp(z, 0.272, 0.288))
        sheen = ramp(z, 0.200, 0.215) * ramp(z, 0.283, 0.270) * ramp(y, 0.0, -0.02)
        c = mix(c, mix(np.float32([[0.060, 0.095, 0.080]]), [0.105, 0.065, 0.100], ramp(noise(p * 45), 0.4, 0.6)), sheen * 0.8)
        side = ramp(x, 0.040, 0.050)
        for k in (0.075, 0.105):
            c = mix(c, [0.028, 0.029, 0.033], side * ramp(np.abs((y - k) + (z - 0.12) * 0.55), 0.011, 0.006))
        c = mix(c, [0.045, 0.047, 0.053], ramp(y, 0.125, 0.150) * ramp(x, 0.045, 0.035))
        legs = ramp(z, 0.075, 0.060) * ramp(np.abs(y), 0.10, 0.07)
        c = mix(c, [0.26, 0.095, 0.080], legs)
        c = mix(c, [0.05, 0.05, 0.055], near(p, (0.0, -0.117, 0.290), 0.010, 0.016))
        c = mix(c, [0.42, 0.40, 0.38], near(p, (0.0, -0.103, 0.300), 0.004, 0.007))
        return mix(c, [0.55, 0.16, 0.04], near(p, (0.014, -0.090, 0.309), 0.0035, 0.0055))

    coat(o, "birds", 1024, pics, colour)
    o.data.uv_layers["UVMap"].active_render = True
    names = list(o.data.uv_layers.keys())
    print("  layers", names)
    flat, beat = (np.empty(len(o.data.loops) * 2, np.float32) for _ in range(2))
    o.data.uv_layers["UVMap"].data.foreach_get("uv", flat)
    o.data.uv_layers["beat"].data.foreach_get("uv", beat)
    for k in names:
        o.data.uv_layers.remove(o.data.uv_layers[k])
    o.data.uv_layers.new(name="UVMap").data.foreach_set("uv", flat)
    o.data.uv_layers.new(name="beat").data.foreach_set("uv", beat)
    o.data.materials.clear()
    o.data.materials.append(bpy.data.materials.new("coat"))
    which = np.array([a.value for a in o.data.attributes["bird"].data])
    count = {}
    for i, (name, _, _) in enumerate(plan):
        d = o.copy()
        d.data = o.data.copy()
        d.name = d.data.name = name
        bpy.context.scene.collection.objects.link(d)
        bm = bmesh.new()
        bm.from_mesh(d.data)
        layer = bm.faces.layers.int["bird"]
        bmesh.ops.delete(bm, geom=[f for f in bm.faces if f[layer] != i], context="FACES")
        bm.to_mesh(d.data)
        bm.free()
        for p in d.data.polygons:
            p.use_smooth = True
            p.material_index = 0
        count[name] = len(d.data.polygons)
        for a in ("bird", "from"):
            d.data.attributes.remove(d.data.attributes[a])
    bpy.data.objects.remove(o)
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.export_scene.gltf(filepath=str(OUT / "birds.glb"), export_format="GLB", use_selection=True, export_yup=True, export_apply=False, export_materials="EXPORT",
                              export_image_format="NONE", export_animations=False, export_tangents=False)
    print("ANIMAL birds", count, (OUT / "birds.glb").stat().st_size // 1024, "KB")


BUILD = {"deer": deer, "dog": dog, "cat": cat, "rabbit": rabbit, "squirrel": squirrel, "screech_owl": screech_owl, "barn_owl": barn_owl, "birds": birds}


def main():
    only = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else list(BUILD)
    for name in only:
        BUILD[name]()


if __name__ == "__main__":
    main()
