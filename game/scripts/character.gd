class_name CharacterRig
extends Node3D
## Playable millworker on the game's original skeleton and motion clips.
##
## Expected in res://assets/character/ (see projects/03-character/README.md):
##
##   millworker.glb  playable model from projects/03-character/build.py
##   character.fbx   original rigged human and fallback
##   idle.fbx walk.fbx run.fbx rifle_aim.fbx fire.fbx jump.fbx   "Without Skin"
##   (jump.fbx gives the poses in the air and the landing: _update_air)
##   rifle.glb       the carbine
##
## `CharacterRig.create()` returns null when both models or idle.fbx are
## missing, and the player stays a capsule. walk, run, rifle_aim, fire and
## jump are optional: a missing one falls back to idle.
##
## The animation tree:
##
##   locomotion (idle / walk / run by speed) ── air (in the air: a pose from
##   the jump clip picked by how fast the body rises or falls) ── land (one
##   shot: the jump clip's landing, on touching down) ─┐
##   rifle_aim ───────────── aim_blend (upper body) ── fire (one shot, upper
##   body) ── output
##
## Aiming and firing sit above the air and landing, so the rifle stays up
## through a jump.
##
## After the tree, LeftHandGrip (a SkeletonModifier3D) moves the left hand
## onto the handguard and closes its fingers.

const DIR := "res://assets/character/"
const MODEL := DIR + "millworker.glb"
const SOURCE := DIR + "character.fbx"
const RIFLE := DIR + "rifle.glb"
## Clip name: does it loop? strafe_left, strafe_right and walk_back are
## optional (Mixamo "Rifle Strafe Left/Right", "Rifle Walk Backward", In
## Place): with all three, the legs follow the direction of travel while
## aiming instead of always playing the forward walk.
const CLIPS := {"idle": true, "walk": true, "run": true, "rifle_aim": true, "fire": false, "jump": false,
	"strafe_left": true, "strafe_right": true, "walk_back": true}
const AIM_LEG_CLIPS := ["strafe_left", "strafe_right", "walk_back"]
const HEIGHT := 1.80
const WALK_SPEED := 1.6          # the player's walk and run (player.gd); the clips are sped up to match
const RUN_SPEED := 5.0           # Shift: the sprint
## The ground speed each clip was made for, measured from how fast its planted
## foot slides back (tools/anim_measure.gd). Playing a clip at any other speed
## makes the feet skate, so the clips are played faster or slower to match.
const WALK_CLIP_SPEED := 1.17
const RUN_CLIP_SPEED := 3.28
## The same for the aimed strafes and the backward walk. Placeholders until
## tools/anim_measure.gd has measured the downloaded clips.
const STRAFE_CLIP_SPEED := 1.17
const BACK_CLIP_SPEED := 1.17
## How fast a jump leaves the ground (m/s, player.gd): about 0.6 m up, as
## high as a fence rail or a crate's lid comes to the knee.
const JUMP_SPEED := 3.4
## The jump clip (Mixamo, 30 fps) crouches for most of a second before the
## feet leave the ground; the player jumps the moment the key goes down, so
## its crouch is not used. In the air the body takes the clip's pose at the
## moment that matches how fast it is rising or falling: the push off at the
## top speed up, the knees tucked at the peak, the legs reaching for the
## ground coming down. These are those moments (s), at falling speeds
## JUMP_SPEED, JUMP_SPEED / 2, 0, -JUMP_SPEED / 2, -JUMP_SPEED.
const AIR_POSES := [0.86, 1.0, 1.13, 1.27, 1.39]
## The landing: from the feet touching down, through the crouch, to standing.
const LAND_FROM := 1.39
const LAND_TO := 2.2
## Off the ground for less than this, or falling slower, is a step down,
## not a fall: the legs keep walking.
const AIR_AFTER := 0.16
const TURN_RATE := 10.0          # how fast the body turns to face where it is going
## First person, not aiming: the rifle up in the ready pose but this far
## (radians) below the line of sight, so it sits low in the view.
const FP_READY_DROP := 0.21
## G slings the rifle on the back and lets the arms hang (scripts/arms_relax.gd),
## G again brings it back to the hands. Seconds for the whole change; the rifle
## moves between hand and back half way through, while the arms are moving.
const HOLSTER_TIME := 0.45
const LEAN_SPRINT := 0.15        # radians the chest leans forward at a full sprint
const ArmsRelax := preload("res://scripts/arms_relax.gd")
const Physique := preload("res://scripts/physique.gd")

## The reflex sight's reticle dot and its two lenses, in rifle space
## (rifle.py: rear lens gun u -0.036..-0.0345, front u 0.005..0.0065, z 0.054..0.0855,
## x +-0.0135; rifle space is (x, z + 0.058, u + 0.080)).
const RETICLE := Vector3(0.0, 0.1278, 0.0435)
const LENSES := [AABB(Vector3(-0.0137, 0.1118, 0.0439), Vector3(0.0274, 0.0317, 0.0023)),
	AABB(Vector3(-0.0137, 0.1118, 0.0848), Vector3(0.0274, 0.0317, 0.0019))]

