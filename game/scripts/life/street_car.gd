class_name StreetCar
extends AnimatableBody3D
## A car that people in Chernobyl still use (StreetTraffic drives it, or parks it).
##
## The model is made in projects/07-traffic: a mid-nineties sedan, wagon or
## pickup with its own cabin. This node paints it, hangs the plates, seats a
## driver with both hands on the wheel, and shows what the car is doing: wheels
## roll and steer, the body dips when it brakes, the lamps and the engine follow.
##
## The node faces +z with its rear axle on the origin: a car goes where its rear
## axle points, so that is the point a route is drawn for.

const DIR := "res://assets/cars/"
const NOISE := "res://assets/town/textures/gen/grime_mask.png"
const PLATES := "res://assets/town/textures/plates%s.png"
const RADIUS := {"sedan": 0.318, "wagon": 0.318, "pickup": 0.359}
# metal, roughness, clear coat, flake, dirt
const SURFACES := {
	"paint": [0.25, 0.42, 0.85, 1.0, 0.75], "chrome": [1.0, 0.14, 0.0, 0.0, 0.6], "black": [0.0, 0.62, 0.0, 0.0, 0.8],
	"gap": [0.0, 0.95, 0.0, 0.0, 0.0], "under": [0.1, 0.9, 0.0, 0.0, 1.0], "cloth": [0.0, 0.95, 0.0, 0.0, 0.0],
	"dash": [0.0, 0.75, 0.0, 0.0, 0.1], "tyre": [0.0, 0.88, 0.0, 0.0, 0.9], "steel": [0.75, 0.42, 0.0, 0.0, 0.8],
}
const TINTS := {
	"chrome": Color(0.72, 0.72, 0.72), "black": Color(0.05, 0.05, 0.052), "gap": Color(0.012, 0.012, 0.012), "under": Color(0.06, 0.055, 0.05),
	"cloth": Color(0.23, 0.23, 0.25), "dash": Color(0.12, 0.12, 0.13), "tyre": Color(0.055, 0.053, 0.05), "steel": Color(0.52, 0.52, 0.51),
}

static var _shared := {}

var kind := "sedan"
var driver: Node3D
var front := 0.0                     # metres from the rear axle to the bumpers
var back := 0.0
var half := 0.95
var wheelbase := 2.71
var speed := 0.0                     # along the car, negative in reverse
var steer := 0.0
var braking := false
var lamps_on := false

var _who := []                       # name and sex of the driver
var _wheels := {}
var _rest := {}
var _spin := 0.0
var _body: Node3D
var _nod := 0.0
var _nod_speed := 0.0
var _last_speed := 0.0
var _lamps := {}                     # lens name -> StandardMaterial3D of this car
var _beams: Array[Light3D] = []
var _engine: AudioStreamPlayer3D
var _roll: AudioStreamPlayer3D
var _horn: AudioStreamPlayer3D


static func _surface(part: String, tint: Color, dirt: float) -> ShaderMaterial:
	var key := "%s %s %.2f" % [part, tint.to_html(), dirt]
	if not _shared.has(key):
		var m := ShaderMaterial.new()
		m.shader = load("res://scripts/life/car_body.gdshader")
		var s: Array = SURFACES[part]
		m.set_shader_parameter("tint", tint)
		m.set_shader_parameter("metal", s[0])
		m.set_shader_parameter("rough", s[1])
		m.set_shader_parameter("coat", s[2])
		m.set_shader_parameter("flake", s[3])
		m.set_shader_parameter("dirt", float(s[4]) * dirt)
		m.set_shader_parameter("noise_tex", load(NOISE))
		_shared[key] = m
	return _shared[key]


static func _glass() -> StandardMaterial3D:
	if not _shared.has("glass"):
		var m := StandardMaterial3D.new()
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.albedo_color = Color(0.05, 0.065, 0.06, 0.34)
		m.metallic_specular = 0.6
		m.roughness = 0.06
		_shared["glass"] = m
	return _shared["glass"]


