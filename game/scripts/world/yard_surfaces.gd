class_name YardSurfaces
extends RefCounted
## Keep the existing geometry, clump transforms and Blender wear masks. The
## lawn and the raised banks now share the same dry leaves and wet response.

const TEX := "res://assets/town/textures/"
const DATA := SurfacePlates.DIRECTORY
const DRIFT := "res://scripts/world/shaders/leaf_drift.gdshader"
const SPRAY := "res://scripts/world/shaders/meadow.gdshader"

var _seen: Dictionary[int, bool] = {}
var _materials: Dictionary[String, Material] = {}
var _lawns: Array[ShaderMaterial] = []
var _wet: Array[ShaderMaterial] = []


## Select four intact pictures from the 4 x 4 atlas. Both the Blender
## cutouts and the creased roadside meshes have UVs for a 2 x 2 sheet.
static func leaf_cards(m: BaseMaterial3D, offset: Vector2) -> void:
	SurfacePlates.bind_maps(m, "dead_leaves_atlas", 0.47, PhotoTextures.GEN)
	m.uv1_scale = Vector3(0.5, 0.5, 1)
	m.uv1_offset = Vector3(offset.x, offset.y, 0)
	m.vertex_color_use_as_albedo = true
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.backlight_enabled = true
	m.backlight = Color(0.30, 0.22, 0.10)


func track(surface: ShaderMaterial) -> void:
	_lawns.append(surface)
	_wet.append(surface)


func weather(wetness: float, detailed: bool) -> void:
	for surface in _wet:
		surface.set_shader_parameter("wetness", wetness)
	for surface in _lawns:
		surface.set_shader_parameter("detailed", detailed)


func lawn(node: MeshInstance3D) -> void:
	for i in node.mesh.get_surface_count():
		var old := node.mesh.surface_get_material(i)
		var name := old.resource_name if old else ""
		if not _materials.has(name):
			var mat := ShaderMaterial.new()
			mat.shader = load("res://scripts/lawn.gdshader")
			_bind(mat, "grass", "dead_lawn")
			_bind(mat, "dirt", "mud_ground")
			_decay(mat)
			# The standalone porch uses a plain quad without vertex paint.
			mat.set_shader_parameter("painted", name != "m_ground_grass")
			mat.set_shader_parameter("leaf_amount", 0.85 if name.contains("leafy") else 0.45)
			mat.set_shader_parameter("tint_gain", 1.35 if name.contains("dead") else 0.8)
			_materials[name] = mat
			track(mat)
		node.set_surface_override_material(i, _materials[name])


## This runs before MultiMesh creation. Each source mesh is visited once.
func dress(mesh: Mesh) -> void:
	if mesh == null or _seen.has(mesh.get_instance_id()):
		return
	_seen[mesh.get_instance_id()] = true
	for i in mesh.get_surface_count():
		var old := mesh.surface_get_material(i) as BaseMaterial3D
		if not old:
			continue
		var key := old.resource_name
		if key not in ["leaves", "leaf_card", "weed_card", "grass_card", "grass_blade_card"]:
			continue
		if not _materials.has(key):
			_materials[key] = _foliage(key)
		mesh.surface_set_material(i, _materials[key])


func _foliage(key: String) -> Material:
	if key == "leaf_card":
		var leaf := StandardMaterial3D.new()
		leaf_cards(leaf, Vector2(0.5, 0.25))
		leaf.alpha_scissor_threshold = 0.46
		return leaf
	var m := ShaderMaterial.new()
	m.resource_name = key
	if key == "leaves":
		m.shader = load(DRIFT)
		_decay(m)
		m.set_shader_parameter("torn_edge", load(PhotoTextures.GEN + "fallen_leaves_ground.png"))
	else:
		m.shader = load(SPRAY)
		m.set_shader_parameter("plants", load(PhotoTextures.GEN + "weeds_atlas.png"))
		m.set_shader_parameter("broadleaf", key == "weed_card")
		m.set_shader_parameter("split_sheet", key == "grass_blade_card")
	_wet.append(m)
	return m


func _decay(m: ShaderMaterial) -> void:
	m.set_shader_parameter("water", load(DATA + "rainfall.png"))
	m.set_shader_parameter("leaf_albedo", load(TEX + "dry_decay_leaves_diff_2k.jpg"))
	m.set_shader_parameter("leaf_normal", load(TEX + "dry_decay_leaves_nor_gl_2k.jpg"))
	m.set_shader_parameter("leaf_arm", load(TEX + "dry_decay_leaves_arm_2k.jpg"))


func _bind(m: ShaderMaterial, slot: String, key: String) -> void:
	m.set_shader_parameter(slot + "_albedo", load(PhotoTextures.GEN + key + ".png"))
	m.set_shader_parameter(slot + "_normal", load(DATA + key + "_n.png"))
	m.set_shader_parameter(slot + "_arm", load(DATA + key + "_orm.png"))
