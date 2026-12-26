class_name MyCar
extends StreetCar
## The player's own car, at the kerb before number 14: a small red hatchback
## that has stood out in the damp and does not start the first time.
##
## E gets in. From then on the keys are the car's (game_feel.gd hands them over):
## W and S gas and brake, A and D the wheel, Space the handbrake, H the horn, L or F
## the lamps, V the view from the seat or from behind, E out again. A gamepad has
## the triggers and the left stick.
##
## It is a car on four tyres and not on a rail: it goes where the front wheels
## point as long as the road holds, less in the wet, little in snow, and then it
## slides. Walls, trees and other cars stop it; the wheels feel for the ground,
## so it climbs a kerb and leans on a bank. Whoever drives it brakes for people.
##
## From the seat one sees the rain on the glass and the wipers clear it, hears the
## roof drum, the relay of the turn signal click, and one's own hands go round
## with the wheel.

static var at_wheel: MyCar           # the car the player sits in, null on foot

const PULL := 2.7                    # m/s2, from standing
const TOP := 15.5                    # m/s, about 35 mph
const REAR := 4.2
const LOCK := 0.58                   # radians the front wheels turn
const G := 9.8
const DRY := 0.92                    # grip
const WET := 0.62
const SNOW := 0.24
const EYE := Vector3(0.075, 0.085, 0.0)       # from the top of the neck to between the eyes: ahead, up
const CABIN := 1.9                   # metres round the eyes where no rain falls
const HINTS := [["W  S", "gas, brake"], ["A  D", "steer"], ["Space", "handbrake"], ["H", "horn"], ["L", "lamps"], ["V", "view"], ["E", "get out"]]

var traffic: StreetTraffic
var drive: StreetTraffic.Drive       # what the traffic and the people see of it
var player: CharacterBody3D
var velocity := Vector3.ZERO
var inside := true                   # seen from the seat, or from behind
var told := {}                       # a test at the wheel: {"gas": 1.0, "turn": 0.2, "hand": false}
var knocks := 0                      # what it ran into (the self-test asks)
var slip := 0.0                      # m/s sideways

var _yaw := 0.0
var _tilt := Vector2.ZERO            # nose up, left side up
var _ground_shut := {}               # what WalkMap.block gave back
var _busy := false                   # getting in or out
var _sitting := 0                    # which time in the car this is: what waits for the engine asks it
var _warm := false                   # it has run today
var _leaving := false
var _lit := false                    # the player's own wish for the lamps
var _camera: Camera3D
var _look_at := Vector2.ZERO         # yaw and pitch of the head
var _look_still := 0.0
var _chase_yaw := 0.0
var _eye := Vector3.ZERO             # in the body's axes
var _bones: Skeleton3D
var _head := -1
var _glass: ShaderMaterial
var _panes: Array = []               # [mesh, surface]
var _rested := 100.0                 # seconds since the wipers' last stroke
var _rested_before := 100.0
var _water := 0.0
var _white := 0.0
var _cab: AudioStreamPlayer
var _drum: AudioStreamPlayer
var _hiss: AudioStreamPlayer
var _skid: AudioStreamPlayer3D
var _crackle := 0.0
var _hint: HBoxContainer
var _hint_left := 0.0
var _thud := 0.0                     # seconds until the next may be heard
var _winding := 0.0                  # seconds the wheel is held over
var _lag := Vector3.ZERO             # the head, behind the car's own jolts
var _pushed := 0.0
var _dials: OmniLight3D


## At the kerb, with nobody in it. StreetTraffic calls this when it has put it down.
func stand() -> void:
	_yaw = rotation.y
	collision_mask = 1                   # the world stops it; cones and cans it pushes
	drive = StreetTraffic.Drive.new()
	drive.car = self
	traffic.everyone.append(drive)
	add_to_group(Usable.GROUP)
	_ground_shut = traffic.block(self)
	for mesh: MeshInstance3D in _model.find_children("*", "MeshInstance3D", true, false):
		for s in mesh.mesh.get_surface_count():
			if String(mesh.mesh.surface_get_material(s).resource_name) == "glass":
				_panes.append([mesh, s])


func _exit_tree() -> void:
	if at_wheel == self:
		at_wheel = null


# --- In and out ---------------------------------------------------------------------------

func use_hint() -> String:
	return "" if at_wheel or _busy else "get in the car"