## Where the rifle sits in the right hand, in the hand bone's own space and in
## metres. Measured from the character's aiming pose by tools/rifle_fit.gd:
## the pistol grip in the right palm, the fore grip in the left. Run that tool
## again if the character or its clips change.
const RIFLE_BASIS := Basis(Vector3(-0.2758, -0.1736, 0.9454), Vector3(0.9605, -0.0883, 0.2640), Vector3(0.0376, 0.9809, 0.1911))
const RIFLE_OFFSET := Vector3(0.0309, 0.0587, 0.0081)

var model: Node3D
var skeleton: Skeleton3D
var rifle: Node3D
var grip: LeftHandGrip           # the left hand on the handguard (scripts/left_hand_grip.gd); null without a rifle
var aim_pose: AimPose            # spine pitch, hidden head, eye position (scripts/aim_pose.gd)
var first_person := false        # the camera is at the eyes: the body always faces it, the head is hidden
var look_pitch := 0.0            # the camera's pitch (radians, + up): the spine follows it aiming or in first person
var aiming := false
var close_quarters := false
var aim_yaw := 0.0               # where the camera looks, relative to the player: the body turns to it to aim
var _fire_hold := 0.0            # after a shot from the hip the body faces the target for a moment
var equipped := true             # the rifle in the hands (the start); false: slung on the back (set_equipped)
var arms: ArmsRelax              # the arms hanging down while the rifle is slung; null without a rifle
var _holster := 0.0              # 0 the rifle in the hands (where it starts), 1 on the back
var _sling: BoneAttachment3D     # on the upper spine: where the rifle rides when slung
var _webbing: MeshInstance3D
var _sling_transform := Transform3D.IDENTITY
var _hand_transform := Transform3D.IDENTITY
var _accel := Vector3.ZERO       # the body's acceleration, smoothed: for the lean
var _last_velocity := Vector3.ZERO

var _player: AnimationPlayer
var _tree: AnimationTree
var _aim_amount := 0.0
var _speed := 0.0
var _ready_drop := 0.0
var _aim_legs := false           # the strafe and backward clips are there: a 2D blend for the legs while aiming
var _air := 0.0                  # 0 on the ground, 1 in the air pose
var _air_time := 0.0             # seconds since the feet left the ground
var _airborne := false           # in the air for real (jumped, or falling, not stepping down a kerb)
var _fall := 0.0                 # the vertical speed (m/s), smoothed: picks the air pose
var _land_left := 0.0            # seconds of the landing still to play before it lets go early
var landings := 0                # landings played (the self-tests check it)


static func available() -> bool:
	return ResourceLoader.exists(_model_path()) and ResourceLoader.exists(DIR + "idle.fbx")


static func _model_path() -> String:
	if "--stock-worker" in OS.get_cmdline_user_args() or not ResourceLoader.exists(MODEL):
		return SOURCE
	return MODEL


## The rig, ready to add to the player, or null if the files are not there
## or do not hold what is expected.
static func create() -> CharacterRig:
	if not available():
		return null
	var rig := CharacterRig.new()
	rig.name = "CharacterRig"
	if not rig._build():
		push_warning("CharacterRig: the files in %s could not be used; staying a capsule." % DIR)
		rig.free()
		return null
	return rig


