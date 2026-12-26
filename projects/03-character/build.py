"""Rebuild the rigged worker for Godot from this game's skinned T pose.

Run with the checked-in material images and Blender 5.2 in background mode.
No Mixamo upload or network access is required.
"""
from pathlib import Path
import sys

import bpy

HERE = Path(__file__).resolve().parent
GAME = HERE.parents[1] / "game/assets/character"
sys.path.insert(0, str(HERE))

import outerwear
import civilian
from webbing import sling
from worker_preview import pack
from worker_mesh import Stock, Tailor


def build():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.wm.fbx_import(filepath=str(GAME / "character.fbx"), use_anim=False,
                          use_custom_props=False)
    arm = next(o for o in bpy.context.scene.objects if o.type == "ARMATURE")
    original = next(o for o in bpy.context.scene.objects if o.type == "MESH")
    for bone in arm.data.bones:
        bone.name = bone.name.replace(":", "_")
    stock = Stock(original)
    bpy.data.objects.remove(original, do_unlink=True)
    bpy.data.orphans_purge(do_recursive=True)

    out = Tailor()
    panels = outerwear.coat(out, stock)
    civilian.make(out, stock)
    actor = out.finish(arm)
    strap = sling(arm, panels)
    # Leaving the extra armature object in the GLB changes the hips' local
    # rest basis. FBX clips address these bones by name in local space.
    bpy.ops.export_scene.gltf(
        filepath=str(GAME / "millworker.glb"), export_format="GLB",
        export_yup=True, export_materials="EXPORT", export_animations=False,
        export_vertex_color="ACTIVE", export_all_vertex_colors=False,
        export_tangents=True, export_lights=False, export_cameras=False,
        export_skins=True, export_armature_object_remove=True,
        export_def_bones=False, export_rest_position_armature=True,
        export_influence_nb=4,
    )
    pack(arm, (actor, strap), GAME, HERE / "millworker.blend")


if __name__ == "__main__":
    build()
