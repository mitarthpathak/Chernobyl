"""Build the townspeople and their motion from the Rocketbox sources.

    projects/06-townsfolk/fetch.sh
    blender -b --python projects/06-townsfolk/build.py                # everything
    blender -b --python projects/06-townsfolk/build.py -- ruth hank   # these people
    blender -b --python projects/06-townsfolk/build.py -- clips       # the motion only (clips_f, clips_m: one half of it)

Writes game/assets/people/<name>.glb (mesh and skeleton, no images),
motion_f.glb and motion_m.glb (one clip per action, turning bones only),
motion.json (how fast each walk covers the ground, how a turn on the spot goes
round, how far back somebody moves who sits down) and grips.json (how a cup, an
umbrella or a rake sits in the hand).

The skeletons share bone names, axes and lengths, so a clip is copied as the
turn of each bone against its parent and fits every person of that sex. What
nobody was filmed doing (raking, reading a paper) is made from a filmed clip by
gestures.py.
"""

import json
import math
import os
import struct
import sys
from pathlib import Path

import bmesh
import bpy
from mathutils import Matrix, Quaternion, Vector

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
sys.path.insert(0, str(HERE))
import gestures                                     # noqa: E402

SOURCE = Path(os.environ.get("ROCKETBOX", ROOT / "assets/cache/rocketbox")) / "Assets"
OUT = ROOT / "game/assets/people"
CAST = json.loads((HERE / "cast.json").read_text())
FPS = 30
STEP = 2                # keep every second frame: 15 a second, turned smoothly between
PELVIS = "Bip01 Pelvis"
LIMIT = 14.0            # seconds of a long clip that are kept


def empty():
    bpy.ops.wm.read_homefile(use_empty=True)
    bpy.context.scene.render.fps = FPS


def person(key):
    """Import one avatar in metres, feet on the ground, facing -Y."""
    folder = SOURCE / "Avatars" / CAST["people"][key]["avatar"]
    bpy.ops.import_scene.fbx(filepath=str(folder / "Export" / f"{folder.name}.fbx"))
    arm = next(o for o in bpy.data.objects if o.type == "ARMATURE")
    mesh = max((o for o in bpy.data.objects if o.type == "MESH"), key=lambda o: len(o.data.polygons))
    for o in list(bpy.data.objects):
        if o not in (arm, mesh):
            bpy.data.objects.remove(o)
    world = mesh.matrix_world.copy()
    mesh.parent = None
    mesh.matrix_world = world
    arm.animation_data_clear()
    for o in (arm, mesh):
        bpy.ops.object.select_all(action="DESELECT")
        o.select_set(True)
        bpy.context.view_layer.objects.active = o
        bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    mesh.parent = arm
    arm.name = arm.data.name = "Rig"
    mesh.name = mesh.data.name = "body"
    for m in mesh.data.materials:
        m.name = m.name.rsplit("_", 1)[1]         # m004_head -> head
        m.node_tree.nodes.clear()
    return arm, mesh


