"""A four-legged animal's skeleton and the way it moves.

`build` puts one and the same skeleton into any animal, from a list of where
its joints are, and shares the skin out among the bones. The animal faces -Y
and stands on z = 0, in metres; its left is +X.

A `Frame` says where the body is, how the back, neck and tail are bent and
where each foot is. `Rig.pose` finds every bone's place for it: the feet stay
where they are put, and the joints of a leg fold the way they do in life.
`Rig.clip` keys a whole action. Gaits are made of `step`: a foot stands and
slides back under the body, then is lifted, folded and set down ahead. The
game moves the animal at the speed the feet slide.
"""

import math

import bpy
import bmesh
import numpy as np
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree

FPS = 30
SPINE = [("hips", None, "P", "B1"), ("spine", "hips", "B1", "B2"), ("chest", "spine", "B2", "N0"), ("neck", "chest", "N0", "N1"),
         ("neck2", "neck", "N1", "H"), ("head", "neck2", "H", "nose")]
HIND = [("thigh", "hips", "hip", "stifle"), ("shin", "thigh", "stifle", "hock"), ("hock", "shin", "hock", "hball"), ("toes", "hock", "hball", "htip")]
FORE = [("blade", "chest", "blade", "shoulder"), ("arm", "blade", "shoulder", "elbow"), ("forearm", "arm", "elbow", "carpus"),
        ("wrist", "forearm", "carpus", "fball"), ("hand", "wrist", "fball", "ftip")]
# How the joints of a leg share out a fold: + the lower part goes back, - it goes forward.
HIND_FOLD = [1.0, -1.15]
FORE_FOLD = [0.55, -1.0, 1.05]


def smooth(t):
    t = max(0.0, min(1.0, t))
    return t * t * (3 - 2 * t)


def bump(t, a, b):
    """0 at a, 1 in the middle, 0 at b."""
    return math.sin(math.pi * (t - a) / (b - a)) if a < t < b else 0.0


def wave(t, turns=1, shift=0.0):
    return math.sin(math.tau * (t * turns + shift))


def wrap(a):
    return (a + math.pi) % (2 * math.pi) - math.pi


# --- The skeleton and the skin ------------------------------------------------------------------

def build(o, joints, voxel):
    """Give the mesh `o` a skeleton. joints: name -> (y, z) on the middle line or (x, y, z) for the left side."""
    at = {}
    for k, v in joints.items():
        if k == "tail":
            continue
        at[k] = Vector((0.0, *v)) if len(v) == 2 else Vector(v)
    bones = [(n, p, at[a], at[b]) for n, p, a, b in SPINE]
    if "J" in at:
        bones.append(("jaw", "head", at["J"], at["chin"]))
    tail = [Vector((0.0, *v)) for v in joints["tail"]]
    for i in range(len(tail) - 1):
        bones.append((f"tail{i + 1}", f"tail{i}" if i else "hips", tail[i], tail[i + 1]))
    for side, s in (("L", 1.0), ("R", -1.0)):
        m = lambda v: Vector((v.x * s, v.y, v.z))
        if "ear0" in at:
            bones.append((f"ear_{side}", "head", m(at["ear0"]), m(at["ear1"])))
        for chain in (HIND, FORE):
            for i, (n, p, a, b) in enumerate(chain):
                bones.append((f"{n}_{side}", p if i == 0 else f"{p}_{side}", m(at[a]), m(at[b])))
    data = bpy.data.armatures.new("Rig")
    arm = bpy.data.objects.new("Rig", data)
    bpy.context.scene.collection.objects.link(arm)
    _pick(arm)
    bpy.ops.object.mode_set(mode="EDIT")
    for n, p, a, b in bones:
        e = data.edit_bones.new(n)
        e.head, e.tail = a, b
        e.parent = data.edit_bones[p] if p else None
    bpy.ops.object.mode_set(mode="OBJECT")
    _skin(o, arm, [b[0] for b in bones], voxel)
    o.parent = arm
    mod = o.modifiers.new("Armature", "ARMATURE")
    mod.object = arm
    legs = {}
    for side in "LR":
        s = 1 if side == "L" else -1
        tip = lambda v: Vector((v.x * s, v.y, v.z))
        legs["hind_" + side] = ([f"{c[0]}_{side}" for c in HIND[:3]], "toes_" + side, tip(at["htip"]), HIND_FOLD)
        legs["fore_" + side] = ([f"{c[0]}_{side}" for c in FORE[:4]], "hand_" + side, tip(at["ftip"]), FORE_FOLD)
    return Rig(arm, "hips", legs, len(tail) - 1)