func use(who: Node3D) -> void:
	if _busy or at_wheel or not who is CharacterBody3D:
		return
	_busy = true
	hear("door_open", -3.0, to_local(use_at()))
	who.set("input_locked", true)
	await _fade(1.0, 0.28)
	who.set("input_locked", false)
	get_in(who as CharacterBody3D)
	hear("door_shut", -2.0, Vector3(0.6, 0.8, 0.9))
	await _seconds(0.22)
	_fade(0.0, 0.5)
	_busy = false


## In the seat, at once.
func get_in(who: CharacterBody3D) -> void:
	player = who
	at_wheel = self
	_sitting += 1
	_leaving = false
	var map := WalkMap.walk_map()
	if map:
		map.unblock(_ground_shut)
	_hold_player()
	_furnish()
	driver.visible = true
	_look_at = Vector2.ZERO
	_chase_yaw = _yaw
	set_view(inside)
	_camera.make_current()
	_show_hints()
	set_process(true)
	_turn_key(_sitting)


## The key. Cold, it turns over for a while and dies; the second time it catches.
func _turn_key(time_: int) -> void:
	await _seconds(0.55)
	if not _warm:
		if time_ != _sitting or at_wheel != self:
			return
		hear("start_fail", 0.0, Vector3(0.3, 0.7, front - 0.7))
		_shudder(1.5)
		await _seconds(2.45)
	if time_ != _sitting or at_wheel != self:
		return
	hear("start", 0.0, Vector3(0.3, 0.7, front - 0.7))
	_shudder(1.6)
	await _seconds(1.55)
	if time_ != _sitting or at_wheel != self:
		return
	_warm = true
	start(false)
	muffle = 9.0 if inside else 0.0
	_lit = _dark()
	set_lamps(_lit)
	hear("handbrake_off", -8.0, Vector3(0.1, 0.7, 1.1))


func _shudder(_long: float) -> void:
	_nod_speed += 0.12


## Out on the side where there is room; `false` when there is none. From a moving car
## one gets out when it has stopped.
func leave() -> bool:
	if at_wheel != self or _busy:
		return false
	if velocity.length() > 0.4:
		_leaving = true
		return true
	_leaving = false
	var spot := _way_out()
	if spot == Vector3.INF:
		hear("locked", -6.0)
		return false
	_busy = true
	hear("handbrake_on", -6.0, Vector3(0.1, 0.7, 1.1))
	if running:
		hear("stop", -2.0, Vector3(0.3, 0.7, front - 0.7))
	_stop_engine()
	await _seconds(0.45)
	hear("door_open", -3.0)
	await _fade(1.0, 0.28)
	get_out(spot)
	hear("door_shut", -1.0)
	await _seconds(0.12)
	_fade(0.0, 0.45)
	_busy = false
	return true


## On one's feet at `spot`, at once.
func get_out(spot: Vector3) -> void:
	_stop_engine()
	at_wheel = null
	_sitting += 1
	velocity = Vector3.ZERO
	drive.v = 0.0
	speed = 0.0
	signal_to(0)
	_ground_shut = traffic.block(self)
	_glaze(false)
	_dials.visible = false
	driver.visible = false
	if _hint:
		_hint.visible = false
	for p: Node in [_cab, _drum, _hiss, _skid]:
		p.call("stop")
	if Climate.current:
		Climate.current.cabin = 0.0
	player.global_position = spot
	player.velocity = Vector3.ZERO
	player.call("face", _yaw + PI)
	player.visible = true
	player.process_mode = Node.PROCESS_MODE_INHERIT
	player.set_physics_process(true)
	player.set_process_unhandled_input(true)
	player.reset_physics_interpolation()
	(player.get("camera") as Camera3D).make_current()


func _stop_engine() -> void:
	running = false
	braking = false
	set_lamps(false)
	_show_lamps()


## A place to stand beside the car: the driver's side first, the roof last.
func _way_out() -> Vector3:
	var shape := CapsuleShape3D.new()
	shape.radius = 0.30
	shape.height = 1.7
	var space := get_world_3d().direct_space_state
	var side := half + 0.42
	for at: Vector3 in [Vector3(side, 0, 1.0), Vector3(side, 0, 0.1), Vector3(-side, 0, 1.0), Vector3(-side, 0, 0.1), Vector3(side + 0.3, 0, 1.9),
			Vector3(0, 0, -back - 0.55), Vector3(0, 0, front + 0.55), Vector3(0, 1.5, 0.9)]:
		var from := to_global(Vector3(at.x, maxf(at.y, 0.0) + 1.0, at.z))
		var ray := PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 2.2, 1)
		if at.y < 1.0:
			ray.exclude = [get_rid()]
			# nothing between the door and there
			var door := PhysicsRayQueryParameters3D.create(to_global(Vector3(clampf(at.x, -half + 0.1, half - 0.1), 1.0, clampf(at.z, -back + 0.1, front - 0.1))), from, 1)
			door.exclude = [get_rid()]
			if not space.intersect_ray(door).is_empty():
				continue
		var hit := space.intersect_ray(ray)
		if hit.is_empty() or (hit["normal"] as Vector3).y < 0.7:
			continue
		var feet: Vector3 = hit["position"]
		var q := PhysicsShapeQueryParameters3D.new()
		q.shape = shape
		q.transform = Transform3D(Basis(), feet + Vector3(0, 0.95, 0))
		q.collision_mask = 1 | Townsperson.LAYER
		if space.intersect_shape(q, 1).is_empty():
			return feet + Vector3(0, 0.03, 0)
	return Vector3.INF