func _lamp(part: String) -> StandardMaterial3D:
	if _lamps.has(part):
		return _lamps[part]
	var m := StandardMaterial3D.new()
	m.roughness = 0.12
	m.metallic_specular = 0.6
	m.emission_enabled = true
	m.emission_energy_multiplier = 0.0
	match part:
		"lens":
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m.albedo_color = Color(0.80, 0.83, 0.85, 0.24)
			m.emission = Color(1.0, 0.88, 0.66)
		"bulb":
			m.albedo_color = Color(0.93, 0.91, 0.85)
			m.emission = Color(1.0, 0.86, 0.62)
		"tail":
			m.albedo_color = Color(0.33, 0.012, 0.012)
			m.emission = Color(1.0, 0.03, 0.02)
		"amber":
			m.albedo_color = Color(0.72, 0.25, 0.02)
			m.emission = Color(1.0, 0.42, 0.04)
		"reverse":
			m.albedo_color = Color(0.72, 0.72, 0.69)
			m.emission = Color(1.0, 0.95, 0.85)
	_lamps[part] = m
	return m


static func _plate(number: int) -> StandardMaterial3D:
	var key := "plate %d" % number
	if not _shared.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_texture = load(PLATES % "")
		m.normal_enabled = true
		m.normal_texture = load(PLATES % "_nor")
		m.roughness = 0.45
		m.uv1_scale = Vector3(0.5, 0.5, 1.0)
		m.uv1_offset = Vector3(0.5 * (number % 2), 0.5 * floorf(number / 2.0), 0.0)
		_shared[key] = m
	return _shared[key]


## `paint` colours it, `plate` is one of the four in the atlas, `who` sits at the wheel ("" = nobody).
func setup(which: String, paint: Color, plate: int, who := "", sex := "m", dirt := 0.7) -> void:
	kind = which
	collision_layer = 1
	collision_mask = 0
	sync_to_physics = false
	var scene := (load(DIR + kind + ".glb") as PackedScene).instantiate() as Node3D
	var model := Node3D.new()
	model.name = "Model"
	model.rotation.y = -PI / 2.0                 # the model faces +x
	add_child(model)
	var rear: float = (scene.find_child("wheel_rl", true, false) as Node3D).position.x
	wheelbase = (scene.find_child("wheel_fl", true, false) as Node3D).position.x - rear
	var box := AABB()
	for child in scene.get_children():
		scene.remove_child(child)
		child.owner = null
		model.add_child(child)
		(child as Node3D).position.x -= rear
		if String(child.name).begins_with("wheel_"):
			_wheels[String(child.name)] = child
			_rest[String(child.name)] = (child as Node3D).basis
		elif child.name == &"body":
			_body = child
			box = (child as MeshInstance3D).get_aabb()
			box.position.x -= rear
	scene.free()
	for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		for s in mesh.mesh.get_surface_count():
			var part := String(mesh.mesh.surface_get_material(s).resource_name)
			var m: Material
			if part == "paint":
				m = _surface(part, paint, dirt)
			elif SURFACES.has(part):
				m = _surface(part, TINTS[part], dirt)
			elif part == "glass":
				m = _glass()
			elif part == "plate":
				m = _plate(plate)
			else:
				m = _lamp(part)
			mesh.set_surface_override_material(s, m)
		mesh.visibility_range_end = 170.0
		mesh.visibility_range_end_margin = 10.0
	front = box.end.x
	back = -box.position.x
	half = 0.90
	# two boxes stop the player and the shots: the lower body, and the cabin
	_box(Vector3(half * 2.0, 0.72, box.size.x - 0.1), Vector3(0, 0.58, (front - back) / 2.0))
	var cabin := {"sedan": [1.9, 1.05], "wagon": [2.9, 0.62], "pickup": [1.55, 1.42]}[kind] as Array
	_box(Vector3(1.42, 0.52, cabin[0]), Vector3(0, 1.18, cabin[1]))
	_who = [who, sex]


func _ready() -> void:
	if _who and _who[0]:
		_seat(_who[0], _who[1], $Model)              # in the tree: only there does a skeleton follow its bones


func _box(size: Vector3, at: Vector3) -> void:
	var c := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = size
	c.shape = b
	c.position = at
	add_child(c)


# --- The driver -------------------------------------------------------------------

