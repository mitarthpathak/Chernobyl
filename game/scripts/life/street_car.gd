class_name StreetCar
extends AnimatableBody3D
## A car of the town: StreetTraffic drives it or parks it, MyCar lets the
## player drive it, LineFour is the bus nobody drives.
##
## The models are made in projects/07-traffic: sedan, wagon, pickup, hatch, van,
## tow truck, police car and bus, each with its own cabin. This node paints it,
## hangs the plates, seats a driver with both hands on the wheel, and shows
## what the car is doing: wheels roll and steer, the body dips when it brakes,
## the driver turns the wheel; brake lamps, turn signals, beacons, wipers in the
## rain, spray from a wet road, a cloud at the exhaust on a cold night.
##
## The node faces +z with its rear axle on the origin (+x is the driver's side):
## a car goes where its rear axle points, so that is the point a route is drawn for.

const DIR := "res://assets/cars/"
const AUDIO := "res://assets/cars/audio/"
## Half the width; of the cabin its length, its middle ahead of the rear axle, its foot and its roof.
const BUILD := {
	"sedan": [0.90, 1.9, 1.05, 0.92, 1.44], "cruiser": [0.90, 1.9, 1.05, 0.92, 1.44], "wagon": [0.90, 2.9, 0.62, 0.92, 1.44],
	"hatch": [0.84, 2.5, 0.72, 0.92, 1.42], "pickup": [0.93, 1.55, 1.42, 1.0, 1.56], "tow": [0.93, 1.55, 1.42, 1.0, 1.56],
	"van": [0.95, 4.35, 1.22, 0.92, 1.92],
}
const HORNS := {"sedan": ["horn_0", 1.0], "wagon": ["horn_1", 1.0], "pickup": ["horn_1", 0.86], "hatch": ["horn_0", 1.12], "van": ["horn_2", 0.95],
	"tow": ["horn_truck", 1.0], "cruiser": ["horn_2", 1.0], "bus": ["horn_bus", 0.82]}
const SWEEP := 82.0                  # degrees a wiper goes up the glass
const BLINK := 0.72                  # seconds of a turn signal, half of them lit
const SEEN := 110.0                  # metres: past this a car does without its small things

var kind := "sedan"
var driver: Node3D
var front := 0.0                     # metres from the rear axle to the bumpers
var back := 0.0
var half := 0.95
var wheelbase := 2.71
var radius := 0.318
var track := 0.72                    # a wheel's distance from the middle
var speed := 0.0                     # along the car, negative in reverse
var steer := 0.0
var braking := false
var lamps_on := false
var running := false                 # the engine
var signals := 0                     # 1 left, -1 right, 2 all four
var beacons := false                 # the light bar, the amber lamps of a man at work
var locked := false                  # it stands there with nobody in it: E tries the door
var stays := false                   # and never moves: rain falls on its roof (sky_heights.gd)
var muffle := 0.0                    # dB: how much of the engine the one at the wheel does not hear

var _who := []                       # name and sex of the driver
var _wheels := {}
var _rest := {}                      # wheel, wiper, helm, needle -> how it sat in the model
var _spin := 0.0
var _model: Node3D
var _body: Node3D
var _helm: Node3D
var _needle: Node3D
var _wipers: Array[Node3D] = []
var _leaves: Array[Node3D] = []      # the door of a bus
var _nod := 0.0
var _nod_speed := 0.0
var _last_speed := 0.0
var _lamps := {}                     # part -> its material, of this car alone
var _shine := {}                     # part -> how bright it is
var _beams: Array[Light3D] = []
var _behind: SpotLight3D             # the red on the road
var _hazard: Array[SpotLight3D] = []
var _turning: Array = []             # beacons: [part, lens in the body's axes, light, turns a second, where it is]
var _blink := 0.0
var _wipe := 0.0                     # 0 .. 1 is once up and down
var _wipe_wait := 0.0
var _stroke := false
var _helm_shown := INF
var _arms: Array = []                # the driver's: [upper arm, forearm, hand, knuckle, [joints of the fingers], side]
var _seated := {}                    # bone -> rotation of the arms as the clip sits
var _spray: CPUParticles3D
var _fumes: CPUParticles3D
var _engine: AudioStreamPlayer3D
var _roll: AudioStreamPlayer3D
var _horn: AudioStreamPlayer3D
var _exhaust := Vector3.ZERO
var _lamp_at := Vector3(0.6, 0.66, 0.0)
var _camera_far := INF
var _look := 0.0
var _tried := 0
var _alarm := 0.0                    # seconds it still wails


