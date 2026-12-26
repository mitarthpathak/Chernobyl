class_name Precipitation
extends Node3D
## Rain, snow, splashes and dripping eaves (climate.gd owns it).
##
## Everything here is moved by its shader, not by script: a handful of draw
## calls, however hard it rains. The boxes and cylinders follow the camera;
## `SkyHeights` tells the shaders where the roofs are.

const DROPS := {"low": 2200, "medium": 3000, "high": 5200, "ultra": 7000}
const SPLASHES := {"low": 420, "medium": 600, "high": 1100, "ultra": 1500}
const FLAKES := {"low": 2600, "medium": 3400, "high": 6500, "ultra": 9000}
const BOX := Vector3(20.0, 12.0, 20.0)
const FLAKE_BOX := Vector3(18.0, 10.0, 18.0)
const NOISE := "res://assets/town/textures/gen/grime_mask.png"

var heights: SkyHeights
var stats := {}
var flow := 0.0                      # how much still runs off the roofs
var lying: ShaderMaterial            # the snow on the ground

var _kept_out := 0.0
var _drops: MultiMeshInstance3D
var _splashes: MultiMeshInstance3D
var _flakes: MultiMeshInstance3D
var _drips: MultiMeshInstance3D
var _sheets: Array[MeshInstance3D] = []
var _cover: MeshInstance3D
var _lit: Array[ShaderMaterial] = []           # these show the light of the sky


func setup(map: SkyHeights) -> void:
	name = "Precipitation"
	heights = map
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF       # placed every frame in update()
	var rng := RandomNumberGenerator.new()
	rng.seed = 1986
	_drops = _swarm("rain_drops", DROPS["ultra"], rng)
	_splashes = _swarm("rain_splashes", SPLASHES["ultra"], rng)
	_flakes = _swarm("snow_flakes", FLAKES["ultra"], rng)
	(_drops.material_override as ShaderMaterial).set_shader_parameter("box", BOX)
	(_flakes.material_override as ShaderMaterial).set_shader_parameter("box", FLAKE_BOX)
	for r: float in [12.5, 24.0]:
		_sheets.append(_sheet(r))
	_make_drips(rng)
	_make_cover()
	set_quality("high")


func _material(shader: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://scripts/climate/%s.gdshader" % shader)
	heights.give_to(m)
	_lit.append(m)
	return m


func _add(node: GeometryInstance3D, label: String) -> void:
	node.name = label
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	node.visible = false
	add_child(node)


## Many small quads, each with four random numbers of its own.
func _swarm(shader: String, count: int, rng: RandomNumberGenerator) -> MultiMeshInstance3D:
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = quad
	mm.instance_count = count
	for i in count:
		mm.set_instance_transform(i, Transform3D.IDENTITY)
		mm.set_instance_custom_data(i, Color(rng.randf(), rng.randf(), rng.randf(), rng.randf()))
	mm.custom_aabb = AABB(Vector3(-400, -100, -400), Vector3(800, 250, 800))
	var node := MultiMeshInstance3D.new()
	node.multimesh = mm
	node.material_override = _material(shader)
	_add(node, shader)
	return node


func _sheet(radius: float) -> MeshInstance3D:
	var tube := CylinderMesh.new()
	tube.top_radius = radius
	tube.bottom_radius = radius
	tube.height = radius * 1.5
	tube.radial_segments = 32
	tube.rings = 0
	tube.cap_top = false
	tube.cap_bottom = false
	var node := MeshInstance3D.new()
	node.mesh = tube
	var m := _material("rain_sheets")
	m.set_shader_parameter("radius", radius)
	node.material_override = m
	node.extra_cull_margin = 50.0
	_add(node, "sheet_%d" % int(radius))
	return node


func _make_drips(rng: RandomNumberGenerator) -> void:
	var edges := heights.eaves()
	stats["eaves"] = edges.size()
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = quad
	mm.instance_count = edges.size()
	for i in edges.size():
		var e := edges[i]
		mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, Vector3(e.x, e.y, e.z)))
		mm.set_instance_custom_data(i, Color(e.w, rng.randf(), rng.randf(), rng.randf()))
	mm.custom_aabb = AABB(Vector3(-110, -20, -60), Vector3(170, 60, 220))
	_drips = MultiMeshInstance3D.new()
	_drips.multimesh = mm
	_drips.material_override = _material("eave_drips")
	_add(_drips, "eave_drips")


func _make_cover() -> void:
	var quad := QuadMesh.new()
	quad.size = Vector2(2.0, 2.0)
	_cover = MeshInstance3D.new()
	_cover.mesh = quad
	var m := _material("snow_cover")
	m.set_shader_parameter("noise_tex", load(NOISE))
	m.render_priority = -100                       # under every other see-through thing
	_cover.material_override = m
	lying = m
	_cover.extra_cull_margin = 16000.0
	_cover.sorting_offset = -1000.0
	_add(_cover, "snow_cover")


func set_quality(level: String) -> void:
	_drops.multimesh.visible_instance_count = DROPS.get(level, 3000)
	_splashes.multimesh.visible_instance_count = SPLASHES.get(level, 600)
	_flakes.multimesh.visible_instance_count = FLAKES.get(level, 3400)


## No drop nearer to the camera than this: it sits in a car, and the rain is outside.
func keep_out(metres: float) -> void:
	if metres == _kept_out:
		return
	_kept_out = metres
	for m: MultiMeshInstance3D in [_drops, _flakes]:
		(m.material_override as ShaderMaterial).set_shader_parameter("cabin", metres)


## Once a frame. `rain`, `snowing` and `lying` are 0..1; `sky` is the light a drop shows.
func update(cam: Camera3D, rain: float, snowing: float, lying: float, sky: Vector3) -> void:
	var eye := cam.get_global_transform_interpolated()
	var ahead := -eye.basis.z
	ahead.y = 0.0
	ahead = ahead.normalized() if ahead.length() > 0.05 else Vector3.FORWARD
	var wet := rain > 0.005
	var white := snowing > 0.005
	_drops.visible = wet
	_splashes.visible = wet
	_flakes.visible = white
	_drips.visible = flow > 0.01
	_cover.visible = lying > 0.002
	for m in _lit:
		m.set_shader_parameter("sky_light", sky)
	if wet:
		(_drops.material_override as ShaderMaterial).set_shader_parameter("eye", eye.origin + ahead * BOX.x * 0.30)
		(_splashes.material_override as ShaderMaterial).set_shader_parameter("eye", eye.origin + ahead * 5.5)
	if white:
		(_flakes.material_override as ShaderMaterial).set_shader_parameter("eye", eye.origin + ahead * FLAKE_BOX.x * 0.30)
	for s in _sheets:
		s.visible = wet or white
		if s.visible:
			s.global_position = eye.origin
			var m := s.material_override as ShaderMaterial
			m.set_shader_parameter("flakes", white and snowing > rain)
			m.set_shader_parameter("amount", maxf(rain, snowing))
	if _drips.visible:
		(_drips.material_override as ShaderMaterial).set_shader_parameter("flow", flow)
