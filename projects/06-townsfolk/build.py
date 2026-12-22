"""Build the townspeople and their motion from the Rocketbox sources.

    projects/06-townsfolk/fetch.sh
    blender -b --python projects/06-townsfolk/build.py                # everything
    blender -b --python projects/06-townsfolk/build.py -- ruth hank   # these people
    blender -b --python projects/06-townsfolk/build.py -- clips       # the motion only

Writes game/assets/people/<name>.glb (mesh and skeleton, no images),
motion_f.glb and motion_m.glb (one clip per action, turning bones only) and
motion.json (how fast each walk covers the ground).

The skeletons share bone names, axes and lengths, so a clip is copied as the
turn of each bone against its parent and fits every person of that sex.
"""

import json
import os
import sys
from pathlib import Path

import bmesh
import bpy
from mathutils import Matrix, Quaternion, Vector

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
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
        m.name = m.name.split("_", 1)[1]          # m004_head -> head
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


def copy_clip(arm, name, clip):
    """Key `arm` with a source clip. Returns (seconds, metres walked, action)."""
    path = next((SOURCE / "Animations").glob(f"*/{clip}.max.fbx"))
    before = set(bpy.data.objects), set(bpy.data.actions)
    bpy.ops.import_scene.fbx(filepath=str(path))
    new = [o for o in bpy.data.objects if o not in before[0]]
    src = next(o for o in new if o.type == "ARMATURE")
    first, last = (int(round(f)) for f in src.animation_data.action.frame_range)
    last = min(last, first + int(LIMIT * FPS))
    scene = bpy.context.scene

    bones = [b for b in arm.data.bones if b.name in src.data.bones and not _face(b)]
    samples, at = [], []
    for frame in range(first, last + 1):
        scene.frame_set(frame)
        at.append(rig_world(src, PELVIS).translation.copy())
        samples.append({b.name: turn(rig_world(src, b.name)) for b in bones})
    travel = at[-1] - at[0]
    travel.z = 0.0
    seconds = (last - first) / FPS
    walk = travel.length if travel.length > 0.3 else 0.0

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
        spot = at[i] - (travel * (i / max(len(samples) - 1, 1)) if walk else Vector())
        spot -= Vector((at[0].x, at[0].y, 0.0))
        pb = arm.pose.bones[PELVIS]
        pb.location = pelvis.matrix_local.to_3x3().inverted() @ (spot - pelvis.head_local)
        pb.keyframe_insert("location", frame=i)
    for o in new:
        bpy.data.objects.remove(o)
    for a in [a for a in bpy.data.actions if a not in before[1] and a is not action]:
        bpy.data.actions.remove(a)
    track = arm.animation_data.nla_tracks.new()
    track.name = name
    track.strips.new(name, 0, action)
    arm.animation_data.action = None
    print(f"  {name:10} {clip:28} {seconds:5.2f} s  walk {walk / seconds if walk else 0:.2f} m/s")
    return seconds, walk / seconds if walk else 0.0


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


def build_clips(sex):
    empty()
    speeds = {}
    with bpy.context.temp_override(window=bpy.context.window_manager.windows[0]):
        arm, mesh = person("ruth" if sex == "f" else "walter")
        bpy.data.objects.remove(mesh)
        for name, clip in CAST["clips"][sex].items():
            seconds, speed = copy_clip(arm, name, clip)
            if speed:
                speeds[name] = round(speed, 3)
        speeds["pelvis"] = round(arm.data.bones[PELVIS].head_local.z, 4)
        export(OUT / f"motion_{sex}.glb", export_animations=True, export_animation_mode="NLA_TRACKS",
               export_force_sampling=True, export_frame_step=STEP, export_optimize_animation_size=False)
    return speeds


def main():
    names = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    OUT.mkdir(parents=True, exist_ok=True)
    for key in CAST["people"]:
        if not names or key in names:
            build_person(key)
    if not names or "clips" in names:
        (OUT / "motion.json").write_text(json.dumps({s: build_clips(s) for s in "fm"}, indent=1) + "\n")


if __name__ == "__main__":
    main()
