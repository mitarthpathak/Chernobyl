"""Look at a car in Cycles before it goes near the game.

    blender -b projects/07-traffic/sedan.blend --python projects/07-traffic/preview.py -- <out folder> [view ...]
"""

import math
import sys

import bpy
from mathutils import Vector

VIEWS = {"helm": ((-0.42, 0.37, 1.28), (0.7, 0.30, 0.98), 20), "front": ((5.2, 3.6, 1.55), (0.25, 0, 0.62), 40), "rear": ((-5.2, 3.7, 1.7), (-0.2, 0, 0.65), 40), "side": ((0.0, 7.2, 1.1), (0, 0, 0.68), 40),
         "lamp": ((3.6, 1.55, 0.95), (2.1, 0.45, 0.62), 40), "window": ((0.9, 2.9, 1.5), (-0.1, 0.2, 0.95), 40), "top": ((3.0, -2.6, 4.2), (0, 0, 0.7), 38)}
args = sys.argv[sys.argv.index("--") + 1:]
if "bus" in bpy.data.filepath.lower():
    VIEWS = {"front": ((8.6, 5.4, 2.1), (0.4, 0, 1.35), 40), "rear": ((-9.0, 5.2, 2.4), (-0.6, 0, 1.4), 40), "side": ((-0.3, -12.5, 1.6), (-0.3, 0, 1.4), 40),
             "aisle": ((2.05, -0.05, 2.35), (-2.5, 0, 1.35), 20), "helm": ((0.95, 0.62, 2.05), (2.3, 0.3, 1.6), 20), "door": ((3.1, -3.6, 1.7), (1.6, -0.6, 1.35), 35)}
scene = bpy.context.scene
scene.render.engine = "CYCLES"
scene.cycles.samples = 24
scene.cycles.use_denoising = True
scene.render.resolution_x, scene.render.resolution_y = 960, 540
world = scene.world = bpy.data.worlds.new("sky")
nodes = world.node_tree.nodes
sky = nodes.new("ShaderNodeTexSky")
sky.sun_elevation, sky.sun_rotation, sky.sun_intensity = math.radians(24), math.radians(130), 0.25
back = next(n for n in nodes if n.type == "BACKGROUND")
back.inputs["Strength"].default_value = 0.12
world.node_tree.links.new(sky.outputs[0], back.inputs[0])
bpy.ops.mesh.primitive_plane_add(size=60)
road = bpy.data.materials.new("road")
bsdf = next(n for n in road.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
bsdf.inputs["Base Color"].default_value = (0.06, 0.06, 0.062, 1)
bsdf.inputs["Roughness"].default_value = 0.75
bpy.context.object.data.materials.append(road)
cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
scene.collection.objects.link(cam)
scene.camera = cam
for ob in bpy.data.objects:                                      # one of the van's trades at a time
    if ob.name in ("opt_bakery", "opt_mill"):
        ob.hide_render = True
for name in args[1:] or VIEWS:
    at, to, lens = VIEWS[name]
    cam.location = at
    cam.rotation_euler = (Vector(to) - Vector(at)).to_track_quat("-Z", "Y").to_euler()
    cam.data.lens = lens
    scene.render.filepath = f"{args[0]}/{bpy.path.display_name_from_filepath(bpy.data.filepath).lower()}_{name}.png"
    bpy.ops.render.render(write_still=True)