## `paint` colours it, `plate` is one of the four in the atlas, `who` sits at the wheel ("" = nobody),
## `option` is what only some of a kind have: "electric" or "bakery" van, "school" or "mill" bus.
func setup(which: String, paint: Color, plate: int, who := "", sex := "m", dirt := 0.7, option := "", rust := 0.0) -> void:
	kind = which
	collision_layer = 1
	collision_mask = 0
	sync_to_physics = false
	var scene := (load(DIR + kind + ".glb") as PackedScene).instantiate() as Node3D
	_model = Node3D.new()
	_model.name = "Model"
	_model.rotation.y = -PI / 2.0                 # the model faces +x
	add_child(_model)
	var rear: float = (scene.find_child("wheel_rl", true, false) as Node3D).position.x
	wheelbase = (scene.find_child("wheel_fl", true, false) as Node3D).position.x - rear
	radius = (scene.find_child("wheel_fl", true, false) as Node3D).position.y
	track = absf((scene.find_child("wheel_rl", true, false) as Node3D).position.z)
	var box := AABB()
	for child in scene.get_children():
		scene.remove_child(child)
		child.owner = null
		var label := String(child.name)
		if label.begins_with("opt_") and label != "opt_" + option:
			child.free()
			continue
		_model.add_child(child)
		(child as Node3D).position.x -= rear
		_rest[label] = (child as Node3D).basis
		if label.begins_with("wheel_"):
			_wheels[label] = child
		elif label.begins_with("wiper_"):
			_wipers.append(child)
		elif label.begins_with("leaf_"):
			_leaves.append(child)
		elif label == "helm":
			_helm = child
		elif label == "needle":
			_needle = child
		elif label == "body":
			_body = child
			box = (child as MeshInstance3D).get_aabb()
			box.position.x -= rear
	scene.free()
	for n: Node3D in _wipers + _leaves + [_helm, _needle]:
		if n:                                     # they ride on the body when it leans
			_model.remove_child(n)
			_body.add_child(n)
			n.position -= _body.position
	_exhaust = _place("at_exhaust")
	_lamp_at = _place("at_lamp")
	var two := "cruiser" if kind == "cruiser" else ("mill" if option == "mill" else "")
	for mesh: MeshInstance3D in _model.find_children("*", "MeshInstance3D", true, false):
		for s in mesh.mesh.get_surface_count():
			mesh.set_surface_override_material(s, _material(String(mesh.mesh.surface_get_material(s).resource_name), String(mesh.name), paint, plate, dirt, two, rust))
		mesh.visibility_range_end = 170.0 if mesh != _helm and mesh != _needle else 25.0
		mesh.visibility_range_end_margin = 10.0
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if mesh != _needle and not mesh in _wipers:
			var shade := MeshInstance3D.new()
			shade.name = "Shade"
			shade.mesh = CarLooks.shade(mesh.mesh)
			shade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
			shade.visibility_range_end = minf(mesh.visibility_range_end, 120.0)
			mesh.add_child(shade)
	front = box.end.x
	back = -box.position.x
	_solid(box.size.x, rear)
	_set_needle()
	_who = [who, sex]
	set_process(false)


func _ready() -> void:
	if _who and _who[0]:
		_seat(_who[0], _who[1])              # in the tree: only there does a skeleton follow its bones


## A marker of the model, in this node's axes.
func _place(marker: String) -> Vector3:
	var m := _model.find_child(marker, true, false) as Node3D
	return Vector3(-m.position.z, m.position.y, m.position.x) if m else Vector3.ZERO