## The player is in here now: unseen, untouched, and going along. (F6, the free
## camera, wakes the player up when it is put away.)
func _hold_player() -> void:
	if player.is_physics_processing() or player.visible:
		player.visible = false
		player.set_physics_process(false)
		player.set_process_unhandled_input(false)
		player.process_mode = Node.PROCESS_MODE_DISABLED
		player.velocity = Vector3.ZERO
	player.global_position = to_global(Vector3(0.37, 0.30, 0.9))
	if _camera and get_viewport().get_camera_3d() == player.get("camera"):
		_camera.make_current()


func _seconds(s: float) -> void:
	await get_tree().create_timer(s, false).timeout


func _fade(to: float, seconds: float) -> void:
	var main := get_tree().current_scene
	var feel := main.get_node_or_null("GameFeel") if main else null
	var hud: FeelHud = feel.get("hud") if feel else null
	if hud and told.is_empty():
		await hud.fade_to(to, seconds).finished


func _dark() -> bool:
	var main := get_tree().current_scene
	var presets := main.get_node_or_null("LightingPresets") if main else null
	if presets == null:
		return false
	var h: float = presets.get("time_hours")
	return h < 7.0 or h > 17.5 or not String(presets.get("weather")) in ["clear", "normal", "windy"]


# --- What is in it only while one sits there ------------------------------------------------

func _furnish() -> void:
	if driver:
		return
	_camera = Camera3D.new()
	_camera.name = "CarCamera"
	_camera.near = 0.04
	_camera.top_level = true
	_camera.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF        # set every frame
	add_child(_camera)
	_seat_player()
	_glass = ShaderMaterial.new()
	_glass.shader = load("res://scripts/life/car_glass.gdshader")
	for w in _wipers:
		_glass.set_shader_parameter("pivot_l" if w.name == &"wiper_l" else "pivot_r", w.position)
	_glass.set_shader_parameter("sweep", deg_to_rad(SWEEP))
	_cab = _loop("inside")
	_drum = _loop("roof_rain")
	_hiss = _loop("radio")
	_dials = OmniLight3D.new()                                  # what the lit dials leave on the hands
	_dials.light_color = Color(1.0, 0.78, 0.42)
	_dials.light_energy = 0.05
	_dials.omni_range = 0.85
	_dials.light_specular = 0.0                                 # or every drop on the glass shines with it
	_dials.light_volumetric_fog_energy = 0.0
	_dials.light_bake_mode = Light3D.BAKE_DISABLED
	_dials.position = _helm.position + Vector3(0.06, 0.03, 0.0)
	_dials.visible = false
	_body.add_child(_dials)
	_skid = _sound("skid", 6.0, 70.0, -60.0, true)
	_skid.position = Vector3(0, 0.1, 0.4)
	_build_hints()


func _loop(file: String) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	var ogg := (load(AUDIO + file + ".ogg") as AudioStreamOggVorbis).duplicate() as AudioStreamOggVorbis
	ogg.loop = true
	p.stream = ogg
	p.volume_db = -60.0
	if AudioServer.get_bus_index("FeelSFX") >= 0:
		p.bus = "FeelSFX"
	add_child(p)
	return p