def _pick(o):
    bpy.ops.object.select_all(action="DESELECT")
    o.select_set(True)
    bpy.context.view_layer.objects.active = o


def parts(mesh):
    """The loose parts of a mesh: arrays of vertex numbers, the largest first."""
    n = len(mesh.vertices)
    up = np.arange(n)
    e = np.empty(len(mesh.edges) * 2, np.int32)
    mesh.edges.foreach_get("vertices", e)
    e = e.reshape(-1, 2)
    while True:                                  # every vertex takes the lowest number it can reach
        low = np.minimum(up[e[:, 0]], up[e[:, 1]])
        new = up.copy()
        np.minimum.at(new, e[:, 0], low)
        np.minimum.at(new, e[:, 1], low)
        new = new[new]
        if (new == up).all():
            break
        up = new
    order = np.argsort(up, kind="stable")
    cuts = np.flatnonzero(np.diff(up[order])) + 1
    return sorted(np.split(order, cuts), key=len, reverse=True)


def _skin(o, arm, names, voxel):
    """Weights from a clean, closed copy of the body; loose parts (eyes, antlers, claws) stay stiff."""
    body = o.copy()
    body.data = o.data.copy()
    bpy.context.scene.collection.objects.link(body)
    _pick(body)
    r = body.modifiers.new("r", "REMESH")
    r.mode, r.voxel_size = "VOXEL", voxel
    bpy.ops.object.modifier_apply(modifier="r")
    keep = parts(body.data)[0]
    bm = bmesh.new()
    bm.from_mesh(body.data)
    bm.verts.ensure_lookup_table()
    ok = set(keep.tolist())
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if v.index not in ok], context="VERTS")
    bm.to_mesh(body.data)
    bm.free()
    bpy.ops.object.select_all(action="DESELECT")
    body.select_set(True)
    arm.select_set(True)
    bpy.context.view_layer.objects.active = arm
    bpy.ops.object.parent_set(type="ARMATURE_AUTO")
    index = {n: i for i, n in enumerate(names)}
    group = {g.index: index[g.name] for g in body.vertex_groups if g.name in index}
    w = np.zeros((len(body.data.vertices), len(names)), np.float32)
    for v in body.data.vertices:
        for g in v.groups:
            if g.group in group:
                w[v.index, group[g.group]] = g.weight
    bare = int((w.sum(1) < 1e-4).sum())
    print(f"  skin: closed copy {len(w)} vertices, {bare} without a bone")
    body.data.calc_loop_triangles()
    tris = [tuple(t.vertices) for t in body.data.loop_triangles]
    co = [v.co.copy() for v in body.data.vertices]
    tree = BVHTree.FromPolygons(co, tris)
    out = np.zeros((len(o.data.vertices), len(names)), np.float32)
    for v in o.data.vertices:
        p, _, f, _ = tree.find_nearest(v.co)
        a, b, c = tris[f]
        d = [1.0 / max((co[i] - p).length, 1e-6) for i in (a, b, c)]
        out[v.index] = (w[a] * d[0] + w[b] * d[1] + w[c] * d[2]) / sum(d)
    x = np.array([v.co.x for v in o.data.vertices])
    for i, n in enumerate(names):                          # a left leg never pulls at the right one
        if n.endswith(("_L", "_R")):
            out[:, i] *= np.clip(0.5 + (x if n.endswith("_L") else -x) / voxel, 0, 1)
    loose = parts(o.data)
    for part in loose[1:]:
        if len(part) < len(loose[0]) * 0.2:
            m = out[part].sum(0)
            stiff = np.zeros_like(m)
            stiff[int(np.argmax(m))] = 1.0
            out[part] = stiff
    top = np.argsort(out, 1)[:, :-4]
    np.put_along_axis(out, top, 0.0, 1)
    out /= np.maximum(out.sum(1, keepdims=True), 1e-6)
    out[out < 0.01] = 0.0
    out /= np.maximum(out.sum(1, keepdims=True), 1e-6)
    o.vertex_groups.clear()
    for i, n in enumerate(names):
        g = o.vertex_groups.new(name=n)
        for v in np.flatnonzero(out[:, i]):
            g.add([int(v)], float(out[v, i]), "REPLACE")
    bpy.data.objects.remove(body)