func _seat(who: String, sex: String, model: Node3D) -> void:
	driver = Townsperson.model(who)
	driver.name = "Driver"
	_body.add_child(driver)
	var seat := model.find_child("at_seat", true, false) as Node3D
	var wheel := model.find_child("at_hands", true, false) as Node3D
	var clips := Townsperson.clip_player(driver, sex)
	var bones := driver.get_node("Skeleton3D") as Skeleton3D
	clips.play("sit")
	clips.advance(0.0)
	clips.free()                                         # or it lays the clip over the hands again
	driver.basis = Basis(Vector3.UP, PI / 2.0)          # people face +z, the model +x
	var hips := bones.get_bone_global_pose(bones.find_bone("Bip01 Pelvis")).origin
	driver.position = seat.position - _body.position - driver.basis * hips
	# hands at ten and two: turn the upper arm and the forearm until they reach
	var to_bones := (driver.transform * bones.transform).affine_inverse()
	var hub := to_bones * (wheel.position - _body.position)
	for side: Array in [["L", 1.0], ["R", -1.0]]:
		var grip: Vector3 = hub + Vector3(0.165 * side[1], 0.085, -0.045)
		_reach(bones, "Bip01 %s " % side[0], grip, Vector3(0.55 * side[1], -1.0, -0.25))


## Two-bone reach: shoulder, elbow, wrist. `toward` is where the elbow points.
func _reach(bones: Skeleton3D, side: String, grip: Vector3, toward: Vector3) -> void:
	var upper := bones.find_bone(side + "UpperArm")
	var lower := bones.find_bone(side + "Forearm")
	var hand := bones.find_bone(side + "Hand")
	if upper < 0 or lower < 0 or hand < 0:
		return
	var a := bones.get_bone_global_pose(upper).origin
	var b := bones.get_bone_global_pose(lower).origin
	var c := bones.get_bone_global_pose(hand).origin
	var l1 := a.distance_to(b)
	var l2 := b.distance_to(c)
	var fingers := Vector3(-0.18 * signf(toward.x), 0.88, 0.44).normalized()
	var wrist := grip - fingers * 0.082 - Vector3(0, 0, 0.022)       # the rim lies in the palm, not on the wrist
	var d := clampf(a.distance_to(wrist), 0.05, (l1 + l2) * 0.995)
	var line := (wrist - a).normalized()
	var out := (toward - line * toward.dot(line)).normalized()
	var along := (l1 * l1 - l2 * l2 + d * d) / (2.0 * d)
	var elbow := a + line * along + out * sqrt(maxf(l1 * l1 - along * along, 0.0))
	_swing(bones, upper, b - a, elbow - a)
	b = bones.get_bone_global_pose(lower).origin
	c = bones.get_bone_global_pose(hand).origin
	_swing(bones, lower, c - b, a + line * d - b)
	c = bones.get_bone_global_pose(hand).origin
	var knuckle := bones.find_bone(side + "Finger2")
	if knuckle < 0:
		return
	_swing(bones, hand, bones.get_bone_global_pose(knuckle).origin - c, fingers)
	# close the hand: each joint bends on, up over the rim and down behind it
	for finger in 5:
		for joint: String in ["", "1", "2"]:
			var i := bones.find_bone(side + "Finger%d%s" % [finger, joint])
			if i >= 0:
				var bend := Basis(Vector3.RIGHT, deg_to_rad(62.0)) if finger > 0 else Basis(Vector3.UP, deg_to_rad(-14.0 * signf(toward.x)))
				_turn(bones, i, bend)


func _swing(bones: Skeleton3D, i: int, from: Vector3, to: Vector3) -> void:
	_turn(bones, i, Basis(Quaternion(from.normalized(), to.normalized())))


func _turn(bones: Skeleton3D, i: int, by: Basis) -> void:
	var turned := by * bones.get_bone_global_pose(i).basis.orthonormalized()
	var above := bones.get_bone_global_pose(bones.get_bone_parent(i)).basis.orthonormalized()
	bones.set_bone_pose_rotation(i, (above.inverse() * turned).get_rotation_quaternion())


# --- Lamps and sound ----------------------------------------------------------------

