"""Pack an editable, fully shaded T pose after the game GLB has been written."""
import bpy
from mathutils import Vector

from worker_mesh import linear

# Shared with CharacterLook. Use the same normal strength and linear
# roughness channel in the packed Blender scene as in the game.
FABRIC = {
    "canvas": ("duck", .74),
    "denim": ("selvedge", .8),
    "rib": ("fisherman", .85),
    "flannel": ("buffalo", .47),
    "hide": ("buckskin", .88),
    "hardware": ("enamel", .28),
}
DETAIL = {
    "skin": ("skin_face.png", "skin_nor.jpg", "skin_rough.jpg"),
    "eyes": ("workwear/hazel.png", "", ""),
    "lashes": ("character_2.png", "", ""),
    "hair": ("character_4.png", "hair_nor.jpg", ""),
    "boots": ("character_7.png", "boots_nor.jpg", "boots_rough.jpg"),
}


def material_setup(mat, base):
    tree = mat.node_tree
    name = mat.name
    pbr = tree.nodes.get("Principled BSDF")
    link = tree.links.new

    def node(kind, x, y):
        n = tree.nodes.new("ShaderNode" + kind)
        n.location = (x, y)
        return n

    def texture(path, y, data=False):
        img = bpy.data.images.load(str(base / path), check_existing=True)
        if data:
            img.colorspace_settings.name = "Non-Color"
        layer = node("TexImage", -1010, y)
        layer.image = img
        return layer

    strength = {"skin": .50, "hair": .45, "boots": .7}.get(name, 1.)
    if name in FABRIC:
        key, strength = FABRIC[name]
        source = base.parent / "finishes" / key
        colour, normal, rough = source.with_suffix(".png"), str(source) + "_n.png", ""
    else:
        colour, normal, rough = DETAIL[name]
    texture_node = texture(colour, 170)
    dye = node("VertexColor", -685, 350)
    dye.layer_name = "Dye"
    multiply = node("MixRGB", -409, 205)
    multiply.blend_type = "MULTIPLY"
    multiply.inputs[0].default_value = 1.
    link(dye.outputs["Color"], multiply.inputs[1])
    link(texture_node.outputs["Color"], multiply.inputs[2])
    colour_socket = multiply.outputs["Color"]
    if name in ("skin", "eyes"):
        # The same sRGB white point and dielectric reflectance as CharacterLook.
        tint = node("MixRGB", -158, 305)
        tint.blend_type = "MULTIPLY"
        tint.inputs[0].default_value = 1.
        tint.inputs[2].default_value = [linear(c) for c in (225, 229, 236)] + [1.]
        link(colour_socket, tint.inputs[1])
        colour_socket = tint.outputs["Color"]
        pbr.inputs["IOR"].default_value = 1.40 if name == "skin" else 1.44
    link(colour_socket, pbr.inputs["Base Color"])
    if name in FABRIC:
        orm = texture(str(source) + "_orm.png", -115, True)
        channels = node("SeparateColor", -698, -115)
        link(orm.outputs["Color"], channels.inputs["Color"])
        link(channels.outputs["Green"], pbr.inputs["Roughness"])
    if name in ("hair", "lashes"):
        link(texture_node.outputs["Alpha"], pbr.inputs["Alpha"])
    if name == "eyes":
        pbr.inputs["Roughness"].default_value = .08
        pbr.inputs["Coat Weight"].default_value = .65
        pbr.inputs["Coat Roughness"].default_value = .03
    if name == "hardware":
        pbr.inputs["Metallic"].default_value = .77
    if rough:
        roughness = texture(rough, -115, True).outputs["Color"]
        if name == "skin":
            scale = node("Math", -486, -90)
            scale.operation = "MULTIPLY"
            scale.inputs[1].default_value = .97
            link(roughness, scale.inputs[0])
            roughness = scale.outputs[0]
        link(roughness, pbr.inputs["Roughness"])
    if normal:
        relief = node("NormalMap", -490, -450)
        relief.inputs["Strength"].default_value = strength
        link(texture(normal, -428, True).outputs["Color"], relief.inputs["Color"])
        link(relief.outputs["Normal"], pbr.inputs["Normal"])


def pack(arm, actors, base, path):
    for obj in actors:
        # Blender's material preview multiplies linear RGB. The game copy
        # already has its display-encoded vertex colours for both drivers.
        dye = obj.data.color_attributes["Dye"].data
        values = [0.] * (4 * len(dye))
        dye.foreach_get("color", values)
        dye.foreach_set("color", [linear(x * 255) if i % 4 < 3 else x
                                  for i, x in enumerate(values)])
    for mat in actors[0].data.materials:
        material_setup(mat, base)

    scene = bpy.context.scene
    scene.world = bpy.data.worlds.new("Skylight")
    scene.world.color = (.19, .21, .24)
    scene.render.engine = "CYCLES"
    scene.cycles.samples = 40
    scene.cycles.use_denoising = True
    scene.render.resolution_x, scene.render.resolution_y = 1400, 1400
    scene.render.resolution_percentage = 100
    target = Vector((0., 0., .96))

    def aim(name, data, position):
        obj = bpy.data.objects.new(name, data)
        scene.collection.objects.link(obj)
        obj.location = position
        obj.rotation_euler = (target - obj.location).to_track_quat("-Z", "Y").to_euler()
        obj.hide_set(True)
        return obj

    lens = bpy.data.cameras.new("Studio")
    lens.lens = 65
    scene.camera = aim("Studio", lens, (1.4, -3.91, 1.54))
    for name, where, energy, colour in [
        ("Window", (-2.1, -2.4, 3.7), 240, (1., .91, .79)),
        ("Fill", (2.5, -1.1, 2.1), 94, (.71, .85, 1.)),
        ("Rim", (1.2, 1.5, 3.), 189, (1., .88, .76)),
    ]:
        light = bpy.data.lights.new(name, "AREA")
        light.energy = energy
        light.color = colour
        light.size = 2.2
        aim(name, light, where)
    arm.data.display_type = "STICK"
    arm.show_in_front = False
    bpy.ops.object.select_all(action="DESELECT")
    actors[0].select_set(True)
    bpy.context.view_layer.objects.active = actors[0]
    for screen in bpy.data.screens:
        for area in screen.areas:
            if area.type == "VIEW_3D":
                view = area.spaces.active
                view.region_3d.view_location = target
                view.region_3d.view_distance = 2.72
                view.region_3d.view_rotation = (target - scene.camera.location).to_track_quat("-Z", "Y")
                view.overlay.show_floor = False
                view.shading.color_type = "VERTEX"
    bpy.ops.file.pack_all()
    bpy.context.preferences.filepaths.save_version = 0
    bpy.ops.wm.save_as_mainfile(filepath=str(path), compress=True, relative_remap=True)
