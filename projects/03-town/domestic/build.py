"""Build the shared residence furniture with Blender 5.2.

    blender -b --factory-startup --python-exit-code 1 -P projects/03-town/domestic/build.py

Meshes are placed on a gallery grid for inspection. The game uses the local
mesh origins. All dimensions are in metres. No add-on or download is required.
"""
from __future__ import annotations

import sys
from pathlib import Path
from math import cos, sin, tau

import bmesh
import bpy
from mathutils.bvhtree import BVHTree

HERE = Path(__file__).resolve().parent
TOWN = HERE.parent
TARGET = TOWN.parents[1] / "game/assets/town/furnishings.glb"
sys.path[:0] = [str(HERE), str(TOWN)]

import bedroom
import hall
import housekeeping
import kitchen
import pantry
import plumbing
import parlour
import sundries
import pocket


def pieces():
    return {
        "Settee": parlour.sofa(),
        "Daybed": parlour.sofa(3, True),
        "Armchair": parlour.sofa(1),
        "WallUnit": parlour.wall_unit(),
        "Television": parlour.wall_unit(False),
        "TeaTable": parlour.coffee_table(),
        "IronBed": bedroom.bed(False),
        "DoubleBed": bedroom.bed(),
        "Wardrobe": bedroom.wardrobe(False),
        "MirrorRobe": bedroom.wardrobe(True),
        "Bedside": bedroom.nightstand(),
        "Hob": kitchen.hob(),
        "Cooler": kitchen.fridge(),
        "Basin": kitchen.sink(),
        "Cupboards": kitchen.cupboards(),
        "Table": kitchen.breakfast(),
        "Chair": kitchen.chair(),
        "Tub": plumbing.bath(True),
        "Bath": plumbing.bath(False),
        "Lavatory": plumbing.lavatory(),
        "Washstand": plumbing.vanity(),
        "Towel": plumbing.towel(),
        "Radiator": plumbing.radiator(),
        "Dresser": housekeeping.drawers(),
        "Washer": housekeeping.machine(),
        "Crockery": housekeeping.rack(True),
        "BathShelf": housekeeping.rack(False),
        "EnamelBowl": housekeeping.wash_stool(),
        "Coats": hall.coat_rack(),
        "Radio": hall.radio(),
        "Clock": hall.wall_clock(),
        "Mug": pocket.mug(),
        "Camera": pocket.rangefinder(),
        "AlarmClock": pocket.alarm_clock(),
        "SwitchPlate": pocket.plate(),
        "SwitchRocker": pocket.rocker(),
        "Pot": sundries.flowerpot(),
        "DeskLamp": sundries.lamp(),
        "Shade": sundries.lamp_shade(1),
        "Globe": sundries.lamp_shade(0),
        **{f"Frame{i}": sundries.frame(0.69, 0.47, i) for i in range(4)},
        "TeaStand": pantry.sideboard(True),
        "BreadBin": pantry.sideboard(False),
    }


def occlusion(obj):
    """Local contact and wear baked into Col. Keep UVs usable for shared PBR."""
    mesh = obj.data
    tree = BVHTree.FromPolygons([p.co for p in mesh.vertices], [f.vertices[:] for f in mesh.polygons])
    colours = mesh.color_attributes["Col"].data
    sample = {}
    for loop in mesh.loops:
        normal = mesh.corner_normals[loop.index].vector
        key = loop.vertex_index, tuple(round(v, 2) for v in normal)
        if key not in sample:
            pos = mesh.vertices[loop.vertex_index].co
            right = normal.orthogonal().normalized()
            forward = normal.cross(right)
            shade = 0
            for i in range(8):
                a = i * tau / 8
                ray = (right * cos(a) + forward * sin(a) + normal * (0.38 if i % 2 else 0.86)).normalized()
                hit = tree.ray_cast(pos + normal * 0.003, ray, 0.164)
                if hit[0] is not None:
                    shade += (1. - hit[-1] / 0.164)
            sample[key] = min(1., max(0.35, 1. - 0.092 * shade))
        colour = colours[loop.index].color
        colours[loop.index].color = (*[min(1., c * sample[key]) for c in colour[:3]], 1.)


def build():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    meshes = pieces()
    count = 0
    for i, (tag, model) in enumerate(meshes.items()):
        obj = model.build(tag, "Furnishings", merge=0.00018, sharp_angle=47.)
        obj.location = (3.2 * (i % 6), -3 * (i // 6), 0)
        # Triangulate the caps before glTF asks Blender for tangent space.
        bm = bmesh.new()
        bm.from_mesh(obj.data)
        bmesh.ops.triangulate(bm, faces=[f for f in bm.faces if len(f.verts) > 4])
        bm.to_mesh(obj.data)
        bm.free()
        obj.data.update()
        occlusion(obj)
        obj.data.calc_loop_triangles()
        count += len(obj.data.loop_triangles)
    bpy.context.view_layer.update()
    bpy.ops.export_scene.gltf(
        filepath=str(TARGET), export_format="GLB", export_apply=False, export_lights=False,
        export_cameras=False, export_extras=False, export_yup=True, export_vertex_color="ACTIVE",
        export_all_vertex_colors=False, export_texcoords=True, export_normals=True,
        export_materials="EXPORT", export_tangents=True,
    )
    print(f"FURNITURE {len(meshes)} parts, {count} triangles, {TARGET.stat().st_size} bytes")


if __name__ == "__main__":
    build()
