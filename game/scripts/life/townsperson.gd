class_name Townsperson
extends AnimatableBody3D
## One of the people of Chernobyl (Townsfolk puts them in the streets).
##
## The body is a photographed, rigged person from Microsoft Rocketbox with
## motion captured for the same skeleton (projects/06-townsfolk). On top of the
## clip, code does what a clip cannot know about: the head and the eyes turn to
## the player who comes close, the lids blink, the jaw moves while they talk.
##
## They walk a path or keep a place. They stop for the player instead of
## walking through, turn back when someone stays in the way, and at a gunshot
## they run or get down.

const LAYER := 16                    # stops the player; rays for the ground, the camera and shots pass
const DIR := "res://assets/people/"
const PELVIS := "Bip01 Pelvis"
const LOOPS := ["walk", "walk_b", "stroll", "walk_slow", "idle", "idle_b", "breathe", "talk", "talk_b", "listen", "run", "duck", "sit"]
const REST := ["look", "look_b", "cough", "idle_b", "breathe", "scratch"]        # what a person does while standing about
const DRAWN := 70.0                  # metres: past this nobody is drawn or moved
const TURN := 3.4                    # radians a second
const NOTICE := 5.5
const LID_ANGLE := 0.55                # radians the upper lid drops in a blink

static var _motion := {}             # sex -> AnimationLibrary
static var _speeds := {}
static var _looks := {}              # name -> {part: Material}

var spec := {}
var skeleton: Skeleton3D
var player: AnimationPlayer          # of clips
var at_night := false
var state := "stand"                 # stand, walk, wait, run, duck
var partner: Townsperson
var speaking := false

var _rng := RandomNumberGenerator.new()
var _path := PackedVector3Array()
var _next := 1
var _step := 1
var _speed := 0.0
var _pace := 1.0
var _walk := "walk"
var _timer := 0.0
var _blocked := 0.0
var _scare := 0.0
var _clip := ""
var _home := Transform3D.IDENTITY
var _yaw := 0.0
var _ground := 0.0
var _stride := 0.0
var _look := 0.0                     # 0 looking ahead .. 1 at the player
var _look_yaw := 0.0
var _look_pitch := 0.0
var _blink := 0.0
var _next_blink := 1.0
var _jaw := 0.0
var _bones := {}
var _ahead := {}                     # bone -> the way it faces, in its own axes
var _feet: AudioStreamPlayer3D
var _steps: Array[AudioStream] = []
var _shape: CollisionShape3D


# --- Making a person ------------------------------------------------------------

## The motion of one sex: turning bones and the height of the hips, nothing else.
static func motion(sex: String) -> AnimationLibrary:
	if _motion.has(sex):
		return _motion[sex]
	if _speeds.is_empty():
		_speeds = (load(DIR + "motion.json") as JSON).data
	var scene := (load(DIR + "motion_%s.glb" % sex) as PackedScene).instantiate()
	var source := scene.find_children("*", "AnimationPlayer", true, false)[0] as AnimationPlayer
	var library := AnimationLibrary.new()
	for clip in source.get_animation_list():
		var a := source.get_animation(clip).duplicate(true) as Animation
		for t in range(a.get_track_count() - 1, -1, -1):
			var path := a.track_get_path(t)
			var bone := path.get_concatenated_subnames()
			var type := a.track_get_type(t)
			if bone.is_empty() or type == Animation.TYPE_SCALE_3D or (type == Animation.TYPE_POSITION_3D and bone != PELVIS):
				a.remove_track(t)
			else:
				a.track_set_path(t, NodePath("Skeleton3D:" + bone))
		a.loop_mode = Animation.LOOP_LINEAR if clip in LOOPS else Animation.LOOP_NONE
		library.add_animation(clip, a)
	scene.free()
	_motion[sex] = library
	return library