def smooth_head(mesh):
    """Round off the head, which players look at from a metre away.

    The source heads are cut for a crowd: the skull and the jaw show corners
    against the sky. Every edge of the head gets one more point, set on the arc
    that the normals at its ends describe (a PN triangle). The artist's own
    points stay where they are, so the likeness does too.
    """
    slots = [m.name for m in mesh.data.materials]
    corners = [n.vector.copy() for n in mesh.data.corner_normals]
    bm = bmesh.new()
    bm.from_mesh(mesh.data)
    # the artist's own normals ride along on the corners and are blended with them
    given = bm.loops.layers.float_vector.new("given")
    i = 0
    for f in bm.faces:
        for l in f.loops:
            l[given] = corners[i]
            i += 1
    faces = [f for f in bm.faces if slots[f.material_index] == "head"]
    before = len(bm.faces)
    edges = {e for f in faces for e in f.edges}
    inner = [e for e in edges if len(e.link_faces) == 2 and all(slots[f.material_index] == "head" for f in e.link_faces)]
    bm.normal_update()
    # where the new middle points go: on the arc the two end normals describe (a PN curve)
    normals = {v: sum((l[given] for l in v.link_loops), Vector()).normalized() for v in bm.verts}
    middles = []
    for e in inner:
        a, b = e.verts
        chord = b.co - a.co
        push = Vector()
        if normals[a].dot(normals[b]) > 0.2:            # not across the edge of a lip or a lid
            push = (normals[b] * chord.dot(normals[b]) - normals[a] * chord.dot(normals[a])) / 8.0
            if push.length > chord.length * 0.12:
                push *= chord.length * 0.12 / push.length
        middles.append(((a.co + b.co) / 2, push))
    bmesh.ops.subdivide_edges(bm, edges=inner, cuts=1, use_grid_fill=True)
    tree = {tuple(round(c, 6) for c in at): push for at, push in middles}
    for v in bm.verts:
        push = tree.get(tuple(round(c, 6) for c in v.co))
        if push:
            v.co += push
    bmesh.ops.triangulate(bm, faces=[f for f in bm.faces if len(f.verts) > 3])
    # hair cards cross each other: lit by their own normals half of them turn black.
    # They take the normal of the head they lie on, and shade as one head of hair
    skull = Vector((0.0, 0.0, max(v.co.z for v in bm.verts) - 0.14))
    skull.y = sum(v.co.y for f in faces if f.is_valid for v in f.verts if v.co.z > skull.z) / max(1, sum(
        1 for f in faces if f.is_valid for v in f.verts if v.co.z > skull.z))
    normal = [((l.vert.co - skull) if slots[f.material_index] == "opacity" else l[given]).normalized() for f in bm.faces for l in f.loops]
    bm.loops.layers.float_vector.remove(given)
    bm.to_mesh(mesh.data)
    mesh.data.normals_split_custom_set(normal)
    print(f"  head rounded: {before} to {len(bm.faces)} faces")
    bm.free()


def rig_world(ob, name):
    return ob.matrix_world @ ob.pose.bones[name].matrix


def turn(m):
    return m.to_quaternion().normalized()


def straighten(samples, at, rest):
    """Take the turn out of a clip that turns on the spot: the game turns the whole
    person instead. Returns the turn so far, in degrees, for every key it keeps."""
    ahead = [(s[PELVIS] @ rest[PELVIS].inverted()) @ Vector((0, -1, 0)) for s in samples]
    raw, last = [], None
    for v in ahead:
        a = math.atan2(v.x, -v.y)
        while last is not None and a - last > math.pi:
            a -= math.tau
        while last is not None and a - last < -math.pi:
            a += math.tau
        raw.append(a)
        last = a
    smooth = smoothed(raw)                   # the hips keep their own small sway
    first, last = smooth[0], smooth[-1]
    start = at[0].copy()
    for i, s in enumerate(samples):
        back = Quaternion((0, 0, 1), -(smooth[i] - first) - raw[0])
        for k in s:
            s[k] = back @ s[k]
        off = back @ Vector((at[i].x - start.x, at[i].y - start.y, 0))
        at[i] = Vector((start.x + off.x, start.y + off.y, at[i].z))
    return [round(math.degrees(smooth[i] - first), 1) for i in range(0, len(smooth), STEP)]


def smoothed(values, n=7):
    out = []
    for i in range(len(values)):
        near = [values[min(max(j, 0), len(values) - 1)] for j in range(i - n, i + n + 1)]
        out.append(sum(near) / len(near))
    return out


def film(arm, clip):
    """Read a source clip: how every bone is turned in the world and where the hips are, frame by frame."""
    path = next((SOURCE / "Animations").glob(f"*/{clip}.max.fbx"))
    before = set(bpy.data.objects), set(bpy.data.actions)
    bpy.ops.import_scene.fbx(filepath=str(path))
    new = [o for o in bpy.data.objects if o not in before[0]]
    src = next(o for o in new if o.type == "ARMATURE")
    first, last = (int(round(f)) for f in src.animation_data.action.frame_range)
    last = min(last, first + int(LIMIT * FPS))
    bones = [b for b in arm.data.bones if b.name in src.data.bones and not _face(b)]
    samples, at = [], []
    for frame in range(first, last + 1):
        bpy.context.scene.frame_set(frame)
        at.append(rig_world(src, PELVIS).translation.copy())
        samples.append({b.name: turn(rig_world(src, b.name)) for b in bones})
    for o in new:
        bpy.data.objects.remove(o)
    for a in [a for a in bpy.data.actions if a not in before[1]]:
        bpy.data.actions.remove(a)
    return samples, at