func _material(part: String, of: String, paint: Color, plate: int, dirt: float, two: String, rust: float) -> Material:
	match part:
		"paint":
			return CarLooks.surface(part, paint, dirt, two, rust)
		"glass":
			return CarLooks.glass()
		"plate":
			return CarLooks.plate(plate)
		"sign":
			return CarLooks.lettering()
		"cloth":
			# green vinyl in a bus
			return CarLooks.surface(part, Color(0.055, 0.12, 0.07) if kind == "bus" else CarLooks.TINTS[part], dirt)
		"red" when not (kind == "cruiser" and of == "body") and of != "opt_school":
			return CarLooks.surface(part, CarLooks.TINTS[part], dirt)             # paint, not a lamp
	if CarLooks.SURFACES.has(part) and part != "red":
		return CarLooks.surface(part, CarLooks.TINTS[part], dirt, "", rust * 0.8 if part in ["steel", "chrome", "black"] else 0.0)
	if not _lamps.has(part):
		_lamps[part] = CarLooks.lamp("gauge" if part == "gauge" else part.trim_suffix("_l").trim_suffix("_r"))
		_shine[part] = 0.0
	return _lamps[part]


func _solid(length: float, rear: float) -> void:
	if kind == "bus":
		half = 1.18
		_bus(rear)
		return
	# two boxes stop the player and the shots: the lower body, and the cabin
	var b: Array = BUILD[kind]
	half = b[0]
	_box(Vector3(half * 2.0, 0.72, length - 0.1), Vector3(0, 0.58, (front - back) / 2.0))
	_box(Vector3(half * 2.0 - (0.38 if kind != "van" else 0.12), b[4] - b[3], b[1]), Vector3(0, (b[3] + b[4]) / 2.0, b[2]))
	if kind == "tow":
		_box(Vector3(1.7, 0.42, 1.75), Vector3(0, 1.12, 0.05))


func _box(size: Vector3, at: Vector3) -> void:
	var c := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = size
	c.shape = b
	c.position = at
	add_child(c)


## One can walk about in a bus: steps, floor, walls, benches. The numbers are those of projects/07-traffic/bus.py
## (x ahead, y to the left, z up).
func _bus(rear: float) -> void:
	var blocks := [
		[-4.55, -1.18, 0.30, 1.40, 1.18, 0.86], [1.40, -0.68, 0.30, 2.35, 1.18, 0.86], [2.12, -1.18, 0.30, 2.35, -0.68, 2.30],     # under the floor, beside the door
		[1.40, -1.17, 0.26, 2.12, -0.90, 0.36], [1.40, -0.905, 0.30, 2.12, -0.68, 0.61],                                            # two steps
		[-4.55, -1.18, 0.86, 1.40, -1.11, 2.40], [-4.55, 1.11, 0.86, 2.35, 1.18, 2.40], [-4.55, -1.18, 0.86, -4.47, 1.18, 2.60],     # walls
		[-4.55, -1.10, 2.78, 2.35, 1.10, 2.86], [2.02, -0.64, 0.86, 2.35, 1.18, 1.62], [2.28, -1.18, 1.60, 2.35, 1.18, 2.60],        # roof, dashboard, windscreen
		[2.35, -1.12, 0.50, 4.10, 1.12, 1.48], [-4.72, -1.16, 0.46, -4.55, 1.16, 0.70],                                              # hood, bumper
		[0.96, 0.38, 0.86, 1.42, 0.86, 1.35], [0.86, 0.38, 0.86, 0.98, 0.86, 1.88],                                                  # the driver's place
		[1.325, -1.12, 0.86, 1.355, -0.68, 1.44], [0.765, 0.35, 0.86, 0.795, 1.12, 1.48],
	]
	for i in 7:
		var x := -3.95 + 0.70 * i
		for s: float in [-1.0, 1.0]:
			var y0 := minf(s * 0.37, s * 1.12)
			blocks.append([x - 0.20, y0, 0.86, x + 0.21, y0 + 0.75, 1.29])
			blocks.append([x - 0.33, y0, 0.86, x - 0.19, y0 + 0.75, 1.82])
	for b: Array in blocks:
		_box(Vector3(b[4] - b[1], b[5] - b[2], b[3] - b[0]), Vector3((b[1] + b[4]) / 2.0, (b[2] + b[5]) / 2.0, (b[0] + b[3]) / 2.0 - rear))


## The door of a bus: 0 shut, 1 folded open.
func open_door(amount: float) -> void:
	for leaf in _leaves:
		var way := 1.0 if leaf.name == &"leaf_a" else -1.0
		leaf.basis = (_rest[String(leaf.name)] as Basis) * Basis(Vector3.UP, way * amount * deg_to_rad(86.0))


# --- The driver -------------------------------------------------------------------