## Call every physics frame with the player's velocity.
func update(velocity: Vector3, on_floor: bool, delta: float) -> void:
	var flat := Vector2(velocity.x, velocity.z).length()
	_speed = lerpf(_speed, flat if on_floor else _speed, clampf(delta * 10.0, 0.0, 1.0))
	_update_air(velocity, on_floor, flat, delta)
	# In first person the rifle is always up (aiming, or at the ready below the sight line).
	_holster = move_toward(_holster, 0.0 if equipped else 1.0, delta / HOLSTER_TIME)
	var armed := equipped and _holster < 0.5
	_place_rifle()
	# Slung, nothing is aimed: the arms hang and the body just walks.
	var raised := (aiming or first_person) and armed
	_aim_amount = move_toward(_aim_amount, 1.0 if raised else 0.0, delta * 6.0)
	_ready_drop = move_toward(_ready_drop, FP_READY_DROP if first_person and not aiming else 0.0, delta * 1.5)
	_tree.set("parameters/locomotion/blend_position", _speed)
	_tree.set("parameters/aim_blend/blend_amount", _aim_amount)
	_tree.set("parameters/loco_rate/scale", _rate(_speed))
	if _aim_legs:
		# Aiming, the body faces the camera and the legs go whichever way the
		# player moves: forward, back or sideways, from the 2D blend space.
		var local := global_transform.basis.inverse() * Vector3(velocity.x, 0.0, velocity.z)
		var direction := Vector2(local.x, -local.z) / WALK_SPEED
		if direction.length() > 1.0:
			direction = direction.normalized()
		_tree.set("parameters/aim_legs/blend_position", direction if on_floor else Vector2.ZERO)
		_tree.set("parameters/legs/blend_amount", _aim_amount)
		_tree.set("parameters/aim_legs_rate/scale", _aim_rate(local, flat))
	if aim_pose:
		# Without the rifle up, first person still tips the chest a little with the view.
		var bend := 1.0 if raised else (0.3 if first_person else _aim_amount)
		aim_pose.weight = move_toward(aim_pose.weight, bend, delta * 6.0)
		aim_pose.pitch = look_pitch - _ready_drop
		aim_pose.hide_head = first_person
	if grip:
		# Both hands on the rifle aiming, standing and walking; at a run the clip
		# carries it in the right hand alone, so the left lets go on the way there.
		var running := clampf((_speed - WALK_SPEED) / ((RUN_SPEED - WALK_SPEED) * 0.5), 0.0, 1.0)
		grip.weight = maxf(_aim_amount, 1.0 - running) * (1.0 - smoothstep(0.0, 0.5, _holster))
		var lowered := close_quarters and not raised and _fire_hold <= 0.0 and on_floor
		grip.carry = move_toward(grip.carry, 1.0 if lowered else 0.0, delta * 5.4)
	if arms:
		arms.weight = smoothstep(0.0, 1.0, _holster)
		arms.aim = _aim_amount
		# how far into a sprint, and the lean: forward into the sprint and into
		# speeding up, back when pulling up, sideways into a turn
		arms.run = move_toward(arms.run, clampf((_speed - WALK_SPEED * 1.4) / (RUN_SPEED - WALK_SPEED * 1.4), 0.0, 1.0), delta * 3.0)
		var v := Vector3(velocity.x, 0.0, velocity.z)
		if on_floor and delta > 0.0:
			_accel = _accel.lerp((v - _last_velocity) / delta, clampf(delta * 6.0, 0.0, 1.0))
		_last_velocity = v
		var basis_now := global_transform.basis.orthonormalized()
		var ahead := (basis_now * Vector3.FORWARD).dot(_accel)
		var side := (basis_now * Vector3.RIGHT).dot(_accel)
		var want_lean := Vector2(clampf(side * 0.035, -0.16, 0.16),
			arms.run * LEAN_SPRINT + clampf(ahead * 0.022, -0.09, 0.1)) if on_floor else Vector2.ZERO
		arms.lean = arms.lean.lerp(want_lean, clampf(delta * 5.0, 0.0, 1.0))
	# Not aiming, the body turns to face the way it is moving; aiming, it faces
	# where the camera looks and the legs walk on under it.
	_fire_hold = maxf(_fire_hold - delta, 0.0)
	var facing_target := (aiming and armed) or _fire_hold > 0.0 or first_person
	var want := aim_yaw
	if not facing_target and flat > 0.3:
		var body := (get_parent() as Node3D).global_transform.basis if get_parent() is Node3D else Basis.IDENTITY
		var local := body.inverse() * Vector3(velocity.x, 0.0, velocity.z)
		want = atan2(-local.x, -local.z)
	elif not facing_target:
		want = rotation.y
	# In first person the body is the camera's: it turns with it at once.
	rotation.y = want if first_person else lerp_angle(rotation.y, want, clampf(delta * TURN_RATE, 0.0, 1.0))


## How fast to play the walk/run blend at a speed, so the feet do not skate:
## the speed over the ground speed of whatever mix of the two clips is playing.
func _rate(speed: float) -> float:
	if speed <= WALK_SPEED:
		return WALK_SPEED / WALK_CLIP_SPEED
	var t := clampf((speed - WALK_SPEED) / (RUN_SPEED - WALK_SPEED), 0.0, 1.0)
	return speed / lerpf(WALK_CLIP_SPEED, RUN_CLIP_SPEED, t)


## The same for the aimed legs: the ground speed of the mix of forward, back
## and sideways clips the direction picks.
func _aim_rate(local: Vector3, speed: float) -> float:
	var side := absf(local.x)
	var ahead := maxf(-local.z, 0.0)
	var back := maxf(local.z, 0.0)
	var total := side + ahead + back
	if total < 0.05:
		return 1.0
	var clip_speed := (side * STRAFE_CLIP_SPEED + ahead * WALK_CLIP_SPEED + back * BACK_CLIP_SPEED) / total
	return clampf(speed / clip_speed, 0.5, 3.0)


## Where the eyes are, in world space, after the spine and head have moved
## (one frame behind the pose: the modifier records it as it runs).
func eye_position() -> Vector3:
	if aim_pose == null or aim_pose.eye == Vector3.ZERO:
		return global_position + Vector3.UP * 1.62
	return skeleton.global_transform * aim_pose.eye


## The reticle dot in world space: in first person the eye goes behind it to aim.
func reticle_position() -> Vector3:
	return rifle.global_transform * RETICLE if rifle and is_armed() else eye_position()