## The player's body in the seat: back against it, feet at the pedals, hands on the wheel.
func _seat_player() -> void:
	driver = (load("res://assets/character/millworker.glb") as PackedScene).instantiate() as Node3D
	driver.name = "Driver"
	_body.add_child(driver)
	CharacterLook.apply(driver, false)
	var sling := driver.find_child("ShoulderSling", true, false) as Node3D
	if sling:
		sling.hide()
	_bones = driver.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	var bones := _bones
	_head = bones.find_bone("mixamorig_Head")
	driver.basis = Basis(Vector3.UP, PI / 2.0)                  # it faces +z, the model +x
	var seat := (_model.find_child("at_seat", true, false) as Node3D).position - _body.position
	var hips := bones.get_bone_global_rest(_bone("Hips")).origin
	driver.position = seat - driver.basis * hips
	_turn(bones, _bone("Hips"), Basis(Vector3.RIGHT, deg_to_rad(-19.0)))
	_turn(bones, _bone("Spine1"), Basis(Vector3.RIGHT, deg_to_rad(7.0)))
	_turn(bones, _bone("Neck"), Basis(Vector3.RIGHT, deg_to_rad(9.0)))
	for side: String in ["Left", "Right"]:
		var s := 1.0 if side == "Left" else -1.0
		var foot := _bone(side + "Foot")
		_limb(bones, _bone(side + "UpLeg"), _bone(side + "Leg"), foot, hips + Vector3(0.12 * s, -0.10, 0.76 if s > 0.0 else 0.72), Vector3(0.30 * s, 1.0, 0.2))
		_swing(bones, foot, bones.get_bone_global_pose(_bone(side + "ToeBase")).origin - bones.get_bone_global_pose(foot).origin, Vector3(0.10 * s, 0.30, 0.95))
		var joints := []
		for finger: String in ["Thumb", "Index", "Middle", "Ring", "Pinky"]:
			for joint in 3:
				joints.append(_bone("%sHand%s%d" % [side, finger, joint + 1]))
		_arms.append([_bone(side + "Arm"), _bone(side + "ForeArm"), _bone(side + "Hand"), _bone(side + "HandMiddle1"), joints, s])
	_take_wheel(bones)
	_eye = driver.transform * bones.get_bone_global_pose(_head).origin + EYE


func _bone(what: String) -> int:
	return _bones.find_bone("mixamorig_" + what)


func set_view(from_seat: bool) -> void:
	inside = from_seat
	_look_at = Vector2.ZERO
	_chase_yaw = _yaw
	_bones.set_bone_pose_scale(_head, Vector3.ONE * (0.001 if inside else 1.0))
	muffle = 9.0 if inside and running else 0.0
	_glaze(inside)


## The glass that knows rain is only there for whoever looks through it.
func _glaze(on: bool) -> void:
	for pane: Array in _panes:
		(pane[0] as MeshInstance3D).set_surface_override_material(pane[1], _glass if on else CarLooks.glass())


func _build_hints() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 3
	add_child(layer)
	_hint = HBoxContainer.new()
	_hint.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_hint.offset_left = -620
	_hint.offset_right = 620
	_hint.offset_top = -74
	_hint.offset_bottom = -44
	_hint.alignment = BoxContainer.ALIGNMENT_CENTER
	_hint.add_theme_constant_override("separation", 9)
	_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(_hint)
	for h: Array in HINTS:
		for i in 2:
			var l := Label.new()
			l.text = h[i] + ("     " if i == 1 else "")
			l.add_theme_font_size_override("font_size", 17)
			l.add_theme_color_override("font_color", Color(0.95, 0.82, 0.55) if i == 0 else Color(0.88, 0.86, 0.80))
			l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
			l.add_theme_constant_override("outline_size", 5)
			l.mouse_filter = Control.MOUSE_FILTER_IGNORE
			_hint.add_child(l)


func _show_hints() -> void:
	_hint_left = 14.0
	_hint.visible = true
	_hint.modulate.a = 0.0


# --- Keys ---------------------------------------------------------------------------------

## The player's hands are on this wheel and not in a menu or on the free camera.
func _in_control() -> bool:
	return at_wheel == self and not _busy and get_viewport().get_camera_3d() == _camera and not player.get("input_locked")


## game_feel.gd asks this first while somebody sits here. True: it was for the car.
func key(event: InputEvent, sensitivity: float, inverted: bool) -> bool:
	if not _in_control():
		return false
	if event is InputEventMouseMotion:
		if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			return false
		var m := (event as InputEventMouseMotion).relative * sensitivity
		_turn_head(-m.x, m.y if inverted else -m.y)
		return true
	if event is InputEventMouseButton:
		if event.is_pressed() and (event as InputEventMouseButton).button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		return true
	if event.is_action("interact"):
		if event.is_pressed() and not event.is_echo():
			leave()
		return true
	if event.is_action("toggle_view"):
		if event.is_pressed() and not event.is_echo():
			set_view(not inside)
		return true
	if event.is_action("flashlight") or _is_key(event, KEY_L):
		if event.is_pressed() and not event.is_echo() and running:
			_lit = not _lit
			set_lamps(_lit)
			hear("tick", -14.0, Vector3(0.5, 0.9, 1.7), 0.8)
		return true
	if _is_key(event, KEY_H) or (event is InputEventJoypadButton and (event as InputEventJoypadButton).button_index == JOY_BUTTON_LEFT_STICK):
		if event.is_pressed() and not event.is_echo():
			honk()
			if traffic:
				traffic.honked(self)
		return true
	# what a hand on the wheel cannot do
	return event.is_action("toggle_weapon") or event.is_action("jump") or event.is_action("run")


