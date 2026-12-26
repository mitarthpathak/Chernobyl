class_name DrumFire
extends Node3D
## The oil drum in the garage court with a fire in it, where Earl and Andre
## keep warm. By night it burns high and lights the wall behind them.

const CRACKLE := "res://assets/life/audio/fire_loop.ogg"

var light: OmniLight3D
var _flames: CPUParticles3D
var _smoke: CPUParticles3D
var _sparks: CPUParticles3D
var _time := 0.0
var _level := 1.0


func _init() -> void:
	name = "DrumFire"


func _ready() -> void:
	add_child(Things.make("fire_barrel"))
	var solid := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var tin := CylinderShape3D.new()
	tin.radius = 0.31
	tin.height = 0.92
	shape.shape = tin
	shape.position.y = 0.46
	solid.add_child(shape)
	add_child(solid)
	light = OmniLight3D.new()
	light.light_color = Color(1.0, 0.56, 0.22)
	light.omni_range = 9.5
	light.omni_attenuation = 1.3
	light.position.y = 1.35
	light.distance_fade_enabled = true
	light.distance_fade_begin = 55.0
	light.distance_fade_length = 15.0
	add_child(light)
	_flames = _tongues()
	add_child(_flames)
	_smoke = Things.vapour(Color(0.32, 0.31, 0.31, 0.16), 0.9, 22, 4.2, 0.75)
	_smoke.position.y = 1.35
	_smoke.visibility_range_end = 60.0
	add_child(_smoke)
	_smoke.emitting = true
	_sparks = CPUParticles3D.new()
	_sparks.amount = 14
	_sparks.lifetime = 1.6
	_sparks.local_coords = false
	_sparks.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	_sparks.emission_sphere_radius = 0.16
	_sparks.direction = Vector3.UP
	_sparks.spread = 24.0
	_sparks.initial_velocity_min = 0.6
	_sparks.initial_velocity_max = 1.7
	_sparks.gravity = Vector3(0, 0.25, 0)
	_sparks.scale_amount_min = 0.4
	_sparks.scale_amount_max = 1.0
	var dot := QuadMesh.new()
	dot.size = Vector2(0.016, 0.016)
	dot.material = _glow(false)
	_sparks.mesh = dot
	_sparks.color = Color(1.0, 0.62, 0.22)
	_sparks.position.y = 0.95
	_sparks.visibility_range_end = 26.0
	add_child(_sparks)
	if ResourceLoader.exists(CRACKLE):
		var a := AudioStreamPlayer3D.new()
		a.stream = load(CRACKLE)
		(a.stream as AudioStreamOggVorbis).loop = true
		a.unit_size = 2.4
		a.max_distance = 28.0
		a.volume_db = -6.0
		a.position.y = 0.9
		add_child(a)
		a.play()


func _glow(soft: bool) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.vertex_color_use_as_albedo = true
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.billboard_keep_scale = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	if soft:
		m.albedo_texture = Things.puff()
	return m


func _tongues() -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = 34
	p.lifetime = 0.62
	p.local_coords = false
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.17
	p.direction = Vector3.UP
	p.spread = 9.0
	p.initial_velocity_min = 0.7
	p.initial_velocity_max = 1.35
	p.gravity = Vector3(0, 0.6, 0)
	p.angle_min = -30.0
	p.angle_max = 30.0
	p.scale_amount_min = 0.7
	p.scale_amount_max = 1.25
	var shrink := Curve.new()
	shrink.add_point(Vector2(0.0, 0.55))
	shrink.add_point(Vector2(0.25, 1.0))
	shrink.add_point(Vector2(1.0, 0.12))
	p.scale_amount_curve = shrink
	var heat := Gradient.new()
	heat.offsets = PackedFloat32Array([0.0, 0.18, 0.55, 1.0])
	heat.colors = PackedColorArray([Color(1.0, 0.80, 0.42, 0.0), Color(1.0, 0.70, 0.30, 0.85), Color(1.0, 0.36, 0.08, 0.6), Color(0.6, 0.10, 0.02, 0.0)])
	p.color_ramp = heat
	var quad := QuadMesh.new()
	quad.size = Vector2(0.24, 0.42)
	quad.material = _glow(true)
	p.mesh = quad
	p.position.y = 0.92
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.visibility_range_end = 65.0
	return p


func _process(delta: float) -> void:
	_time += delta
	var folk := get_parent() as Townsfolk
	var day := folk != null and folk.is_day()
	_level = move_toward(_level, 0.45 if day else 1.0, delta * 0.3)
	# a fire breathes slowly and flickers fast
	var f := 0.82 + 0.10 * sin(_time * 7.3) + 0.07 * sin(_time * 12.7 + 1.0) + 0.06 * sin(_time * 23.0 + 2.2) + 0.10 * sin(_time * 1.9)
	light.light_energy = 2.7 * _level * f
	light.position = Vector3(0.05 * sin(_time * 5.1), 1.32 + 0.05 * sin(_time * 8.3), 0.05 * sin(_time * 6.4 + 1.0))
	_flames.speed_scale = lerpf(0.75, 1.0, _level)