func _seat(who: String, sex: String) -> void:
	driver = PersonBody.model(who)
	driver.name = "Driver"
	_body.add_child(driver)
	var seat := _model.find_child("at_seat", true, false) as Node3D
	var clips := PersonBody.clip_player(driver, sex)
	var bones := driver.get_node("Skeleton3D") as Skeleton3D
	clips.play("sit")
	clips.advance(0.0)
	clips.free()                                         # or it lays the clip over the hands again
	driver.basis = Basis(Vector3.UP, PI / 2.0)          # people face +z, the model +x
	var hips := bones.get_bone_global_pose(bones.find_bone("Bip01 Pelvis")).origin
	driver.position = seat.position - _body.position - driver.basis * hips
	for side: String in ["L", "R"]:
		var b := "Bip01 %s " % side
		var joints := []
		for finger in 5:
			for joint: String in ["", "1", "2"]:
				joints.append(bones.find_bone(b + "Finger%d%s" % [finger, joint]))
		_arms.append([bones.find_bone(b + "UpperArm"), bones.find_bone(b + "Forearm"), bones.find_bone(b + "Hand"), bones.find_bone(b + "Finger2"), joints,
			1.0 if side == "L" else -1.0])
	_take_wheel(bones)


## Both hands to the wheel, for good.
func _take_wheel(bones: Skeleton3D) -> void:
	for arm: Array in _arms:
		for i: int in arm.slice(0, 3):
			_seated[i] = bones.get_bone_pose_rotation(i)
	_hold_wheel(0.0, true)


## Hands at ten and two, and with the wheel as it turns: upper arm and forearm turn until they reach.
func _hold_wheel(angle: float, close := false) -> void:
	var bones := driver.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	for i: int in _seated:
		bones.set_bone_pose_rotation(i, _seated[i])
	var to_bones := (_body.global_transform.affine_inverse() * bones.global_transform).affine_inverse()
	var hub := to_bones * _helm.position
	var axle := (to_bones.basis * (_rest["helm"] as Basis).y).normalized()
	for arm: Array in _arms:
		var grip: Vector3 = hub + Basis(axle, angle) * Vector3(0.165 * arm[5], 0.085, -0.045)
		_reach(bones, arm, grip, Vector3(0.55 * arm[5], -1.0, -0.25), close)


## Two-bone reach: shoulder, elbow, wrist. `toward` is where the elbow points.
func _reach(bones: Skeleton3D, arm: Array, grip: Vector3, toward: Vector3, close: bool) -> void:
	var upper: int = arm[0]
	var lower: int = arm[1]
	var hand: int = arm[2]
	if upper < 0 or lower < 0 or hand < 0:
		return
	var fingers := Vector3(-0.18 * signf(toward.x), 0.88, 0.44).normalized()
	_limb(bones, upper, lower, hand, grip - fingers * 0.082 - Vector3(0, 0, 0.022), toward)        # the rim lies in the palm, not on the wrist
	var c := bones.get_bone_global_pose(hand).origin
	var knuckle: int = arm[3]
	if knuckle < 0:
		return
	_swing(bones, hand, bones.get_bone_global_pose(knuckle).origin - c, fingers)
	if not close:
		return
	# close the hand: each joint bends on, up over the rim and down behind it
	for k in arm[4].size():
		if arm[4][k] >= 0:                               # the first three are the thumb's
			_turn(bones, arm[4][k], Basis(Vector3.RIGHT, deg_to_rad(62.0)) if k > 2 else Basis(Vector3.UP, deg_to_rad(-14.0 * signf(toward.x))))


## Turn two bones until the joint after them is at `to`; the one between points `toward`.
func _limb(bones: Skeleton3D, upper: int, lower: int, end: int, to: Vector3, toward: Vector3) -> void:
	var a := bones.get_bone_global_pose(upper).origin
	var b := bones.get_bone_global_pose(lower).origin
	var c := bones.get_bone_global_pose(end).origin
	var l1 := a.distance_to(b)
	var l2 := b.distance_to(c)
	var d := clampf(a.distance_to(to), 0.05, (l1 + l2) * 0.995)
	var line := (to - a).normalized()
	var out := (toward - line * toward.dot(line)).normalized()
	var along := (l1 * l1 - l2 * l2 + d * d) / (2.0 * d)
	_swing(bones, upper, b - a, line * along + out * sqrt(maxf(l1 * l1 - along * along, 0.0)))
	b = bones.get_bone_global_pose(lower).origin
	c = bones.get_bone_global_pose(end).origin
	_swing(bones, lower, c - b, a + line * d - b)