func _is_key(event: InputEvent, code: Key) -> bool:
	return event is InputEventKey and (event as InputEventKey).physical_keycode == code


func _turn_head(by_yaw: float, by_pitch: float) -> void:
	_look_still = 0.0
	if inside:
		_look_at.x = clampf(_look_at.x + by_yaw, -2.5, 2.5)
		_look_at.y = clampf(_look_at.y + by_pitch, -0.95, 0.75)
	else:
		_look_at.x = wrapf(_look_at.x + by_yaw, -PI, PI)
		_look_at.y = clampf(_look_at.y + by_pitch, -0.9, 0.35)


# --- Driving --------------------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	if at_wheel != self:
		return
	_hold_player()
	var gas := 0.0
	var turn := 0.0
	var hand := _leaving
	if not told.is_empty():
		gas = told.get("gas", 0.0)
		turn = told.get("turn", 0.0)
		hand = told.get("hand", false)
	elif _in_control():
		gas = clampf(Input.get_axis("move_back", "move_forward") + Input.get_joy_axis(0, JOY_AXIS_TRIGGER_RIGHT) - Input.get_joy_axis(0, JOY_AXIS_TRIGGER_LEFT), -1.0, 1.0)
		turn = Input.get_axis("move_right", "move_left")
		hand = hand or Input.is_action_pressed("jump")
	elif velocity.length() > 0.1:
		hand = true                             # nobody steers: it stops
	if _leaving:
		gas = 0.0
		if velocity.length() < 0.3:
			leave()
	step(gas, turn, hand, delta)


## How well the tyres hold: dry, wet, white.
func _grip() -> float:
	var c := Climate.current
	return lerpf(lerpf(DRY, WET, c.wet), SNOW, smoothstep(0.1, 0.8, c.snow)) if c else DRY


## One physics step at the wheel.
func step(gas: float, turn: float, hand: bool, delta: float) -> void:
	var ahead := Vector3(sin(_yaw), 0.0, cos(_yaw))
	var left := Vector3(ahead.z, 0.0, -ahead.x)
	var hold := _grip()
	var u := velocity.dot(ahead)
	# the wheel: quick at a walk, slow and a little way only at speed
	var most := minf(LOCK, atan(wheelbase * DRY * G * 0.92 / maxf(u * u, 0.01)))
	var quick := lerpf(1.7, 0.85, clampf(absf(u) / TOP, 0.0, 1.0)) * (1.5 if turn * steer < 0.0 or absf(turn) < 0.05 else 1.0)
	steer = move_toward(steer, turn * most, quick * delta)
	# gas and brakes
	var before := u
	var best := hold * G                                      # nothing pulls or stops better than the tyres hold
	braking = false
	if hand:
		u = move_toward(u, 0.0, minf(4.6, best * 0.6) * delta)
		braking = _leaving
	elif gas > 0.05 and u > -0.3:
		if running:
			u = minf(u + minf(PULL * gas * (1.15 - pow(maxf(u, 0.0) / TOP, 2.0) * 1.15), best * 0.5) * delta, maxf(TOP, u))
	elif gas < -0.05 and u < 0.3:
		if running:
			u = maxf(u + maxf(1.9 * gas, -best * 0.5) * delta, minf(-REAR, u))
	elif absf(gas) > 0.05:
		braking = true
		u = move_toward(u, 0.0, minf(7.4 * absf(gas), best * 0.85) * delta)
	else:
		u = move_toward(u, 0.0, (0.45 + 0.05 * absf(u)) * delta)
	var clear := _somebody_ahead(u)
	var safe := sqrt(2.0 * minf(7.4, best * 0.85) * maxf(clear - 0.6, 0.0))
	if absf(u) > safe:
		u = move_toward(u, signf(u) * safe, best * 0.95 * delta)
		braking = true
	velocity += ahead * (u - before)
	# round: as the wheels point, as far as they hold
	var rate := u * tan(steer) / wheelbase
	var limit := hold * G / maxf(absf(u), 0.5)
	if hand and absf(u) > 3.0:
		rate *= 1.7
		limit *= 1.6
	rate = clampf(rate, -limit, limit)
	_yaw = wrapf(_yaw + rate * delta, -PI, PI)
	ahead = Vector3(sin(_yaw), 0.0, cos(_yaw))
	left = Vector3(ahead.z, 0.0, -ahead.x)
	slip = velocity.dot(left)
	velocity -= left * (slip - move_toward(slip, 0.0, hold * G * (0.42 if hand else 1.02) * delta))
	if velocity.length() < 0.03 and absf(gas) < 0.05:
		velocity = Vector3.ZERO
	var was := global_position
	_roll_on(delta)
	_find_ground(delta, was)
	var gone := (global_position - was).dot(ahead)
	moved(gone, steer, delta)
	_body.rotation.x = lerp_angle(_body.rotation.x, clampf(rate * u * 0.0085, -0.07, 0.07), 1.0 - exp(-6.0 * delta))
	drive.v = absf(speed)
	_signal(turn, delta)
	_tyres(hand, u)