def keep(arm, name, samples, at, travel):
    """Key `arm` with these turns and store them as a clip of that name."""
    bones = [b for b in arm.data.bones if b.name in samples[0]]
    action = bpy.data.actions.new(name)
    arm.animation_data_create()
    arm.animation_data.action = action
    rest = {b.name: turn(b.matrix_local) for b in bones}
    pelvis = arm.data.bones[PELVIS]
    last_q = {}
    for i, turns in enumerate(samples):
        for b in bones:
            above = b.parent
            if above is None or above.name not in turns:
                local = rest[b.name].inverted() @ turns[b.name]
            else:
                local = (rest[above.name].inverted() @ rest[b.name]).inverted() @ (turns[above.name].inverted() @ turns[b.name])
            if b.name in last_q and last_q[b.name].dot(local) < 0:
                local.negate()
            last_q[b.name] = local
            pb = arm.pose.bones[b.name]
            pb.rotation_mode = "QUATERNION"
            pb.rotation_quaternion = local
            pb.keyframe_insert("rotation_quaternion", frame=i)
        # stay on the spot: take out the steady part of the walk, keep the sway
        spot = at[i] - travel * (i / max(len(samples) - 1, 1))
        spot -= Vector((at[0].x, at[0].y, 0.0))
        pb = arm.pose.bones[PELVIS]
        pb.location = pelvis.matrix_local.to_3x3().inverted() @ (spot - pelvis.head_local)
        pb.keyframe_insert("location", frame=i)
    track = arm.animation_data.nla_tracks.new()
    track.name = name
    track.strips.new(name, 0, action)
    arm.animation_data.action = None


def copy_clip(arm, name, clip):
    """A filmed clip. Returns (seconds, metres walked in one, what the game has to do to the whole person key by key)."""
    samples, at = film(arm, clip)
    seconds = (len(samples) - 1) / FPS
    travel = at[-1] - at[0]
    travel.z = 0.0
    whole = None
    if name.startswith(("turn_", "about_")):
        whole = straighten(samples, at, {b.name: turn(b.matrix_local) for b in arm.data.bones if b.name in samples[0]})
        travel = Vector()
    elif name in ("sit_down", "sit_up"):               # the game slides the person back onto the seat
        way = smoothed([p.y - at[0].y for p in at])
        way = [w - way[0] for w in way]
        aside = smoothed([p.x - at[0].x for p in at])
        at = [Vector((p.x - x + aside[0], p.y - w, p.z)) for p, w, x in zip(at, way, aside)]
        whole = [round(way[i], 3) for i in range(0, len(way), STEP)]
        travel = Vector()
    elif travel.length < 0.3:
        travel = Vector()
    keep(arm, name, samples, at, travel)
    walk = travel.length / seconds
    low = min(p.z for p in at)
    print(f"  {name:10} {clip:28} {seconds:5.2f} s  walk {walk:.2f} m/s  hips down to {low:.2f}" + (f"  whole {whole[0]}..{whole[-1]}" if whole else ""))
    return seconds, walk, whole


# what each made clip starts from, and how many beats of the work go into it
BASE = {"rake": ("idle", 5), "sweep": ("idle", 6), "warm": ("idle_b", 1), "carry": ("idle", 1), "tray": ("idle", 1), "torch": ("idle", 1), "hands_up": ("nervous", 1),
        "pockets": ("idle_b", 1), "smoke": ("idle_c", 1), "read": ("sit", 1), "bag": ("idle", 1)}