func _swing(bones: Skeleton3D, i: int, from: Vector3, to: Vector3) -> void:
	_turn(bones, i, Basis(Quaternion(from.normalized(), to.normalized())))


func _turn(bones: Skeleton3D, i: int, by: Basis) -> void:
	var turned := by * bones.get_bone_global_pose(i).basis.orthonormalized()
	var parent := bones.get_bone_parent(i)
	var above := bones.get_bone_global_pose(parent).basis.orthonormalized() if parent >= 0 else Basis.IDENTITY
	bones.set_bone_pose_rotation(i, (above.inverse() * turned).get_rotation_quaternion())


# --- Lamps and sound ----------------------------------------------------------------

## Headlamps, engine and horn: only cars that drive have them.
func start(beams: bool) -> void:
	if _beams.is_empty():
		for s: float in [-1.0, 1.0]:
			var l := SpotLight3D.new()
			l.position = Vector3(s * absf(_lamp_at.x), _lamp_at.y + 0.04, front + 0.02)
			l.rotation = Vector3(deg_to_rad(-4.0), PI - s * 0.03, 0.0)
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
		_behind = _wash(Color(1.0, 0.05, 0.03), 4.5, Vector3(0, 0.62, -back - 0.05))
		_engine = _sound("diesel" if kind in ["bus", "tow"] else "idle", 5.0, 70.0, -60.0, true)
		_roll = _sound("tyres", 4.0, 55.0, -60.0, true)
		_horn = _sound(HORNS[kind][0], 12.0, 140.0, -2.0, false)
		_horn.pitch_scale = HORNS[kind][1]
	running = true
	set_process(true)
	set_lamps(beams)


## The coloured light a lamp throws on the road before or behind the car. Half a room of it: nothing goes back in.
func _wash(colour: Color, reach: float, at: Vector3) -> SpotLight3D:
	var l := SpotLight3D.new()
	l.spot_range = reach
	l.spot_attenuation = 1.2
	l.spot_angle = 88.0
	l.spot_angle_attenuation = 0.5
	l.rotation = Vector3(deg_to_rad(-12.0), PI if at.z > 0.0 else 0.0, 0.0)
	_weak(l, colour, at)
	return l


## All round, through the car itself as well.
func _omni(colour: Color, reach: float, at: Vector3) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.omni_range = reach
	l.omni_attenuation = 1.2
	_weak(l, colour, at)
	return l


func _weak(l: Light3D, colour: Color, at: Vector3) -> void:
	l.light_color = colour
	l.light_energy = 0.0
	l.light_specular = 0.0                           # or its own tail shows it as a dot
	l.light_volumetric_fog_energy = 1.8
	l.light_bake_mode = Light3D.BAKE_DISABLED
	l.distance_fade_enabled = true
	l.distance_fade_begin = 45.0
	l.distance_fade_length = 12.0
	l.position = at
	l.visible = false
	add_child(l)


func _sound(file: String, size: float, reach: float, db: float, around: bool) -> AudioStreamPlayer3D:
	var p := AudioStreamPlayer3D.new()
	if file == "tyres":
		var wav := (load(DIR + file + ".wav") as AudioStreamWAV).duplicate() as AudioStreamWAV
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_begin = 0
		wav.loop_end = int(wav.get_length() * wav.mix_rate)
		p.stream = wav
	else:
		var ogg := (load(AUDIO + file + ".ogg") as AudioStreamOggVorbis).duplicate() as AudioStreamOggVorbis
		ogg.loop = around
		p.stream = ogg
	p.unit_size = size
	p.max_distance = reach
	p.volume_db = db
	p.position = Vector3(0, 0.6, front - 0.8)
	p.doppler_tracking = AudioStreamPlayer3D.DOPPLER_TRACKING_PHYSICS_STEP
	if AudioServer.get_bus_index("FeelSFX") >= 0:
		p.bus = "FeelSFX"
	p.autoplay = around
	add_child(p)
	return p


