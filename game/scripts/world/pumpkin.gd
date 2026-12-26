class_name Pumpkin
extends RigidBody3D
## A pumpkin, whole or carved. It rolls when it is kicked, breaks when it is
## shot or dropped from high enough, and a carved one with a candle in it is lit
## from dusk to dawn until it falls over or the rain gets at it (autumn.gd).

const SIZES := {"pumpkin_a": [5.0, 0.165], "pumpkin_b": [6.5, 0.205], "pumpkin_c": [1.9, 0.118], "pumpkin_d": [3.6, 0.150],
	"jack_a": [2.6, 0.175], "jack_b": [2.2, 0.158], "jack_c": [1.6, 0.130], "jack_old": [1.4, 0.158]}
const FALL := 5.0                    # m/s it does not survive

var kind := ""
var autumn: Autumn
var candle := false                  # there is one in it
var burning := 0.0                   # 0..1
var whole := true
var mesh: MeshInstance3D
var _glow: ShaderMaterial
var _flame: MeshInstance3D
var _light: OmniLight3D
var _phase := 0.0
var _was := Vector3.ZERO             # its speed a step ago
var _knocked := 0


func setup(manager: Autumn, which: String, with_candle: bool) -> void:
	autumn = manager
	kind = which
	candle = with_candle
	name = "%s_%d" % [which, manager.pumpkins.size()]
	mass = SIZES[which][0]
	var pm := PhysicsMaterial.new()
	pm.friction = 0.8
	pm.bounce = 0.12
	physics_material_override = pm
	collision_layer = PhysicsProps.LAYER
	collision_mask = 1 | PhysicsProps.LAYER
	linear_damp = 0.3
	angular_damp = 1.6
	contact_monitor = true
	max_contacts_reported = 2
	continuous_cd = false
	var shape := CollisionShape3D.new()
	shape.shape = manager.hull(which)
	add_child(shape)
	mesh = MeshInstance3D.new()
	mesh.mesh = manager.mesh(which)
	mesh.visibility_range_end = 75.0
	mesh.visibility_range_end_margin = 4.0
	mesh.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_INHERIT
	add_child(mesh)
	manager.dress(mesh)
	if which.begins_with("jack"):
		_carved()
	body_entered.connect(_on_touch)
	sleeping = true


func _carved() -> void:
	_glow = ShaderMaterial.new()
	_glow.shader = load("res://scripts/world/candle_glow.gdshader")
	_glow.set_shader_parameter("picture", autumn.picture)
	for s in mesh.mesh.get_surface_count():
		if String(mesh.mesh.surface_get_material(s).resource_name).begins_with("glow"):
			mesh.set_surface_override_material(s, _glow)
	if not candle:
		return
	_phase = randf() * 100.0
	var flame := autumn.mesh(kind + "_flame")
	var middle := flame.get_aabb().get_center()
	_glow.set_shader_parameter("flame", middle)
	_flame = MeshInstance3D.new()
	_flame.mesh = flame
	_flame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_flame.visibility_range_end = 30.0
	_flame.visible = false
	add_child(_flame)
	_light = OmniLight3D.new()
	_light.position = middle + Vector3(0, 0.03, SIZES[kind][1] * 1.35)       # what comes out of the face
	_light.light_color = Color(1.0, 0.56, 0.20)
	_light.omni_range = 3.2
	_light.omni_attenuation = 1.4
	_light.light_energy = 0.0
	_light.light_specular = 0.3
	_light.shadow_enabled = false
	_light.distance_fade_enabled = true
	_light.distance_fade_begin = 34.0
	_light.distance_fade_length = 10.0
	_light.visible = false
	add_child(_light)


## `want` 0 or 1; `draught` 0..1 is the wind on it.
func burn(want: float, draught: float, delta: float) -> void:
	if not candle or not whole:
		return
	if want > 0.0 and global_basis.y.y < 0.5:
		candle = false                                    # it has been knocked over
		want = 0.0
	burning = move_toward(burning, want, delta * 0.8)
	var on := burning > 0.01
	_flame.visible = on
	_light.visible = on
	if not on:
		_glow.set_shader_parameter("lit", 0.0)
		return
	_phase += delta
	var quick := sin(_phase * 11.0) * 0.5 + sin(_phase * 17.3 + 1.0) * 0.3 + sin(_phase * 29.0) * 0.2
	var slow := sin(_phase * 1.7) * 0.5 + sin(_phase * 0.63 + 2.0) * 0.5
	var level := burning * clampf(0.88 + slow * 0.10 + quick * (0.05 + 0.22 * draught) - draught * 0.18, 0.15, 1.2)
	_glow.set_shader_parameter("lit", level)
	_light.light_energy = level * 0.95
	_flame.scale = Vector3(1.0, 0.8 + 0.3 * level + quick * 0.10, 1.0)


func _physics_process(_delta: float) -> void:
	if not sleeping:
		_was = linear_velocity


func _on_touch(_other: Node) -> void:
	var hard := _was.length()
	var now := Time.get_ticks_msec()
	if hard > FALL:
		smash.call_deferred(global_position, _was.normalized())
	elif hard > 0.9 and now - _knocked > 200:
		_knocked = now
		autumn.sound("pumpkin_knock_%d" % (randi() % 2), global_position, clampf(-20.0 + hard * 5.0, -18.0, -3.0), randf_range(0.9, 1.1) * pow(4.0 / mass, 0.18))


## A bullet (feel_weapon.gd).
func shot(at: Vector3, along: Vector3) -> void:
	Talk.learn("pumpkin")
	smash.call_deferred(at, along)


func smash(at: Vector3, along: Vector3) -> void:
	if not whole:
		return
	whole = false
	autumn.burst(self, at, along)
	autumn.pumpkins.erase(self)
	queue_free()