def made_clip(arm, body, name, clip, beats):
    """A clip nobody was filmed for. Returns (seconds, how the things in it sit in the hand)."""
    samples, at = film(arm, clip)
    n = len(samples) - 1
    if beats > 1:                                      # a whole number of strokes, each about as long as it takes
        want = int(beats * gestures.BEAT[name] * FPS)
        turns = [samples[_there_and_back(i, n)] for i in range(want + 1)]
        at = [at[_there_and_back(i, n)] for i in range(want + 1)]
        samples = [{k: q.copy() for k, q in t.items()} for t in turns]
        n = want
    held, hips = {}, []
    for i, q in enumerate(samples):
        spot = at[i] - Vector((at[0].x, at[0].y, 0))
        spot, things = gestures.MADE[name](body, q, spot, i / FPS, n / FPS)
        hips.append(spot)
        if i == 0:
            joints = body.joints(q, spot)
            for thing, (side, place) in things.items():
                held[thing] = (side, in_hand(q, joints, side, place))
    start = hips[0].copy()
    keep(arm, name, samples, [Vector((start.x * 0 + h.x, h.y, h.z)) for h in hips], Vector())
    print(f"  {name:10} from {clip:23} {n / FPS:5.2f} s  holds {', '.join(held) or 'nothing'}")
    return n / FPS, held


def _there_and_back(i, n):
    """Run a clip forwards and backwards, so that any length of it goes round without a jump."""
    k = i % (2 * n)
    return k if k <= n else 2 * n - k


def in_hand(q, joints, side, place):
    """Where a thing sits against the bone of the hand, in the axes of the game (y up)."""
    hand = gestures.bone(side, "Hand")
    m = Matrix.Translation(joints[hand]) @ q[hand].to_matrix().to_4x4()
    m = m.inverted() @ place @ Matrix.Rotation(math.pi / 2, 4, "X")          # undoes (x, y, z) -> (x, z, -y)
    return [round(m[r][c], 5) for c in range(4) for r in range(3)]            # x, y, z axes and the origin