func honk() -> void:
	if _horn == null:
		_horn = _sound(HORNS[kind][0], 12.0, 140.0, -2.0, false)
		_horn.pitch_scale = HORNS[kind][1]
	if not _horn.playing:
		_horn.play()


## A sound of its own, once: the door, the handbrake.
func hear(file: String, db := 0.0, at := Vector3(0.6, 0.9, 1.2), pitch := 1.0) -> void:
	var p := _sound(file, 4.0, 45.0, db, false)
	p.position = at
	p.pitch_scale = pitch
	p.finished.connect(p.queue_free)
	p.play()


# --- Somebody at the door (usable.gd) ---------------------------------------------------

func use_hint() -> String:
	return "try the door" if locked and _alarm <= 0.0 else ""


func use_reach() -> float:
	return 1.5


func use_at() -> Vector3:
	var cam := get_viewport().get_camera_3d()
	var side := signf(to_local(cam.global_position).x) if cam else 1.0
	return to_global(Vector3(side * half, 0.9, (BUILD[kind][2] if BUILD.has(kind) else 1.4)))


## Locked. The third time it minds.
func use(_player: Node3D) -> void:
	_tried += 1
	hear("locked", -4.0, to_local(use_at()))
	if _tried % 3 == 0 and kind in ["sedan", "hatch", "cruiser"]:
		_alarm = 13.0
		signal_to(2)


func set_lamps(on: bool) -> void:
	lamps_on = on
	for l in _beams:
		l.visible = on
	_show_lamps()


## Turn signals (1 left, -1 right, 2 all four): the yellow lamp in front, and behind the red one of that side.
func signal_to(side: int) -> void:
	if side == signals:
		return
	signals = side
	_blink = 0.0
	if side == 2 and _hazard.is_empty():
		_hazard = [_wash(Color(1.0, 0.45, 0.06), 6.5, Vector3(0, 0.75, front + 0.05)), _wash(Color(1.0, 0.45, 0.06), 6.5, Vector3(0, 0.75, -back - 0.05))]
	set_process(is_processing() or side != 0)
	_show_lamps()


## The beacons on the roof go round, or stand dark.
func set_beacons(on: bool) -> void:
	if on == beacons:
		return
	beacons = on
	if on and _turning.is_empty():
		_find_beacons()
	for t: Array in _turning:
		(t[2] as Light3D).visible = on
		_glow(t[0], 0.0)
	set_process(is_processing() or on)


## Every coloured lens on the roof has a mirror going round in it.
func _find_beacons() -> void:
	for mesh: MeshInstance3D in _model.find_children("*", "MeshInstance3D", true, false):
		if not mesh.name in [&"body", &"opt_electric"]:
			continue
		for s in mesh.mesh.get_surface_count():
			var part := String(mesh.mesh.surface_get_material(s).resource_name)
			if not part in ["red", "blue", "beacon"] or not _lamps.has(part):
				continue
			var box := AABB()
			var points: PackedVector3Array = mesh.mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]
			box.position = points[0]
			for p in points:
				box = box.expand(p)
			var at := box.get_center()
			var light := SpotLight3D.new()
			light.light_color = CarLooks.LAMPS[part][1]
			light.spot_range = 24.0
			light.spot_angle = 34.0
			light.spot_angle_attenuation = 0.8
			light.light_energy = 7.0
			light.light_volumetric_fog_energy = 3.0
			light.light_bake_mode = Light3D.BAKE_DISABLED
			light.distance_fade_enabled = true
			light.distance_fade_begin = 70.0
			light.distance_fade_length = 20.0
			light.position = at + Vector3(0, 0.02, 0)
			light.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF        # turned every frame
			mesh.add_child(light)
			_turning.append([part, at, light, 1.55 if part == "red" else (1.68 if part == "blue" else 1.15), _turning.size() * 0.37])


func _glow(part: String, energy: float) -> void:
	if _lamps.has(part) and absf(float(_shine[part]) - energy) > 0.004:
		_shine[part] = energy
		CarLooks.glow(_lamps[part], energy)