# --- Posing -------------------------------------------------------------------------------------

class Leg:
    def __init__(self, rig, bones, toe, tip, fold):
        self.bones, self.toe = bones, toe
        self.points = [rig.rest[b].translation.copy() for b in bones] + [rig.rest[toe].translation.copy()]
        self.tip = Vector(tip)
        self.home = Vector((tip[0], tip[1], 0.0))      # where the foot stands under the body
        d = [(self.points[i + 1] - self.points[i]) for i in range(len(bones))]
        self.length = [math.hypot(v.y, v.z) for v in d]
        self.angle = [math.atan2(v.z, v.y) for v in d]
        self.turn = [wrap(self.angle[i] - self.angle[i - 1]) for i in range(1, len(bones))]
        self.fold = fold
        s = np.linspace(-2.2, 2.7, 900)
        reach = np.array([self._reach(v) for v in s])
        top = int(np.argmax(reach))
        last = len(s)
        for i in range(top + 1, len(s)):
            if reach[i] >= reach[i - 1]:
                last = i
                break
        self.s, self.reach = s[top:last][::-1], reach[top:last][::-1]
        self.sole = 0.0

    def _shape(self, s):
        a = self.angle[0]
        out = [a]
        for t, w in zip(self.turn, self.fold):
            a = a + t + w * s
            out.append(a)
        return out

    def _reach(self, s):
        y = z = 0.0
        for a, l in zip(self._shape(s), self.length):
            y += math.cos(a) * l
            z += math.sin(a) * l
        return math.hypot(y, z)

    def solve(self, hip, contact, pitch):
        """Joints from the hip to the foot for the tip of the toes at `contact`, the heel lifted by `pitch`."""
        foot = Matrix.Rotation(pitch, 3, "X") @ (self.points[-1] - self.tip) + contact
        dy, dz = foot.y - hip.y, foot.z - hip.z
        far = max(self.reach[0], min(self.reach[-1] * 0.9995, math.hypot(dy, dz)))
        shape = self._shape(float(np.interp(far, self.reach, self.s)))
        y = sum(math.cos(a) * l for a, l in zip(shape, self.length))
        z = sum(math.sin(a) * l for a, l in zip(shape, self.length))
        swing = wrap(math.atan2(dz, dy) - math.atan2(z, y))
        side = (foot.x - hip.x) - (self.points[-1].x - self.points[0].x)
        return self._place(hip, [a + swing for a in shape], -math.atan2(side, far))

    def lay(self, hip, angles, lean):
        """Joints from given directions (degrees in the side view: 0 back, -90 down, 180 ahead)."""
        return self._place(hip, [math.radians(a) for a in angles[:len(self.bones)]], math.radians(lean))

    def _place(self, hip, angles, lean):
        roll = Matrix.Rotation(lean, 3, "Y") if abs(lean) > 1e-6 else Matrix.Identity(3)
        places, turns = [], []
        p = hip.copy()
        for i, (a, l) in enumerate(zip(angles, self.length)):
            places.append(p.copy())
            turns.append(roll @ Matrix.Rotation(wrap(a - self.angle[i]), 3, "X"))
            seg = self.points[i + 1] - self.points[i]
            p = p + roll @ Vector((seg.x, math.cos(a) * l, math.sin(a) * l))
        places.append(p)
        return places, turns


