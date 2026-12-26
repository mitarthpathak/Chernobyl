class_name WetPaving
extends RefCounted
## Only the actual paving receives water. Shared road materials also occur
## on buildings and drains, so leave the imported surfaces themselves alone.

const ROOT := "res://assets/finishes/"
# Albedo set, gain, amount of water held, surface frequency.
const TYPES := {
	"road": ["macadam", 1.04, 1.0, 1.0],
	"road_patch": ["macadam", 0.73, 0.78, 1.34],
	"sidewalk": ["aggregate", 0.86, 0.52, 1.0],
	"concrete_yard": ["aggregate", 0.93, 0.86, 1.07],
}
const REFLECTION := "res://scripts/world/shaders/road_reflection.gdshader"
var _reflections: Dictionary[String, ShaderMaterial] = {}
var _materials: Dictionary[String, ShaderMaterial] = {}


func dress(town: Node3D) -> void:
	for node: MeshInstance3D in town.find_children("*", "MeshInstance3D", true, false):
		var cut := node.name == &"road_patches"
		if not node.mesh or not (cut or node.name.begins_with("ground_")):
			continue
		for i in node.mesh.get_surface_count():
			var source := node.get_active_material(i) as StandardMaterial3D
			if not source or source.resource_name not in TYPES:
				continue
			var key := source.resource_name
			if key == "road_patch" and not cut:
				continue
			node.set_surface_override_material(i, surface(key))


func surface(key: String) -> ShaderMaterial:
	if not _materials.has(key):
		_materials[key] = _make(key)
	return _materials[key]


static func moisture(preset: LightingPreset) -> float:
	# The afternoon sun dries the porous surface first. Use the same
	# continuous values as the clouds so changing weather never pops.
	return clampf(0.64 + 0.36 * preset.sky_clouds - 0.26 * preset.sky_sun_disc, 0.0, 1.0)


func weather(wetness: float, detailed: bool) -> void:
	# Forward+ High and Ultra have native screen reflections. Skip the
	# extra draw on dry roads or when the cheaper quality tiers are used.
	var gl := RenderingServer.get_current_rendering_method() == "gl_compatibility"
	var rain := smoothstep(0.56, 0.93, wetness)
	for key in _materials:
		var base := _materials[key]
		base.set_shader_parameter("moisture", wetness)
		base.set_shader_parameter("detailed", detailed)
		if not (gl and detailed and rain > 0.0) or key == "sidewalk":
			if base.next_pass:
				base.next_pass = null
			continue
		if not _reflections.has(key):
			var layer := ShaderMaterial.new()
			layer.shader = load(REFLECTION)
			layer.render_priority = -122
			layer.set_shader_parameter("water", base.get_shader_parameter("water"))
			layer.set_shader_parameter("retention", base.get_shader_parameter("retention"))
			_reflections[key] = layer
		var reflection := _reflections[key]
		reflection.set_shader_parameter("rain", rain)
		if base.next_pass != reflection:
			base.next_pass = reflection


func _make(key: String) -> ShaderMaterial:
	var surface := ShaderMaterial.new()
	surface.shader = load("res://scripts/world/shaders/paving.gdshader")
	surface.resource_name = key
	var spec: Array = TYPES[key]
	var path: String = ROOT + spec[0]
	surface.set_shader_parameter("aggregate", load(path + ".png"))
	surface.set_shader_parameter("relief", load(path + "_n.png"))
	surface.set_shader_parameter("response", load(path + "_orm.png"))
	surface.set_shader_parameter("water", load(ROOT + "rainfall.png"))
	surface.set_shader_parameter("gain", spec[1])
	surface.set_shader_parameter("retention", spec[2])
	surface.set_shader_parameter("frequency", spec[3])
	return surface