func _show_lamps() -> void:
	var lit := fposmod(_blink, BLINK) < BLINK * 0.5
	_glow("bulb", 5.0 if lamps_on else 0.0)
	_glow("gauge", 0.9 if lamps_on else 0.0)
	if _lamps.has("lens") and (float(_shine["lens"]) > 0.0) != lamps_on:
		# lit, the whole reflector glows behind the glass
		(_lamps["lens"] as StandardMaterial3D).albedo_color.a = 0.72 if lamps_on else 0.24
	_glow("lens", 3.0 if lamps_on else 0.0)
	_glow("reverse", 2.4 if speed < -0.05 else 0.0)
	var red := 3.0 if braking else (0.55 if lamps_on else 0.0)
	for side: Array in [["_l", 1], ["_r", -1]]:
		var flashing: bool = signals == side[1] or signals == 2
		_glow("amber" + side[0], (4.2 if lit else 0.0) if flashing else (0.7 if lamps_on else 0.0))
		_glow("tail" + side[0], (3.6 if lit else 0.0) if flashing and kind != "bus" else red)
	if _behind:
		_behind.light_energy = 0.85 if braking else 0.30
		_behind.visible = braking or lamps_on
	for l in _hazard:
		l.visible = signals == 2 and lit
		l.light_energy = 1.7


# --- What moves by itself ---------------------------------------------------------------

func _process(delta: float) -> void:
	_look -= delta
	if _look <= 0.0:
		_look = 0.3
		var cam := get_viewport().get_camera_3d()
		_camera_far = cam.global_position.distance_to(global_position) if cam else INF
		if _camera_far < SEEN:
			_weather()
	if signals != 0:
		var before := fposmod(_blink, BLINK) < BLINK * 0.5
		_blink += delta
		if before != (fposmod(_blink, BLINK) < BLINK * 0.5):
			_show_lamps()
			_ticked(not before)
	if _alarm > 0.0:
		_alarm -= delta
		if fposmod(_alarm, 0.9) > fposmod(_alarm + delta, 0.9):
			honk()
		if _alarm <= 0.0:
			signal_to(0)
	if _camera_far < SEEN:
		_wipe_glass(delta)
		if beacons:
			_go_round(delta)


## For the car one sits in: the relay clicks.
func _ticked(_on: bool) -> void:
	pass