class Frame:
    def __init__(self):
        self.shift = Vector((0, 0, 0))
        self.turn = (0.0, 0.0, 0.0)           # pitch (+ nose down), yaw (+ to its left), roll of the whole body about the hips
        self.bend = {}                        # bone -> (pitch, yaw, roll), on top of its parent's
        self.feet = {}                        # leg -> (back, up, heel's lift, out)
        self.slide = {}                       # bone -> metres it is drawn out of its parent (a neck stretches)
        self.lie = {}                         # leg -> (directions of its parts in degrees, the toes' too, lean): instead of `feet`

    def add(self, bones, pitch=0.0, yaw=0.0, roll=0.0):
        for b in bones:
            p = self.bend.get(b, (0, 0, 0))
            self.bend[b] = (p[0] + pitch / len(bones), p[1] + yaw / len(bones), p[2] + roll / len(bones))


class Rig:
    def __init__(self, arm, root, legs, tails):
        self.arm, self.root = arm, root
        self.tail = [f"tail{i + 1}" for i in range(tails)]
        self.order, self.parent = [], {}

        def walk(b):
            self.order.append(b.name)
            self.parent[b.name] = b.parent.name if b.parent else None
            for c in b.children:
                walk(c)
        for b in arm.data.bones:
            if b.parent is None:
                walk(b)
        self.rest = {b.name: b.matrix_local.copy() for b in arm.data.bones}
        self.local = {b: (self.rest[self.parent[b]].inverted() @ self.rest[b]) if self.parent[b] else self.rest[b].copy() for b in self.order}
        self.legs = {k: Leg(self, *v) for k, v in legs.items()}
        self.of_leg = {}
        for k, leg in self.legs.items():
            for i, b in enumerate(leg.bones + [leg.toe]):
                self.of_leg[b] = (k, i)
        self.speeds = {}
        self.slides = ()                      # the bones that any clip draws out: keyed in all of them

    def stand(self, hind, fore, sole=0.0, fore_sole=None):
        """Where the feet stand under the body (y), and how far the toes' tip is above the sole."""
        for k, leg in self.legs.items():
            leg.home.y = hind if k.startswith("hind") else fore
            leg.home.z = sole if k.startswith("hind") or fore_sole is None else fore_sole

    def pose(self, fr):
        out, solved = {}, {}
        for b in self.order:
            up = self.parent[b]
            m = out[up] @ self.local[b] if up else self.rest[b].copy()
            k, i = self.of_leg.get(b, (None, 0))
            if k and (k in fr.feet or k in fr.lie):
                leg = self.legs[k]
                if k in fr.lie:
                    angles, lean = fr.lie[k]
                    if i == 0:
                        solved[k] = leg.lay(m.translation, angles, lean)
                    places, turns = solved[k]
                    if i < len(turns):
                        t = turns[i]
                    else:
                        d = leg.tip - leg.points[-1]
                        t = Matrix.Rotation(math.radians(lean), 3, "Y") @ Matrix.Rotation(wrap(math.radians(angles[-1]) - math.atan2(d.z, d.y)), 3, "X")
                else:
                    back, high, pitch, aside = fr.feet[k]
                    if i == 0:
                        solved[k] = leg.solve(m.translation, leg.home + Vector((aside, back, high)), pitch)
                    places, turns = solved[k]
                    t = turns[i] if i < len(turns) else Matrix.Rotation(pitch, 3, "X")
                m = Matrix.Translation(places[i]) @ (t @ self.rest[b].to_3x3()).to_4x4()
            else:
                extra = fr.bend.get(b)
                if b in fr.slide:
                    m = Matrix.Translation((out[up].to_3x3() @ Vector((0, 1, 0))) * fr.slide[b]) @ m
                if b == self.root:
                    extra = fr.turn
                    m = Matrix.Translation(fr.shift) @ m
                if extra:
                    at = m.translation.copy()
                    r = Matrix.Rotation(extra[1], 4, "Z") @ Matrix.Rotation(extra[0], 4, "X") @ Matrix.Rotation(extra[2], 4, "Y")
                    m = Matrix.Translation(at) @ r @ Matrix.Translation(-at) @ m
            out[b] = m
        return out

    def where(self, pose, bone, point):
        """Where a point that belongs to `bone` at rest is in this pose."""
        return pose[bone] @ self.rest[bone].inverted() @ Vector(point)

    def reach(self, fr, bones, bone, point, height, most=3.4):
        """Bend the neck (`bones`) down until `point` of `bone` is at `height`. Returns the bend."""
        low, high = 0.0, most
        for _ in range(22):
            mid = (low + high) / 2
            t = Frame()
            t.shift, t.turn, t.feet, t.lie, t.slide, t.bend = fr.shift, fr.turn, fr.feet, fr.lie, fr.slide, dict(fr.bend)
            t.add(bones, pitch=mid)
            if self.where(self.pose(t), bone, point).z > height:
                low = mid
            else:
                high = mid
        fr.add(bones, pitch=(low + high) / 2)
        return (low + high) / 2

    def clip(self, name, seconds, make, loop=True, speed=0.0):
        """Key an action from make(t), t from 0 to 1. It ends where it began if it is a loop."""
        n = max(2, round(seconds * FPS))
        action = bpy.data.actions.new(name)
        self.arm.animation_data_create()
        self.arm.animation_data.action = action
        bones = self.arm.pose.bones
        last = {}
        for f in range(n + 1):
            pose = self.pose(make((f % n) / n if loop else f / n))
            for b in self.order:
                up = self.parent[b]
                own = (pose[up] @ self.local[b]).inverted() @ pose[b] if up else self.rest[b].inverted() @ pose[b]
                q = own.to_quaternion()
                if b in last and last[b].dot(q) < 0:
                    q.negate()
                last[b] = q
                pb = bones[b]
                pb.rotation_mode = "QUATERNION"
                pb.rotation_quaternion = q
                pb.keyframe_insert("rotation_quaternion", frame=f)
                if b == self.root or b in self.slides:
                    pb.location = own.translation
                    pb.keyframe_insert("location", frame=f)
        track = self.arm.animation_data.nla_tracks.new()
        track.name = name
        track.strips.new(name, 0, action)
        self.arm.animation_data.action = None
        for pb in bones:
            pb.rotation_quaternion = (1, 0, 0, 0)
            pb.location = (0, 0, 0)
        self.speeds[name] = round(speed, 3)
        return action


def step(phase, duty, stride, lift, off=0.35, fold=0.7, early=0.8):
    """One foot's (back, up, heel's lift, out) at `phase` 0..1 of its own cycle: on the ground for `duty` of it."""
    phase %= 1.0
    if phase < duty:
        t = phase / duty
        return (-stride / 2 + stride * t, 0.0, off * smooth((t - 0.70) / 0.30), 0.0)
    u = (phase - duty) / (1 - duty)
    back = stride / 2 - stride * (smooth(u) * 0.75 + u * 0.25)
    high = lift * math.sin(math.pi * u ** early)
    pitch = off * (1 - smooth(u * 2.6)) + fold * math.sin(math.pi * min(1.0, u * 1.12)) ** 1.5
    return (back, high, pitch, 0.0)