static func _material(who: String, part: String) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	if part == "opacity":
		m.albedo_texture = load(DIR + who + "_hair.png")
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		m.alpha_scissor_threshold = 0.42
		m.alpha_antialiasing_mode = BaseMaterial3D.ALPHA_ANTIALIASING_ALPHA_TO_COVERAGE
		m.alpha_antialiasing_edge = 0.25
		m.roughness = 0.62                            # (every card has a face on both sides: no need to draw backs)
		m.metallic_specular = 0.3
		return m
	m.albedo_texture = load(DIR + "%s_%s_diff.jpg" % [who, part])
	m.normal_enabled = true
	m.normal_texture = load(DIR + "%s_%s_nor.jpg" % [who, part])
	m.roughness_texture = load(DIR + "%s_%s_rough.jpg" % [who, part])
	m.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
	m.roughness = 1.0
	m.metallic_specular = 0.42
	if part == "head":
		m.subsurf_scatter_enabled = true              # Forward+: light bleeds a little through ears and nose
		m.subsurf_scatter_strength = 0.10
		m.subsurf_scatter_skin_mode = true
	return m


## The model of `who`: a Node3D facing +z with a Skeleton3D child, dressed.
static func model(who: String) -> Node3D:
	var root := Node3D.new()
	root.name = "Model"
	var scene := (load(DIR + who + ".glb") as PackedScene).instantiate()
	var bones := scene.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	bones.owner = null
	for n in bones.find_children("*", "", true, false):
		n.owner = null
	bones.get_parent().remove_child(bones)
	bones.name = "Skeleton3D"
	bones.transform = Transform3D.IDENTITY
	root.add_child(bones)
	scene.free()
	if not _looks.has(who):
		_looks[who] = {}
	for mesh: MeshInstance3D in bones.find_children("*", "MeshInstance3D", true, false):
		for s in mesh.mesh.get_surface_count():
			var part := String(mesh.mesh.surface_get_material(s).resource_name)
			if not _looks[who].has(part):
				_looks[who][part] = _material(who, part)
			mesh.set_surface_override_material(s, _looks[who][part])
		mesh.visibility_range_end = DRAWN
		mesh.visibility_range_end_margin = 4.0
		mesh.custom_aabb = AABB(Vector3(-0.9, -0.1, -0.9), Vector3(1.8, 2.1, 1.8))
	return root


static func clip_player(root: Node3D, sex: String) -> AnimationPlayer:
	var p := AnimationPlayer.new()
	p.name = "Clips"
	root.add_child(p)
	p.root_node = NodePath("..")
	p.add_animation_library("", motion(sex))
	p.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL      # the face is turned after the clip, never before
	return p


func setup(data: Dictionary, sex: String) -> void:
	spec = data
	name = String(data["who"])
	at_night = data.get("night", false)
	_rng.seed = hash(name)
	collision_layer = LAYER
	collision_mask = 0
	sync_to_physics = false
	add_to_group("townsfolk")
	_shape = CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.27
	capsule.height = 1.78
	_shape.shape = capsule
	_shape.position.y = 0.89
	add_child(_shape)
	var root := model(data["who"])
	add_child(root)
	skeleton = root.get_node("Skeleton3D")
	player = clip_player(root, sex)
	_walk = data.get("clip", "walk")
	_pace = _speeds[sex].get(_walk, 1.1)
	_scare = 0.0
	for bone: String in ["Neck", "Head", "REye", "LEye", "MJaw", "REyeBlinkTop", "LEyeBlinkTop", "REyeBlinkBottom", "LEyeBlinkBottom"]:
		var i := skeleton.find_bone("Bip01 " + bone)
		_bones[bone] = i
		if i >= 0:
			_ahead[bone] = skeleton.get_bone_global_rest(i).basis.inverse() * Vector3.BACK
	_feet = AudioStreamPlayer3D.new()
	_feet.unit_size = 2.2
	_feet.max_distance = 22.0
	_feet.volume_db = -9.0
	_feet.position.y = 0.05
	add_child(_feet)
	for i in 4:
		_steps.append(load("res://assets/feel/audio/step_concrete_%d.wav" % i))
	_next_blink = _rng.randf_range(0.5, 4.0)