func _go_round(delta: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	for t: Array in _turning:
		t[4] = fposmod(float(t[4]) + delta * float(t[3]), 1.0)
		var light: SpotLight3D = t[2]
		var way := Vector3(sin(float(t[4]) * TAU), -0.05, cos(float(t[4]) * TAU))
		light.basis = Basis.looking_at(way)
		var home := light.get_parent_node_3d()
		var eye := (home.global_basis.inverse() * (cam.global_position - home.global_transform * (t[1] as Vector3))).normalized()
		_glow(t[0], 0.5 + 9.0 * pow(maxf(eye.dot(way.normalized()), 0.0), 14.0))


## Rain or snow on the glass: now and then a stroke, or one after the other.
func _wipe_glass(delta: float) -> void:
	if _wipers.is_empty():
		return
	var fall := maxf(Climate.current.rain, Climate.current.snowing * 0.4) if Climate.current and running else 0.0
	if not _stroke:
		if fall < 0.03:
			return
		_wipe_wait -= delta
		if _wipe_wait > 0.0:
			return
		_stroke = true
		_stroked(0)
	var before := _wipe
	_wipe += delta / (1.05 if fall > 0.6 else 1.5)
	if before < 0.5 and _wipe >= 0.5:
		_stroked(1)
	if _wipe >= 1.0:
		_wipe = 0.0
		_stroke = false
		_wipe_wait = 0.0 if fall > 0.45 else lerpf(4.5, 0.6, fall / 0.45)
	var angle := deg_to_rad(SWEEP) * (0.5 - 0.5 * cos(_wipe * TAU))
	for w in _wipers:
		w.basis = (_rest[String(w.name)] as Basis) * Basis(Vector3.UP, angle)


func _stroked(_way: int) -> void:
	pass


## What a car does to the air: spray off a wet road, breath of the exhaust in the cold.
func _weather() -> void:
	var c := Climate.current
	if c == null:
		return
	var fast := absf(speed)
	var throws := running and c.wet > 0.25 and fast > 3.5 and _camera_far < 60.0
	if throws and _spray == null:
		_spray = Things.vapour(Color(1, 1, 1, 0.42), 1.6, 48, 0.85, 1.1)
		_spray.scale_amount_curve.set_point_value(0, 0.42)
		_spray.direction = Vector3(0, 0.75, 1.0)             # it follows the car for a moment, then hangs
		_spray.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		_spray.emission_box_extents = Vector3(half * 0.9, 0.05, 0.2)
		_spray.position = Vector3(0, 0.22, -back + 0.1)
		_spray.visibility_range_end = 70.0
		add_child(_spray)
	if _spray:
		_spray.emitting = throws
		_spray.initial_velocity_min = 0.3 + 0.10 * fast
		_spray.initial_velocity_max = 0.5 + 0.28 * fast
		if throws:
			Things.lit_like_fog(_spray)
	var smokes := running and c.breath() > 0.05 and _camera_far < 45.0 and fast < 4.5
	if smokes and _fumes == null:
		_fumes = Things.vapour(Color(1, 1, 1, 0.36), 0.85, 34, 1.7, 0.45)
		_fumes.scale_amount_curve.set_point_value(0, 0.30)
		_fumes.direction = Vector3(0, 0.55, -1.0)
		_fumes.position = _exhaust
		_fumes.visibility_range_end = 45.0
		add_child(_fumes)
	if _fumes:
		_fumes.emitting = smokes
		if smokes:
			Things.lit_like_fog(_fumes)


# --- Moving ---------------------------------------------------------------------------

func _set_needle() -> void:
	if _needle:
		var mph := clampf(absf(speed) * 2.237, 0.0, 84.0)
		_needle.basis = (_rest["needle"] as Basis) * Basis(Vector3.UP, deg_to_rad(220.0 - 260.0 * mph / 80.0))


## One physics step: the car went `metres` (negative: back) with this much lock.
func moved(metres: float, lock: float, delta: float) -> void:
	speed = metres / delta
	steer = move_toward(steer, lock, 1.1 * delta)
	_roll_wheels(metres)
	var pull := _lean(delta)
	if _camera_far < 40.0:
		_set_needle()
		if _helm and absf(steer - _helm_shown) > 0.006:
			# as far as two hands stay on it
			_helm_shown = steer
			var turn := clampf(steer * 2.1, -1.35, 1.35)
			_helm.basis = (_rest["helm"] as Basis) * Basis(Vector3.UP, turn)
			if driver:
				_hold_wheel(turn)
	_show_lamps()
	_hum(pull, delta)


func _roll_wheels(metres: float) -> void:
	_spin = fposmod(_spin + metres / radius, TAU)
	for n: String in _wheels:
		var turn := Basis(Vector3.UP, steer) if n.begins_with("wheel_f") else Basis.IDENTITY
		(_wheels[n] as Node3D).basis = turn * Basis(Vector3.BACK, -_spin) * (_rest[n] as Basis)


## The body leans on its springs: nose down under the brakes. Returns the pull, m/s2.
func _lean(delta: float) -> float:
	var pull := clampf((speed - _last_speed) / delta, -7.0, 4.0)
	_last_speed = speed
	_nod_speed += (-pull * 0.45 - _nod * 90.0 - _nod_speed * 9.0) * delta
	_nod += _nod_speed * delta
	_body.rotation.z = -_nod
	return pull


func _hum(pull: float, delta: float) -> void:
	if _engine == null:
		return
	# four gears between idle and 50 km/h: the note climbs, drops, climbs
	var fast := absf(speed)
	var gear := fposmod(fast, 4.2) / 4.2 if fast > 0.4 else 0.0
	var base: float = {"pickup": 0.86, "van": 0.92, "wagon": 0.95, "hatch": 1.12}.get(kind, 1.0)
	var note := base * (0.95 + 0.75 * gear + 0.045 * fast + (0.14 if pull > 0.6 else 0.0))
	_engine.pitch_scale = lerpf(_engine.pitch_scale, note, 1.0 - exp(-7.0 * delta))
	var loud := (-10.0 + 5.0 * clampf(fast / 6.0, 0.0, 1.0) + (2.5 if pull > 0.6 else 0.0)) if running else -60.0
	_engine.volume_db = lerpf(_engine.volume_db, loud - muffle, 1.0 - exp(-5.0 * delta))
	var wet := Climate.current.wet if Climate.current else 0.0
	_roll.volume_db = linear_to_db(clampf(fast / 9.0, 0.0005, 1.0)) - 6.0 + 4.0 * wet - muffle
	_roll.pitch_scale = 1.0 + 0.25 * wet
