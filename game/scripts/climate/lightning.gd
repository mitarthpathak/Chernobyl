class_name Lightning
extends Node3D
## Strokes of lightning somewhere over the hills (climate.gd calls strike()).
##
## A stroke is a forked, glowing line that stands in the sky for a fifth of a
## second and flickers as real ones do, light over the whole town, and the
## thunder after it: as late as the sound needs to get here.

const SOUND := 343.0                 # metres a second

signal struck(metres: float)         # the stroke, before its thunder is heard

var glow := 0.0                      # 0..1, what the stroke adds to the light just now
var from := Vector3.UP               # the way its light comes from
var count := 0

var _rng := RandomNumberGenerator.new()
var _bolt: MeshInstance3D
var _paint: StandardMaterial3D
var _beats: Array[Vector2] = []      # [start, strength] of each return stroke, seconds from the first
var _age := 99.0
var _power := 1.0


func _ready() -> void:
	name = "Lightning"
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_rng.randomize()
	_paint = StandardMaterial3D.new()
	_paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_paint.albedo_color = Color(0.85, 0.9, 1.0)
	_paint.emission_enabled = true
	_paint.emission = Color(0.75, 0.84, 1.0)
	_paint.emission_energy_multiplier = 9.0
	_paint.disable_fog = true
	_paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	_bolt = MeshInstance3D.new()
	_bolt.material_override = _paint
	_bolt.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_bolt.visible = false
	add_child(_bolt)


## A stroke `metres` away, in a direction seen from `eye` (at random if none is given).
func strike(eye: Vector3, metres: float, bearing := INF) -> void:
	count += 1
	_age = 0.0
	_power = clampf(900.0 / maxf(metres, 250.0), 0.25, 1.6)
	_beats.clear()
	var at := 0.0
	for i in _rng.randi_range(2, 4):
		_beats.append(Vector2(at, 1.0 if i == 0 else _rng.randf_range(0.35, 0.9)))
		at += _rng.randf_range(0.05, 0.17)
	var way := bearing if is_finite(bearing) else _rng.randf() * TAU
	# drawn within the view distance, sized as if it stood at `metres`
	var drawn := clampf(metres, 240.0, 330.0)
	var foot := eye + Vector3(sin(way) * drawn, 0.0, cos(way) * drawn)
	foot.y = -12.0
	var top := foot + Vector3(_rng.randf_range(-40, 40), 210.0 * clampf(900.0 / metres, 0.45, 1.0), _rng.randf_range(-40, 40))
	from = (top.lerp(foot, 0.25) - eye).normalized()
	_bolt.mesh = _forked(top, foot, eye, 0.8 * clampf(700.0 / metres, 0.4, 1.3))
	_bolt.global_transform = Transform3D.IDENTITY
	struck.emit(metres)


## The channel: a line broken again and again at its middle, with side branches that die out.
func _forked(top: Vector3, foot: Vector3, eye: Vector3, wide: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var trunk := _broken(top, foot, 0.17)
	_ribbon(st, trunk, eye, wide, wide * 0.55)
	for i in _rng.randi_range(4, 7):
		var k := _rng.randi_range(trunk.size() / 8, trunk.size() * 3 / 4)
		var reach := (foot - top).length() * _rng.randf_range(0.12, 0.34)
		var out := (foot - top).normalized() * 0.8 + Vector3(_rng.randf_range(-1, 1), _rng.randf_range(-0.3, 0.2), _rng.randf_range(-1, 1))
		var limb := _broken(trunk[k], trunk[k] + out.normalized() * reach, 0.2)
		_ribbon(st, limb, eye, wide * 0.42, 0.05)
	return st.commit()


func _broken(a: Vector3, b: Vector3, rough: float) -> PackedVector3Array:
	var pts := PackedVector3Array([a, b])
	var sway := (b - a).length() * rough
	for level in 6:
		var next := PackedVector3Array()
		for i in pts.size() - 1:
			next.append(pts[i])
			next.append((pts[i] + pts[i + 1]) * 0.5 + Vector3(_rng.randfn(), _rng.randfn() * 0.25, _rng.randfn()) * sway * 0.5)
		next.append(pts[-1])
		pts = next
		sway *= 0.52
	return pts


func _ribbon(st: SurfaceTool, pts: PackedVector3Array, eye: Vector3, w0: float, w1: float) -> void:
	for i in pts.size() - 1:
		var a := pts[i]
		var b := pts[i + 1]
		var side := (b - a).cross(a - eye).normalized()
		var wa := side * lerpf(w0, w1, float(i) / pts.size()) * 0.5
		var wb := side * lerpf(w0, w1, float(i + 1) / pts.size()) * 0.5
		for v: Vector3 in [a - wa, a + wa, b + wb, a - wa, b + wb, b - wb]:
			st.add_vertex(v)


func _process(delta: float) -> void:
	if _age > 1.2:
		glow = 0.0
		_bolt.visible = false
		return
	_age += delta
	var now := 0.0
	for b in _beats:
		var t := _age - b.x
		if t >= 0.0:
			now = maxf(now, b.y * exp(-t / 0.075))
	glow = now * _power
	_bolt.visible = now > 0.10
	_paint.emission_energy_multiplier = 9.0 * now
	_paint.albedo_color = Color(0.85, 0.9, 1.0) * now