## Put them where their day starts. `ground` gives the height of the pavement.
func place(ground: Callable) -> void:
	if spec.has("path"):
		for p: Vector2 in spec["path"]:
			_path.append(Vector3(p.x, ground.call(p.x, p.y), p.y))
		var start: float = spec.get("start", 0.0)
		var a := _path[0].lerp(_path[1], start)
		_yaw = _heading(_path[1] - a)
		position = Vector3(a.x, ground.call(a.x, a.z), a.z)
		state = "walk"
	else:
		var p: Vector2 = spec["at"]
		position = Vector3(p.x, ground.call(p.x, p.y), p.y)
		_yaw = deg_to_rad(spec.get("facing", 0.0))
	rotation.y = _yaw
	_ground = position.y
	_home = transform
	_timer = _rng.randf_range(2.0, 6.0)
	_play(_walk if state == "walk" else "idle", 0.0)
	player.seek(_rng.randf() * player.current_animation_length, true)
	reset_physics_interpolation()


func _heading(d: Vector3) -> float:
	return atan2(d.x, d.z)


func _play(clip: String, blend := 0.45, speed := 1.0) -> void:
	if clip == _clip and player.is_playing():
		return
	if not player.has_animation(clip):
		clip = "idle"
	_clip = clip
	player.play(clip, blend, speed)


# --- What they do ---------------------------------------------------------------

func scare(from: Vector3) -> void:
	var fresh := _scare <= 0.0
	_scare = _rng.randf_range(7.0, 12.0)
	if not fresh:
		return
	if _path.is_empty():
		state = "duck"
		_play("duck", 0.25)
		return
	# off along the path, whichever way leads away from the shot
	var a := _path[clampi(_next, 0, _path.size() - 1)] - position
	if a.dot(position - from) < 0.0:
		_turn_back()
	state = "run"


func _turn_back() -> void:
	_step = -_step
	_next = clampi(_next + _step, 0, _path.size() - 1)


func _physics_process(delta: float) -> void:
	if not visible:
		return
	var here := global_position
	var guest := _guest()
	var to_guest := guest - here if guest != Vector3.INF else Vector3(0, 0, 999)
	to_guest.y = 0.0
	var gap := to_guest.length()
	_scare = maxf(_scare - delta, 0.0)
	var want := 0.0
	match state:
		"walk", "run":
			var goal := _path[_next] - here
			goal.y = 0.0
			var in_way := gap < 1.35 and to_guest.dot(goal.normalized()) > 0.35 * gap
			if in_way:
				state = "wait"
				_blocked = 0.0
			elif goal.length() < 0.35:
				if _next + _step < 0 or _next + _step >= _path.size():
					_turn_back()
					state = "stand" if _scare <= 0.0 else "duck"
					_timer = _rng.randf_range(4.0, 9.0)
					_play("duck" if state == "duck" else REST[_rng.randi() % 3])
				else:
					_next += _step
			else:
				if state == "run" and _scare <= 0.0:
					state = "walk"
				var turn := angle_difference(_yaw, _heading(goal))
				_yaw += clampf(turn, -TURN * delta, TURN * delta)
				var run: bool = state == "run"
				want = (3.0 if run else _pace) * clampf(1.4 - absf(turn), 0.0, 1.0)
				_play("run" if run else _walk, 0.35)
		"wait":
			_blocked += delta
			_play("idle", 0.3)
			_yaw += clampf(angle_difference(_yaw, _heading(to_guest)), -1.2 * delta, 1.2 * delta)
			if gap > 1.75 or (gap > 1.0 and to_guest.dot(_path[_next] - here) < 0.0):
				state = "walk"
			elif _blocked > 6.0:
				_turn_back()
				state = "walk"
				_blocked = 0.0
		"duck":
			_play("duck", 0.25)
			if _scare <= 0.0:
				state = "stand"
				_timer = 3.0
				_play("look")
		"stand":
			_timer -= delta
			_stand_about()
			var face := _heading(partner.global_position - here) if partner else _home.basis.get_euler().y
			if _path.is_empty():
				_yaw += clampf(angle_difference(_yaw, face), -1.5 * delta, 1.5 * delta)
			elif _timer <= 0.0:
				state = "walk"
	_speed = move_toward(_speed, want, (2.4 if want > _speed else 4.0) * delta)
	if _speed > 0.01:
		var step := Vector3(sin(_yaw), 0.0, cos(_yaw)) * _speed * delta
		here += step
		_tread(step.length())
	if Engine.get_physics_frames() % 6 == get_index() % 6:
		_find_ground(here)
	here.y = move_toward(here.y, _ground, maxf(0.25, absf(here.y - _ground) * 7.0) * delta)
	global_transform = Transform3D(Basis(Vector3.UP, _yaw), here)