## Over the ground until something stands in the way; then along it, or not at all.
func _roll_on(delta: float) -> void:
	_thud -= delta
	global_basis = _stance()
	var motion := velocity * delta
	for bounce in 3:
		if motion.length() < 0.0001:
			break
		var hit := move_and_collide(motion, false, 0.01)
		if hit == null:
			break
		var n := hit.get_normal()
		var flat := Vector3(n.x, 0.0, n.z)
		if flat.length() < 0.35:                       # the road itself, under the bumper
			global_position += Vector3(motion.x, 0.02, motion.z)
			break
		flat = flat.normalized()
		var against := -velocity.dot(flat)
		if against > 0.0:
			_ran_into(hit.get_collider(), against, hit.get_position())
			velocity += flat * against * 1.04
			velocity *= 1.0 - clampf(against * 0.06, 0.0, 0.5)
		motion = hit.get_remainder()
		motion += flat * maxf(-motion.dot(flat), 0.0)


func _stance() -> Basis:
	return Basis(Vector3.UP, _yaw) * Basis(Vector3.RIGHT, -_tilt.x) * Basis(Vector3.BACK, _tilt.y)


func _ran_into(what: Object, against: float, at: Vector3) -> void:
	if against < 0.7 or _thud > 0.0:
		return
	_thud = 0.35
	knocks += 1
	hear("bump", clampf(-13.0 + against * 2.4, -13.0, 3.0), to_local(at), randf_range(0.85, 1.1))
	_nod_speed += clampf(against * 0.10, 0.0, 0.9)
	_lag += Vector3(clampf(against * 0.012, 0.0, 0.10), 0.0, 0.0)
	var main := get_tree().current_scene
	var feel := main.get_node_or_null("GameFeel") if main else null
	if feel:
		feel.call("add_trauma", clampf(against * 0.09, 0.0, 0.8))
	if what is StreetCar and what != self:
		var other := what as StreetCar
		other._nod_speed += clampf(against * 0.12, 0.0, 0.8)
		if other.driver:
			other.honk()
		elif against > 2.0 and other.locked and other.kind in ["sedan", "hatch", "cruiser"]:
			other._alarm = 13.0
			other.signal_to(2)


## The four wheels feel for the ground; the car stands on them.
func _find_ground(delta: float, was: Vector3) -> void:
	var space := get_world_3d().direct_space_state
	var track := half - 0.14
	var level := Basis(Vector3.UP, _yaw)
	var feet := PackedFloat32Array()
	var skip: Array[RID] = [get_rid()]
	for at: Vector2 in [Vector2(track, 0.0), Vector2(-track, 0.0), Vector2(track, wheelbase), Vector2(-track, wheelbase)]:
		var from := global_position + level * Vector3(at.x, 0.0, at.y)
		from.y = global_position.y + sin(_tilt.x) * at.y + 0.62
		var q := PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 2.0, 1)
		q.exclude = skip
		var hit := space.intersect_ray(q)
		if hit.is_empty():
			# the end of the world, or a hole: no further
			global_position = was
			velocity = Vector3.ZERO
			return
		feet.append((hit["position"] as Vector3).y)
	var rear := (feet[0] + feet[1]) / 2.0
	var fore := (feet[2] + feet[3]) / 2.0
	var stand_ := (feet[0] + feet[2] - feet[1] - feet[3]) / 2.0
	var soft := 1.0 - exp(-(16.0 if velocity.length() > 0.5 else 30.0) * delta)
	var hop := fore - (global_position.y + sin(_tilt.x) * wheelbase)
	if absf(hop) > 0.07 and _thud <= 0.0 and velocity.length() > 1.5:
		_thud = 0.3                                    # up a kerb
		hear("bump", -20.0 + minf(velocity.length(), 8.0), Vector3(0, 0.2, wheelbase), 1.25)
		_nod_speed -= 0.35 * signf(hop)
	global_position.y = lerpf(global_position.y, rear, soft)
	_tilt.x = lerpf(_tilt.x, clampf(atan2(fore - rear, wheelbase), -0.35, 0.35), soft)
	_tilt.y = lerpf(_tilt.y, clampf(atan2(stand_, track * 2.0), -0.30, 0.30), soft)
	global_basis = _stance()