def learn(arm, clips):
    """The skeleton, and how a filmed hand closes round a stick and round a cup."""
    body = gestures.Body(arm)
    for name, side, clip in (("fist", "L", "umbrella"), ("cup", "R", "drink")):
        samples = film(arm, clips[clip])[0]
        body.learn(name, side, samples[len(samples) // 2])
    return body


def filmed_grips(arm, body, clips):
    """The things in the hands of people who were filmed holding one."""
    out = {}
    for name in ("drink", "umbrella", "phone", "clipboard", "picture"):
        samples, at = film(arm, clips[name])
        best, near = len(samples) // 2, 9.0
        if name in ("phone", "picture"):               # the moment it is nearest to the face
            for i in range(0, len(samples), 3):
                j = body.joints(samples[i], at[i])
                d = (j[gestures.bone("R", "Hand")] - j["Bip01 Head"]).length
                if d < near:
                    best, near = i, d
        joints = body.joints(samples[best], at[best])
        for thing, (side, place) in gestures.filmed(body, name, samples[best], at[best]).items():
            out[thing] = (side, in_hand(samples[best], joints, side, place))
    return out


def _face(bone):
    return bone.parent is not None and bone.parent.name == "Bip01 Head"


def export(path, **more):
    bpy.ops.export_scene.gltf(filepath=str(path), export_format="GLB", export_yup=True, export_apply=False,
                              export_materials="EXPORT", export_image_format="NONE", export_skins=True,
                              export_tangents=False, export_morph=False, **more)
    print("wrote", path.relative_to(ROOT), path.stat().st_size // 1024, "KB")


def build_person(key):
    empty()
    with bpy.context.temp_override(window=bpy.context.window_manager.windows[0]):
        arm, mesh = person(key)
        print(key, len(mesh.data.polygons), "tris", [m.name for m in mesh.data.materials],
              f"{mesh.dimensions.z:.2f} m, pelvis {arm.data.bones[PELVIS].head_local.z:.3f}")
        smooth_head(mesh)
        export(OUT / f"{key}.glb", export_animations=False)


def light(path):
    """Drop what the game does not read from a motion file: every track but the turns and the way of the hips."""
    data = path.read_bytes()
    n = struct.unpack("<I", data[12:16])[0]
    g = json.loads(data[20:20 + n])
    blob = data[28 + n:]
    pelvis = next(i for i, x in enumerate(g["nodes"]) if x.get("name") == PELVIS)
    parts, views, accessors, seen = [], [], [], {}

    def carry(i):
        if i not in seen:
            a = dict(g["accessors"][i])
            v = g["bufferViews"][a["bufferView"]]
            start = v.get("byteOffset", 0)
            views.append({"buffer": 0, "byteOffset": sum(map(len, parts)), "byteLength": v["byteLength"]})
            parts.append(blob[start:start + v["byteLength"]] + b"\0" * (-v["byteLength"] % 4))
            a["bufferView"] = len(views) - 1
            accessors.append(a)
            seen[i] = len(accessors) - 1
        return seen[i]

    for clip in g["animations"]:
        channels, samplers = [], []
        for c in clip["channels"]:
            t = c["target"]
            if t["path"] == "rotation" or (t["path"] == "translation" and t["node"] == pelvis):
                old = clip["samplers"][c["sampler"]]
                samplers.append({**old, "input": carry(old["input"]), "output": carry(old["output"])})
                channels.append({"sampler": len(samplers) - 1, "target": t})
        clip["channels"], clip["samplers"] = channels, samplers
    for skin in g.get("skins", []):
        if "inverseBindMatrices" in skin:
            skin["inverseBindMatrices"] = carry(skin["inverseBindMatrices"])
    blob = b"".join(parts)
    g["bufferViews"], g["accessors"], g["buffers"] = views, accessors, [{"byteLength": len(blob)}]
    text = json.dumps(g, separators=(",", ":")).encode()
    text += b" " * (-len(text) % 4)
    path.write_bytes(struct.pack("<4sII", b"glTF", 2, 28 + len(text) + len(blob)) + struct.pack("<I4s", len(text), b"JSON") + text
                     + struct.pack("<I4s", len(blob), b"BIN\0") + blob)
    print("  trimmed to", path.stat().st_size // 1024, "KB")


def build_clips(sex):
    empty()
    speeds, grips = {}, {}
    with bpy.context.temp_override(window=bpy.context.window_manager.windows[0]):
        arm, mesh = person("ruth" if sex == "f" else "walter")
        bpy.data.objects.remove(mesh)
        clips = CAST["clips"][sex]
        body = learn(arm, clips)
        for name, clip in clips.items():
            seconds, speed, whole = copy_clip(arm, name, clip)
            if speed:
                speeds[name] = round(speed, 3)
            if whole:
                speeds[name] = whole
        for name, (base, beats) in BASE.items():
            grips.update(made_clip(arm, body, name, clips[base], beats)[1])
        grips.update(filmed_grips(arm, body, clips))
        speeds["pelvis"] = round(arm.data.bones[PELVIS].head_local.z, 4)
        export(OUT / f"motion_{sex}.glb", export_animations=True, export_animation_mode="NLA_TRACKS",
               export_force_sampling=True, export_frame_step=STEP, export_optimize_animation_size=False)
        light(OUT / f"motion_{sex}.glb")
    return speeds, {thing: {"hand": side, "at": at} for thing, (side, at) in grips.items()}


def main():
    names = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    OUT.mkdir(parents=True, exist_ok=True)
    for key in CAST["people"]:
        if not names or key in names:
            build_person(key)
    for sex in "fm":
        if not names or "clips" in names or f"clips_{sex}" in names:
            for file, new in zip(("motion.json", "grips.json"), build_clips(sex)):
                both = json.loads((OUT / file).read_text()) if (OUT / file).exists() else {}
                both[sex] = new
                line = lambda d: "{\n" + ",\n".join(f'  "{k}": {json.dumps(v)}' for k, v in d.items()) + "\n }"
                (OUT / file).write_text("{\n" + ",\n".join(f' "{x}": {line(both[x])}' for x in "fm" if x in both) + "\n}\n")


if __name__ == "__main__":
    main()