func _stand_about() -> void:
	if partner:
		if _timer <= 0.0 and speaking:                 # the turn passes to the other one
			speaking = false
			partner.speaking = true
			partner._timer = partner._rng.randf_range(5.0, 11.0)
			partner._play(["talk", "talk_b"][partner._rng.randi() % 2], 0.6)
			_play("nod" if _rng.randf() < 0.45 else "listen", 0.6)
		elif speaking:
			if not _clip.begins_with("talk"):
				_play("talk", 0.6)
		elif not player.is_playing() or not _clip in ["listen", "nod"]:
			_play("listen", 0.6)
	elif _look > 0.0 and _clip.begins_with("look"):          # someone to look at: no more gazing about
		_play("idle", 0.8)
	elif not player.is_playing() or (_timer <= 0.0 and _path.is_empty()):
		var again := _clip in ["idle", "idle_b", "breathe"]
		_play(REST[_rng.randi() % REST.size()] if again else "idle", 0.7)
		_timer = _rng.randf_range(5.0, 12.0)


func _tread(metres: float) -> void:
	_stride += metres
	var pace := 0.62 if _speed < 2.0 else 1.1
	if _stride > pace:
		_stride -= pace
		if _feet.is_inside_tree() and _near(22.0):
			_feet.stream = _steps[_rng.randi() % _steps.size()]
			_feet.pitch_scale = _rng.randf_range(0.9, 1.08)
			_feet.play()


func _find_ground(at: Vector3) -> void:
	var q := PhysicsRayQueryParameters3D.create(at + Vector3(0, 0.7, 0), at - Vector3(0, 1.2, 0), 1)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit:
		_ground = (hit["position"] as Vector3).y


## Where the player stands, or INF when there is none to notice.
func _guest() -> Vector3:
	var main := get_tree().current_scene
	var p: Node3D = main.get("player") if main and "player" in main else null
	return p.global_position if p and p.visible else Vector3.INF


func _near(metres: float) -> bool:
	var cam := get_viewport().get_camera_3d()
	return cam != null and cam.global_position.distance_squared_to(global_position) < metres * metres


# --- Face -----------------------------------------------------------------------