## Metres to whoever is before the bumper: nobody in this town is run over.
func _somebody_ahead(u: float) -> float:
	if absf(u) < 0.4:
		return 100.0
	var way := signf(u)
	var reach := u * u / (2.0 * minf(7.4, _grip() * G * 0.85)) + absf(u) * 0.25 + 1.6
	var bend := tan(steer) / wheelbase
	var best := 100.0
	for group: String in ["townsfolk", "animals"]:
		for p: Node3D in get_tree().get_nodes_in_group(group):
			if not p.visible or absf(p.global_position.y - global_position.y) > 1.5:
				continue
			var at := to_local(p.global_position)
			var gap := at.z - front if way > 0.0 else -back - at.z
			if gap < -0.9 or gap > reach:
				continue
			if absf(at.x - bend * at.z * at.z * 0.5) < half + 0.42:
				best = minf(best, maxf(gap - 0.25, 0.0))
				if group == "townsfolk" and absf(u) > 2.5:
					p.call("jump_aside", self)
	return best


## The indicator, as people use it: it comes on when the wheel goes over, and off behind the bend.
func _signal(turn: float, delta: float) -> void:
	if not running or absf(speed) > 9.0 or speed < -0.2:
		signal_to(0)
		_winding = 0.0
		return
	if absf(turn) > 0.5 and absf(steer) > 0.16 and speed > 0.8:
		_winding += delta
		if _winding > 0.22:
			signal_to(1 if turn > 0.0 else -1)
	elif absf(steer) < 0.06:
		_winding = 0.0
		signal_to(0)


func _tyres(hand: bool, u: float) -> void:
	var c := Climate.current
	var dry := 1.0 - clampf((c.wet * 0.5 + c.snow * 1.4) if c else 0.0, 0.0, 1.0)
	var loud := clampf((absf(slip) - 0.8) / 3.0, 0.0, 1.0)
	if (hand and absf(u) > 1.0) or (braking and absf(u) > 6.0 and _last_speed - speed > 0.1):
		loud = maxf(loud, clampf(absf(u) / 9.0, 0.0, 0.8))
	loud *= dry
	_skid.volume_db = linear_to_db(maxf(loud, 0.0008)) - 5.0
	_skid.pitch_scale = 0.9 + 0.12 * clampf(absf(u) / TOP, 0.0, 1.0)


# --- What one sees and hears from the seat -----------------------------------------------------

func _process(delta: float) -> void:
	super(delta)
	if at_wheel != self:
		return
	_place_camera(delta)
	_sounds(delta)
	_wet_glass(delta)
	_dials.visible = lamps_on and inside
	if _hint_left > 0.0:
		_hint_left -= delta
		_hint.modulate.a = clampf(minf(_hint_left, 14.0 - _hint_left) / 0.8, 0.0, 1.0)
		_hint.visible = _hint_left > 0.0
	if Climate.current:
		Climate.current.cabin = CABIN if inside and get_viewport().get_camera_3d() == _camera else 0.0