## Headlamps, engine and horn: only cars that drive have them.
func start(beams: bool) -> void:
	for x: float in [-0.6, 0.6]:
		var l := SpotLight3D.new()
		l.position = Vector3(x, 0.66, front + 0.02)
		l.rotation = Vector3(deg_to_rad(-4.0), PI + (0.03 if x < 0.0 else -0.03), 0.0)
		l.spot_range = 26.0
		l.spot_angle = 36.0
		l.spot_attenuation = 1.0
		l.spot_angle_attenuation = 0.42              # bright in the middle, no edge on the road
		l.light_color = Color(1.0, 0.87, 0.68)
		l.light_energy = 11.0
		l.light_volumetric_fog_energy = 1.6
		l.light_bake_mode = Light3D.BAKE_DISABLED
		l.distance_fade_enabled = true
		l.distance_fade_begin = 75.0
		l.distance_fade_length = 20.0
		l.visible = false
		add_child(l)
		_beams.append(l)
	_engine = _sound("engine", 5.0, 70.0, -7.0, true)
	_roll = _sound("tyres", 4.0, 55.0, -60.0, true)
	_horn = _sound("horn", 12.0, 140.0, -2.0, false)
	set_lamps(beams)


func _sound(file: String, size: float, reach: float, db: float, loop: bool) -> AudioStreamPlayer3D:
	var p := AudioStreamPlayer3D.new()
	var wav := (load(DIR + file + ".wav") as AudioStreamWAV).duplicate() as AudioStreamWAV
	if loop:
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_begin = 0
		wav.loop_end = int(wav.get_length() * wav.mix_rate)
	p.stream = wav
	p.unit_size = size
	p.max_distance = reach
	p.volume_db = db
	p.position = Vector3(0, 0.6, front - 0.8)
	p.doppler_tracking = AudioStreamPlayer3D.DOPPLER_TRACKING_PHYSICS_STEP
	if AudioServer.get_bus_index("FeelSFX") >= 0:
		p.bus = "FeelSFX"
	p.autoplay = loop
	add_child(p)
	return p


func honk() -> void:
	if _horn and not _horn.playing:
		_horn.pitch_scale = {"sedan": 1.0, "wagon": 0.94, "pickup": 0.86}[kind]
		_horn.play()


func set_lamps(on: bool) -> void:
	lamps_on = on
	for l in _beams:
		l.visible = on
	if _lamps.has("bulb"):
		_lamps["bulb"].emission_energy_multiplier = 5.0 if on else 0.0
	if _lamps.has("lens"):
		# lit, the whole reflector glows behind the glass
		_lamps["lens"].albedo_color.a = 0.72 if on else 0.24
		_lamps["lens"].emission_energy_multiplier = 3.0 if on else 0.0
	if _lamps.has("amber"):
		_lamps["amber"].emission_energy_multiplier = 0.7 if on else 0.0


# --- Moving ---------------------------------------------------------------------------

## One physics step: the car went `metres` (negative: back) with this much lock.
func moved(metres: float, lock: float, delta: float) -> void:
	speed = metres / delta
	steer = move_toward(steer, lock, 1.1 * delta)
	_spin = fposmod(_spin + metres / float(RADIUS[kind]), TAU)
	for n: String in _wheels:
		var turn := Basis(Vector3.UP, steer) if n.begins_with("wheel_f") else Basis.IDENTITY
		(_wheels[n] as Node3D).basis = turn * Basis(Vector3.BACK, -_spin) * (_rest[n] as Basis)
	# the body leans on its springs: nose down under the brakes
	var pull := clampf((speed - _last_speed) / delta, -7.0, 4.0)
	_last_speed = speed
	_nod_speed += (-pull * 0.45 - _nod * 90.0 - _nod_speed * 9.0) * delta
	_nod += _nod_speed * delta
	_body.rotation.z = -_nod
	var lit := 3.2 if braking else (0.8 if lamps_on else 0.0)
	_lamps["tail"].emission_energy_multiplier = lit
	_lamps["reverse"].emission_energy_multiplier = 2.4 if speed < -0.05 else 0.0
	if _engine:
		# four gears between idle and 50 km/h: the note climbs, drops, climbs
		var fast := absf(speed)
		var gear := fposmod(fast, 4.2) / 4.2 if fast > 0.4 else 0.0
		var note := 0.82 + 0.55 * gear + 0.03 * fast + (0.12 if pull > 0.6 else 0.0)
		_engine.pitch_scale = lerpf(_engine.pitch_scale, note, 1.0 - exp(-7.0 * delta))
		_engine.volume_db = lerpf(_engine.volume_db, -11.0 + 4.0 * clampf(fast / 6.0, 0.0, 1.0) + (2.0 if pull > 0.6 else 0.0), 1.0 - exp(-5.0 * delta))
		_roll.volume_db = linear_to_db(clampf(fast / 9.0, 0.0005, 1.0)) - 6.0