func _process(delta: float) -> void:
	if not visible:
		return
	if not _near(DRAWN):
		return
	player.advance(delta)
	if not _near(18.0):
		return
	var guest := _guest()
	var head: int = _bones["Head"]
	var eye_level := skeleton.get_bone_global_pose(head).origin
	var target := Vector3.INF
	if partner and partner.visible and state == "stand":
		target = partner.global_position + Vector3(0, 1.58, 0)
	if guest != Vector3.INF:
		var d := guest.distance_to(global_position)
		if d < NOTICE and (target == Vector3.INF or d < 2.4):
			target = guest + Vector3(0, 1.6, 0)
	var yaw := 0.0
	var pitch := 0.0
	var on := 0.0
	if target != Vector3.INF and state != "run" and state != "duck":
		var local := skeleton.global_transform.affine_inverse() * target - eye_level
		yaw = atan2(local.x, local.z)
		pitch = atan2(local.y, Vector2(local.x, local.z).length())
		on = 1.0 if absf(yaw) < 1.75 else 0.0
	_look = move_toward(_look, on, delta * 1.6)
	if on > 0.0:
		var ease_in := 1.0 - exp(-6.0 * delta)
		_look_yaw = lerpf(_look_yaw, clampf(yaw, -1.15, 1.15), ease_in)
		_look_pitch = lerpf(_look_pitch, clampf(pitch, -0.45, 0.35), ease_in)
	var weight := smoothstep(0.0, 1.0, _look)
	if weight > 0.0:
		_aim("Neck", _look_yaw, _look_pitch, 0.38 * weight, 2.6)
		_aim("Head", _look_yaw, _look_pitch, 0.88 * weight, 2.6)
	for eye: String in ["REye", "LEye"]:
		_rest(eye)
		_aim(eye, _look_yaw, _look_pitch, weight, 0.42)
	_lids(delta)
	if _bones["MJaw"] >= 0:
		var open := 0.0
		if speaking and state == "stand":
			var t := Time.get_ticks_msec() / 1000.0 + float(get_index())
			open = maxf(0.0, sin(t * 17.0) * 0.6 + sin(t * 10.3 + 1.0) * 0.5) * smoothstep(-0.5, 0.2, sin(t * 1.9))
		_jaw = lerpf(_jaw, open, 1.0 - exp(-22.0 * delta))
		_rest("MJaw")
		_tip("MJaw", _jaw * 0.11)


func _rest(bone: String) -> void:
	var i: int = _bones[bone]
	if i >= 0:
		skeleton.set_bone_pose_rotation(i, skeleton.get_bone_rest(i).basis.get_rotation_quaternion())


## Turn a bone part of the way from where it faces to a heading, both in the skeleton's axes.
func _aim(bone: String, yaw: float, pitch: float, share: float, limit := 1.3) -> void:
	var i: int = _bones[bone]
	if i < 0:
		return
	var pose := skeleton.get_bone_global_pose(i)
	var facing: Vector3 = (pose.basis * _ahead[bone]).normalized()
	var by_yaw := clampf(angle_difference(atan2(facing.x, facing.z), yaw), -limit, limit) * share
	var by_pitch := clampf(pitch - asin(clampf(facing.y, -1.0, 1.0)), -limit, limit) * share
	var side := Vector3(-facing.z, 0.0, facing.x).normalized()
	_spin(i, Basis(Vector3.UP, by_yaw) * Basis(side, by_pitch))


## Tip a bone forward and down about the line through both ears.
func _tip(bone: String, angle: float) -> void:
	var i: int = _bones[bone]
	if i < 0 or absf(angle) < 0.001:
		return
	var head := skeleton.get_bone_global_pose(_bones["Head"]).basis
	var facing: Vector3 = (head * _ahead["Head"]).normalized()
	var ears := Vector3.UP.cross(facing).normalized()
	_spin(i, Basis(ears, angle))


func _spin(i: int, by: Basis) -> void:
	var turned := by * skeleton.get_bone_global_pose(i).basis.orthonormalized()
	var parent := skeleton.get_bone_parent(i)
	var above := skeleton.get_bone_global_pose(parent).basis.orthonormalized() if parent >= 0 else Basis.IDENTITY
	skeleton.set_bone_pose_rotation(i, (above.inverse() * turned).get_rotation_quaternion())


func _lids(delta: float) -> void:
	_next_blink -= delta
	if _next_blink < 0.0:
		_next_blink = _rng.randf_range(1.8, 5.5)
		_blink = 0.16
	_blink = maxf(_blink - delta, 0.0)
	var shut := sin(PI * _blink / 0.16) if _blink > 0.0 else 0.0
	if state == "duck":
		shut = maxf(shut, 0.7)
	for lid: String in ["REyeBlinkTop", "LEyeBlinkTop"]:
		if _bones[lid] >= 0:
			_rest(lid)
			_tip(lid, shut * LID_ANGLE)