func _place_camera(delta: float) -> void:
	if not Input.get_connected_joypads().is_empty() and _in_control():
		var stick := Vector2(Input.get_joy_axis(0, JOY_AXIS_RIGHT_X), Input.get_joy_axis(0, JOY_AXIS_RIGHT_Y))
		if stick.length() > 0.15:
			_turn_head(-stick.x * 2.4 * delta, -stick.y * 1.8 * delta)
	_look_still += delta
	if _look_still > (1.6 if not inside else 2.6) and absf(speed) > 2.0:
		_look_at = _look_at.lerp(Vector2.ZERO, 1.0 - exp(-2.2 * delta))              # eyes back on the road
	var car := get_global_transform_interpolated()
	if inside:
		var body := _body.get_global_transform_interpolated()
		_lag = _lag.lerp(Vector3.ZERO, 1.0 - exp(-7.0 * delta))
		# engine and road come through the seat
		var t := Time.get_ticks_msec() * 0.001
		var shake := (0.0006 if running else 0.0) + 0.00018 * minf(absf(speed), 12.0)
		var jitter := Vector3(0.0, sin(t * 71.0) * shake + sin(t * 23.0) * shake * 0.8, sin(t * 47.0) * shake * 0.5)
		var round_ := clampf(absf(_look_at.x) - 0.9, 0.0, 1.6)
		var lean := Vector3(0.05 * round_, 0.0, signf(-_look_at.x) * 0.10 * round_)
		_camera.fov = 74.0
		_camera.global_transform = Transform3D(
			body.basis.orthonormalized() * Basis(Vector3.UP, -PI / 2.0 + _look_at.x) * Basis(Vector3.RIGHT, _look_at.y - 0.035),
			body * (_eye + jitter + lean + _lag))
		return
	# behind, a little late in the bends
	_chase_yaw = lerp_angle(_chase_yaw, _yaw if speed > -0.8 else _yaw, 1.0 - exp(-(2.2 + 0.16 * absf(speed)) * delta))
	var view := Basis(Vector3.UP, _chase_yaw + PI + _look_at.x) * Basis(Vector3.RIGHT, _look_at.y - 0.20)
	var from := car.origin + Vector3(0, 1.35, 0) + Vector3(sin(_yaw), 0, cos(_yaw)) * (front - back) * 0.5
	var far := 5.0 + 0.05 * absf(speed)
	var ray := PhysicsRayQueryParameters3D.create(from, from + view.z * (far + 0.25), 1)
	ray.exclude = [get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(ray)
	if not hit.is_empty():
		far = maxf(from.distance_to(hit["position"]) - 0.25, 1.1)
	_pushed = minf(far, lerpf(_pushed, far, 1.0 - exp(-3.0 * delta))) if _pushed > 0.0 else far
	_camera.fov = 68.0 + 0.45 * absf(speed)
	_camera.global_transform = Transform3D(view, from + view.z * _pushed)


func _sounds(delta: float) -> void:
	for p: AudioStreamPlayer in [_cab, _drum, _hiss]:
		if not p.playing:
			p.play()
	if not _skid.playing:
		_skid.play()
	var fast := absf(speed)
	var c := Climate.current
	var hum := (0.30 + 0.05 * fast) if running and inside else 0.0
	_level(_cab, hum, delta)
	_cab.pitch_scale = lerpf(_cab.pitch_scale, (_engine.pitch_scale if _engine else 1.0) * 0.92, 1.0 - exp(-6.0 * delta))
	_level(_drum, (0.75 * smoothstep(0.03, 0.9, c.rain) if c and inside and c.heights.shelter(global_position + Vector3.UP * 2.2) < 0.5 else 0.0), delta)
	_crackle = move_toward(_crackle, 0.0, delta * 0.25)
	_level(_hiss, _crackle, delta)


func _level(p: AudioStreamPlayer, loud: float, delta: float) -> void:
	p.volume_db = lerpf(p.volume_db, linear_to_db(maxf(loud, 0.001)), 1.0 - exp(-5.0 * delta))


## The radio is off. It hisses all the same when something is near (line_four.gd).
func crackle(amount: float) -> void:
	_crackle = maxf(_crackle, clampf(amount, 0.0, 1.0))


func _wet_glass(delta: float) -> void:
	if not _stroke:
		_rested += delta
	var c := Climate.current
	if c == null or not inside:
		return
	var open := c.heights.shelter(global_position + Vector3.UP * 2.2) < 0.5
	_water = move_toward(_water, clampf(c.rain * 1.15 + 0.15 * (1.0 if c.rain > 0.02 else 0.0), 0.0, 1.0) if open else 0.0, delta * (0.22 if open else 0.05))
	_white = move_toward(_white, clampf(c.snowing * 0.9, 0.0, 0.85) if open else 0.0, delta * 0.03)
	_glass.set_shader_parameter("water", _water)
	_glass.set_shader_parameter("white", _white)
	_glass.set_shader_parameter("pace", absf(speed))
	_glass.set_shader_parameter("stroke", Vector4(_wipe if _stroke else 0.0, _rested if not _stroke else 0.0, _rested_before, 1.5))


func _stroked(way: int) -> void:
	if way == 0:
		_rested_before = _rested
		_rested = 0.0
	if at_wheel == self and inside:
		hear("wiper_%d" % way, -13.0, Vector3(0.2, 1.0, 1.9), randf_range(0.96, 1.04))


func _ticked(on: bool) -> void:
	if at_wheel == self and inside:
		hear("tick" if on else "tock", -12.0, Vector3(0.35, 0.9, 1.7))