## The rifle is in the hands and can aim and fire (not slung, nor on its way).
func is_armed() -> bool:
	return rifle != null and equipped and _holster < 0.01


## G: the rifle from the hands to the back, or back again.
func set_equipped(on: bool) -> void:
	if rifle == null:
		return
	equipped = on
	if not on:
		_fire_hold = 0.0


## Hand or back, by how far the change has gone.
func _place_rifle() -> void:
	if rifle == null or _sling == null:
		return
	var slung := _holster >= 0.5
	var holder: Node = _sling if slung else _hand_attachment()
	if rifle.get_parent() == holder:
		return
	rifle.get_parent().remove_child(rifle)
	holder.add_child(rifle)
	rifle.transform = _sling_transform if slung else _hand_transform
	if _webbing:
		_webbing.visible = slung
	rifle.reset_physics_interpolation()
	if aim_pose:
		aim_pose.rifle = null if slung else rifle     # it reads the rifle from the right hand


func _hand_attachment() -> Node:
	return skeleton.get_node("RightHandAttachment")


## Seconds-to-full of the aim blend, 0..1: how far into aiming the pose is.
func aim_amount() -> float:
	return _aim_amount


func fire() -> void:
	if rifle and not is_armed():
		return
	_fire_hold = 0.6
	if grip:
		grip.carry = 0.0
	_tree.set("parameters/fire/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)


## The feet leave the ground on purpose: into the air pose at once, not
## after AIR_AFTER as when walking off an edge.
func jump() -> void:
	_airborne = true
	_fall = JUMP_SPEED
	_land_left = 0.0
	_tree.set("parameters/land/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_ABORT)


## In the air or not, which air pose, and the landing when the feet come down.
func _update_air(velocity: Vector3, on_floor: bool, flat: float, delta: float) -> void:
	if on_floor:
		if _airborne:
			_land(_fall, flat)
		_airborne = false
		_air_time = 0.0
	else:
		_air_time += delta
		if not _airborne and (_air_time > AIR_AFTER or velocity.y < -2.5 or velocity.y > 1.0):
			_airborne = true
		if _airborne:
			# quick to follow, but not so quick that one frame's bump shows
			_fall = lerpf(_fall, velocity.y, clampf(delta * 18.0, 0.0, 1.0))
	_air = move_toward(_air, 1.0 if _airborne else 0.0, delta / (0.1 if _airborne else 0.06))
	_tree.set("parameters/air_blend/blend_amount", smoothstep(0.0, 1.0, _air))
	_tree.set("parameters/air/blend_position", clampf(_fall, -JUMP_SPEED, JUMP_SPEED))
	# Moving off again, a landing lets go of the legs early: they walk on.
	if _land_left > 0.0:
		_land_left -= delta
		if _land_left <= 0.0 or (flat > WALK_SPEED * 0.6 and _land_left < 0.45):
			_land_left = 0.0
			_tree.set("parameters/land/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FADE_OUT)


## Touching down at `fall` m/s (negative): the knees take it. A hop from a
## kerb barely bends them and is over at once; a fall from a wall is a deep
## crouch, played at the clip's own pace. Running, the legs are back to the
## stride after a short dip.
func _land(fall: float, flat: float) -> void:
	if fall > -1.2:
		return
	var hard := clampf((-fall - 1.2) / 5.0, 0.0, 1.0)
	var length := LAND_TO - LAND_FROM
	var rate := lerpf(1.7, 1.0, hard)
	var hold := length / rate
	if flat > WALK_SPEED * 1.2:
		hold = lerpf(0.12, 0.3, hard)
	elif flat > WALK_SPEED * 0.6:
		hold = lerpf(0.2, 0.45, hard)
	_tree.set("parameters/land_rate/scale", rate)
	_tree.set("parameters/land/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)
	_land_left = hold
	landings += 1


# --- Building ----------------------------------------------------------------

func _build() -> bool:
	LoadTimes.mark("    rig: start")
	var scene := load(_model_path()) as PackedScene
	if scene == null:
		return false
	model = scene.instantiate() as Node3D
	if model == null:
		return false
	add_child(model)
	skeleton = _first(model, "Skeleton3D") as Skeleton3D
	if skeleton == null:
		return false
	# Mixamo characters face +Z; the player walks towards -Z.
	model.rotation.y = PI
	_fit_height()
	LoadTimes.mark("    rig: fit")
	CharacterLook.apply(model, "--flat-look" in OS.get_cmdline_user_args())
	_webbing = model.find_child("ShoulderSling", true, false) as MeshInstance3D
	if _webbing:
		_webbing.hide()
	LoadTimes.mark("    rig: look")

	_player = AnimationPlayer.new()
	_player.name = "Clips"
	model.add_child(_player)
	var library := _cached_clips()
	if library == null:
		library = AnimationLibrary.new()
		for clip in CLIPS:
			var animation := _load_clip(DIR + clip + ".fbx")
			if animation == null:
				continue
			animation.loop_mode = Animation.LOOP_LINEAR if CLIPS[clip] else Animation.LOOP_NONE
			library.add_animation(clip, animation)
			if clip == "jump":
				for i in AIR_POSES.size():
					library.add_animation("air_%d" % i, _standing_hips(_trim(animation, AIR_POSES[i], AIR_POSES[i] + 0.001), animation))
				var land := _trim(animation, LAND_FROM, minf(LAND_TO, animation.length))
				land.loop_mode = Animation.LOOP_NONE
				library.add_animation("land", land)
		_save_clips(library)
	if not library.has_animation("idle"):
		return false
	_player.add_animation_library("", library)
	LoadTimes.mark("    rig: clips")
	_build_tree(library)
	LoadTimes.mark("    rig: tree")
	# first of the modifiers: the build of the body, before anything moves it
	if not "--no-physique" in OS.get_cmdline_user_args():
		var build := Physique.new()
		build.name = "Physique"
		skeleton.add_child(build)
		if not build.setup(skeleton, self):
			build.queue_free()
	LoadTimes.mark("    rig: physique")
	aim_pose = AimPose.new()
	aim_pose.name = "AimPose"
	skeleton.add_child(aim_pose)                 # before the grip: the grip reads the hand after the spine moves
	if not aim_pose.setup(skeleton, self):
		aim_pose.queue_free()
		aim_pose = null
	LoadTimes.mark("    rig: aimpose")
	_attach_rifle()
	LoadTimes.mark("    rig: rifle")
	if aim_pose:
		aim_pose.rifle = rifle
	return true


## Reading the clips out of their FBX files and fitting them to this
## skeleton takes about two seconds; the result is kept on disk
## (user://cache/) and read back in a few milliseconds the next time, until
## a clip file, the character or this way of fitting them changes.
const CLIP_CACHE := "user://cache/character_clips.res"
const CLIP_CACHE_VERSION := 3     # raise when _load_clip, _trim or the air poses change


func _clip_key() -> String:
	var key := "%d|%s|%s|%s" % [CLIP_CACHE_VERSION, AIR_POSES, LAND_FROM, LAND_TO]
	var files := [_model_path()]
	for clip in CLIPS:
		files.append(DIR + clip + ".fbx")
	for file in files:
		var stamp := FileAccess.get_modified_time(file) if FileAccess.file_exists(file) else -1
		key += "|%s:%d" % [file, stamp]
	return key.md5_text()


func _cached_clips() -> AnimationLibrary:
	if not ResourceLoader.exists(CLIP_CACHE) or "--no-clip-cache" in OS.get_cmdline_user_args():
		return null
	var library := ResourceLoader.load(CLIP_CACHE, "AnimationLibrary", ResourceLoader.CACHE_MODE_IGNORE) as AnimationLibrary
	if library == null or library.get_meta("key", "") != _clip_key() or not library.has_animation("idle"):
		return null
	return library


func _save_clips(library: AnimationLibrary) -> void:
	if not library.has_animation("idle"):
		return
	DirAccess.make_dir_recursive_absolute(CLIP_CACHE.get_base_dir())
	library.set_meta("key", _clip_key())
	if ResourceSaver.save(library, CLIP_CACHE, ResourceSaver.FLAG_COMPRESS) != OK:
		push_warning("CharacterRig: could not keep the clips in %s" % CLIP_CACHE)


func _first(root: Node, type: String) -> Node:
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var node: Node = stack.pop_back()
		if node.is_class(type):
			return node
		for child in node.get_children():
			stack.append(child)
	return null


func _relative(node: Node3D, ancestor: Node3D) -> Transform3D:
	var out := Transform3D.IDENTITY
	var at: Node = node
	while at != null and at != ancestor:
		if at is Node3D:
			out = (at as Node3D).transform * out
		at = at.get_parent()
	return out


## Scale the model to HEIGHT if the file came in at another size (FBX files
## are often in centimetres).
func _fit_height() -> void:
	var to_model := _relative(skeleton, model)
	var low := INF
	var high := -INF
	for bone in skeleton.get_bone_count():
		var y := (to_model * skeleton.get_bone_global_rest(bone).origin).y
		low = minf(low, y)
		high = maxf(high, y)
	var tall := high - low
	if tall > 0.001 and (tall < HEIGHT * 0.85 or tall > HEIGHT * 1.15):
		model.scale = Vector3.ONE * (HEIGHT / tall)


## The one animation inside an animation-only FBX, with its tracks pointed at
## this character's skeleton and any forward travel taken out of the hips, so
## a clip downloaded without "In Place" does not slide away from the capsule.
func _load_clip(path: String) -> Animation:
	if not ResourceLoader.exists(path):
		return null
	var scene := load(path) as PackedScene
	if scene == null:
		return null
	var instance := scene.instantiate()
	var source := _first(instance, "AnimationPlayer") as AnimationPlayer
	var animation: Animation = null
	if source:
		for clip_name in source.get_animation_list():
			if clip_name != "RESET":
				animation = source.get_animation(clip_name).duplicate(true)
				break
	instance.free()
	if animation == null:
		return null

	var skeleton_path := String(model.get_path_to(skeleton))
	for track in range(animation.get_track_count() - 1, -1, -1):
		var bone := _bone_named(animation.track_get_path(track).get_concatenated_subnames())
		if bone == "":
			animation.remove_track(track)
			continue
		animation.track_set_path(track, NodePath("%s:%s" % [skeleton_path, bone]))
		if animation.track_get_type(track) == Animation.TYPE_POSITION_3D and bone.ends_with("Hips"):
			var start: Vector3 = animation.track_get_key_value(track, 0)
			for key in animation.track_get_key_count(track):
				var value: Vector3 = animation.track_get_key_value(track, key)
				animation.track_set_key_value(track, key, Vector3(start.x, value.y, start.z))
	return animation


## This skeleton's name for a bone, however the file prefixed it
## ("mixamorig:Hips", "mixamorig_Hips", "Hips").
func _bone_named(wanted: String) -> String:
	if wanted == "":
		return ""
	if _bone_names.has(wanted):
		return _bone_names[wanted]
	var found := ""
	if skeleton.find_bone(wanted) != -1:
		found = wanted
	else:
		var short := wanted.get_slice(":", wanted.get_slice_count(":") - 1).trim_prefix("mixamorig_")
		for bone in skeleton.get_bone_count():
			var bone_name := skeleton.get_bone_name(bone)
			if bone_name == short or bone_name.ends_with(":" + short) or bone_name.ends_with("_" + short):
				found = bone_name
				break
	_bone_names[wanted] = found       # every clip names the same bones: look each up once
	return found


var _bone_names := {}


func _bone_ending(suffix: String) -> int:
	for bone in skeleton.get_bone_count():
		if skeleton.get_bone_name(bone).ends_with(suffix):
			return bone
	return -1


## A copy of an animation holding only the keys from t0 to t1, moved to start at 0.
func _trim(source: Animation, t0: float, t1: float) -> Animation:
	var out := Animation.new()
	out.length = t1 - t0
	for track in source.get_track_count():
		var kind := source.track_get_type(track)
		var index := out.add_track(kind)
		out.track_set_path(index, source.track_get_path(track))
		out.track_set_interpolation_type(index, source.track_get_interpolation_type(track))
		# a key on each end, so the trimmed clip starts and ends exactly where the source was then
		for t in [t0, t1]:
			match kind:
				Animation.TYPE_POSITION_3D:
					out.position_track_insert_key(index, t - t0, source.position_track_interpolate(track, t))
				Animation.TYPE_ROTATION_3D:
					out.rotation_track_insert_key(index, t - t0, source.rotation_track_interpolate(track, t))
				Animation.TYPE_SCALE_3D:
					out.scale_track_insert_key(index, t - t0, source.scale_track_interpolate(track, t))
		for key in source.track_get_key_count(track):
			var t := source.track_get_key_time(track, key)
			if t > t0 + 0.001 and t < t1 - 0.001:
				out.track_insert_key(index, t - t0, source.track_get_key_value(track, key))
	return out


## The jump clip lifts the whole body off the ground (its hips go up 0.24 m
## at the peak); in the game the capsule does that. The air poses keep the
## hips at their standing height, so a tucked pose lifts the feet instead
## of pushing the body higher than it really is.
func _standing_hips(pose: Animation, source: Animation) -> Animation:
	for track in pose.get_track_count():
		if pose.track_get_type(track) != Animation.TYPE_POSITION_3D \
				or not String(pose.track_get_path(track).get_concatenated_subnames()).ends_with("Hips"):
			continue
		var src := source.find_track(pose.track_get_path(track), Animation.TYPE_POSITION_3D)
		if src == -1 or source.track_get_key_count(src) == 0:
			continue
		var standing: Vector3 = source.track_get_key_value(src, 0)
		for key in pose.track_get_key_count(track):
			var value: Vector3 = pose.track_get_key_value(track, key)
			pose.track_set_key_value(track, key, Vector3(value.x, standing.y, value.z))
	return pose


func _build_tree(library: AnimationLibrary) -> void:
	var clip := func(wanted: String) -> AnimationNodeAnimation:
		var node := AnimationNodeAnimation.new()
		node.animation = wanted if library.has_animation(wanted) else "idle"
		return node

	var locomotion := AnimationNodeBlendSpace1D.new()
	locomotion.min_space = 0.0
	locomotion.max_space = RUN_SPEED
	locomotion.sync = true
	locomotion.add_blend_point(clip.call("idle"), 0.0, -1, "idle")
	locomotion.add_blend_point(clip.call("walk"), WALK_SPEED, -1, "walk")
	locomotion.add_blend_point(clip.call("run"), RUN_SPEED, -1, "run")

	# Aiming and firing take over the spine, arms and head; the legs keep walking.
	var upper: Array[NodePath] = []
	var skeleton_path := String(model.get_path_to(skeleton))
	var spine := _bone_ending("Spine")
	for bone in skeleton.get_bone_count():
		var at := bone
		while at != -1 and at != spine:
			at = skeleton.get_bone_parent(at)
		if spine != -1 and at == spine:
			upper.append(NodePath("%s:%s" % [skeleton_path, skeleton.get_bone_name(bone)]))

	# Aimed legs: forward, back and both strafes in a 2D blend space, mixed in
	# over the lower body only (everything that is not the upper body).
	_aim_legs = AIM_LEG_CLIPS.all(func(c: String) -> bool: return library.has_animation(c))
	var lower: Array[NodePath] = []
	for bone in skeleton.get_bone_count():
		var path := NodePath("%s:%s" % [skeleton_path, skeleton.get_bone_name(bone)])
		if not path in upper:
			lower.append(path)

	var aim_blend := AnimationNodeBlend2.new()
	var fire_shot := AnimationNodeOneShot.new()
	fire_shot.fadein_time = 0.05
	fire_shot.fadeout_time = 0.12
	for node: AnimationNode in [aim_blend, fire_shot]:
		node.filter_enabled = not upper.is_empty()
		for path in upper:
			node.set_filter_path(path, true)
	# In the air: the jump clip's pose for how fast the body rises or falls,
	# from the push off (JUMP_SPEED up) to the legs reaching down (as fast down).
	var air := AnimationNodeBlendSpace1D.new()
	air.min_space = -JUMP_SPEED
	air.max_space = JUMP_SPEED
	for i in AIR_POSES.size():
		var at := JUMP_SPEED * (1.0 - 2.0 * i / float(AIR_POSES.size() - 1))
		air.add_blend_point(clip.call("air_%d" % i if library.has_animation("air_%d" % i) else "idle"), at, -1, "pose_%d" % i)
	var land_shot := AnimationNodeOneShot.new()
	land_shot.fadein_time = 0.05
	land_shot.fadeout_time = 0.28
	land_shot.fadein_curve = _ease_curve()
	land_shot.fadeout_curve = _ease_curve()

	var root := AnimationNodeBlendTree.new()
	root.add_node("locomotion", locomotion, Vector2(0, 0))
	root.add_node("loco_rate", AnimationNodeTimeScale.new(), Vector2(130, 0))
	root.add_node("air", air, Vector2(130, 400))
	root.add_node("air_blend", AnimationNodeBlend2.new(), Vector2(300, 300))
	root.add_node("land_clip", clip.call("land"), Vector2(300, 500))
	root.add_node("land_rate", AnimationNodeTimeScale.new(), Vector2(420, 500))
	root.add_node("land", land_shot, Vector2(500, 400))
	root.add_node("aim_clip", clip.call("rifle_aim"), Vector2(0, 200))
	root.add_node("aim_blend", aim_blend, Vector2(260, 60))
	root.add_node("fire_clip", clip.call("fire"), Vector2(260, 260))
	root.add_node("fire", fire_shot, Vector2(500, 100))
	root.connect_node("loco_rate", 0, "locomotion")
	if _aim_legs:
		var space := AnimationNodeBlendSpace2D.new()
		space.min_space = Vector2(-1.0, -1.0)
		space.max_space = Vector2(1.0, 1.0)
		space.sync = true
		space.add_blend_point(clip.call("idle"), Vector2.ZERO, -1, "idle")
		space.add_blend_point(clip.call("walk"), Vector2(0.0, 1.0), -1, "forward")
		space.add_blend_point(clip.call("walk_back"), Vector2(0.0, -1.0), -1, "back")
		space.add_blend_point(clip.call("strafe_left"), Vector2(-1.0, 0.0), -1, "left")
		space.add_blend_point(clip.call("strafe_right"), Vector2(1.0, 0.0), -1, "right")
		root.add_node("aim_legs", space, Vector2(0, -200))
		root.add_node("aim_legs_rate", AnimationNodeTimeScale.new(), Vector2(130, -200))
		var legs := AnimationNodeBlend2.new()
		legs.filter_enabled = true
		for path in lower:
			legs.set_filter_path(path, true)
		root.add_node("legs", legs, Vector2(200, -100))
		root.connect_node("aim_legs_rate", 0, "aim_legs")
		root.connect_node("legs", 0, "loco_rate")
		root.connect_node("legs", 1, "aim_legs_rate")
		root.connect_node("air_blend", 0, "legs")
	else:
		root.connect_node("air_blend", 0, "loco_rate")
	root.connect_node("air_blend", 1, "air")
	root.connect_node("land_rate", 0, "land_clip")
	root.connect_node("land", 0, "air_blend")
	root.connect_node("land", 1, "land_rate")
	root.connect_node("aim_blend", 0, "land")
	root.connect_node("aim_blend", 1, "aim_clip")
	root.connect_node("fire", 0, "aim_blend")
	root.connect_node("fire", 1, "fire_clip")
	root.connect_node("output", 0, "fire")

	_tree = AnimationTree.new()
	_tree.name = "AnimationTree"
	_tree.tree_root = root
	model.add_child(_tree)
	_tree.anim_player = _tree.get_path_to(_player)
	_tree.active = true
	_tree.set("parameters/land_rate/scale", 1.0)
	_tree.set("parameters/air_blend/blend_amount", 0.0)
	_tree.set("parameters/loco_rate/scale", 1.0)
	if _aim_legs:
		_tree.set("parameters/aim_legs_rate/scale", 1.0)
		_tree.set("parameters/legs/blend_amount", 0.0)


## Ease in and out, for the landing's fades: no kink where it starts or ends.
static func _ease_curve() -> Curve:
	var curve := Curve.new()
	curve.add_point(Vector2(0.0, 0.0), 0.0, 0.0)
	curve.add_point(Vector2(1.0, 1.0), 0.0, 0.0)
	return curve


## The rifle is one mesh with one material, its two sight lenses opaque. Take
## their triangles out so the sight can be looked through: the reticle dot,
## just behind the rear lens, then hangs in the hood as in a real reflex sight.
func _open_sight() -> void:
	var body := rifle.find_child("rifle", true, false) as MeshInstance3D
	if body == null or not body.mesh is ArrayMesh:
		return
	var source := body.mesh as ArrayMesh
	var to_rifle := _relative(body, rifle)
	var opened := ArrayMesh.new()
	var removed := 0
	for surface in source.get_surface_count():
		var arrays := source.surface_get_arrays(surface)
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		var kept := PackedInt32Array()
		for t in range(0, indices.size(), 3):
			var lens := false
			for box: AABB in LENSES:
				var inside := true
				for k in 3:
					if not box.grow(0.0003).has_point(to_rifle * verts[indices[t + k]]):
						inside = false
						break
				if inside:
					lens = true
					break
			if lens:
				removed += 1
			else:
				kept.append_array([indices[t], indices[t + 1], indices[t + 2]])
		arrays[Mesh.ARRAY_INDEX] = kept
		opened.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		opened.surface_set_material(surface, source.surface_get_material(surface))
	if removed > 0:
		body.mesh = opened
	print_verbose("CharacterRig: %d lens triangles taken out of the sight" % removed)


func _attach_rifle() -> void:
	var hand := _bone_ending("RightHand")
	if hand == -1 or not ResourceLoader.exists(RIFLE):
		return
	var scene := load(RIFLE) as PackedScene
	if scene == null:
		return
	var attachment := BoneAttachment3D.new()
	attachment.name = "RightHandAttachment"
	skeleton.add_child(attachment)
	attachment.bone_name = skeleton.get_bone_name(hand)
	rifle = scene.instantiate() as Node3D
	rifle.name = "Rifle"
	attachment.add_child(rifle)
	# The skeleton may be scaled (centimetre files); the rifle is in metres.
	var scale_here := (model.transform * _relative(skeleton, model)).basis.get_scale().x
	scale_here = maxf(scale_here, 0.0001)
	rifle.transform = Transform3D(RIFLE_BASIS.scaled(Vector3.ONE / scale_here), RIFLE_OFFSET / scale_here)
	_open_sight()
	grip = LeftHandGrip.new()
	grip.name = "LeftHandGrip"
	skeleton.add_child(grip)
	if not grip.setup(skeleton, rifle):
		grip.queue_free()
		grip = null
	_hand_transform = rifle.transform
	_make_sling()
	arms = ArmsRelax.new()
	arms.name = "ArmsRelax"
	skeleton.add_child(arms)                     # last: over the grip and the clip's carry
	if not arms.setup(skeleton, self):
		arms.queue_free()
		arms = null


## Where the rifle rides when slung: across the back, the muzzle up behind the
## right shoulder and the stock down by the left hip, its sight facing out.
## Worked out in the rig's own frame (metres; the player faces -Z) from the
## upper spine's rest pose, then put in that bone's space.
func _make_sling() -> void:
	var spine := _bone_ending("Spine2")
	if spine == -1:
		spine = _bone_ending("Spine1")
	if spine == -1:
		return
	_sling = BoneAttachment3D.new()
	_sling.name = "SlingAttachment"
	skeleton.add_child(_sling)
	_sling.bone_name = skeleton.get_bone_name(spine)
	var rel := model.transform * _relative(skeleton, model)
	var rest := skeleton.get_bone_global_rest(spine)
	var at: Vector3 = rel * rest.origin
	var muzzle := (Vector3.UP * 0.82 + Vector3.RIGHT * 0.57).normalized()
	var out := Vector3.BACK - muzzle * Vector3.BACK.dot(muzzle)
	var y := out.normalized()
	var held := Basis(y.cross(muzzle), y, muzzle)
	var grip_at := at + Vector3.BACK * 0.19 + Vector3.LEFT * 0.07 + Vector3.DOWN * 0.16
	_sling_transform = (rel * rest).affine_inverse() * Transform3D(held, grip_at)
