class_name PersonBody
extends Node3D
## The body of one of the people of Chernobyl: a model with its clips, what the
## hands hold, and a face. Townsperson walks it about, StreetCar seats it at
## the wheel.
##
## The model is a photographed, rigged person from Microsoft Rocketbox with
## motion captured for the same skeleton (projects/06-townsfolk). On top of the
## clip, code does what a clip cannot know about: an arm that carries something
## goes on carrying it while the legs walk, head and eyes turn to whoever comes
## near, the lids blink, the jaw moves with the words, breath shows in the cold.
## Cap, scarf and gloves are a mesh of their own on the same skeleton.

const DIR := "res://assets/people/"
const PELVIS := "Bip01 Pelvis"
const DRAWN := 70.0                  # metres: past this nobody is drawn or moved
const LID_ANGLE := 0.55              # radians the upper lid drops in a blink
const ONCE := ["look", "look_b", "cough", "scratch", "yawn", "dust", "shake", "face", "stretch", "nod", "deny", "shrug", "laugh",
	"think", "sit_look", "sit_think", "sit_shrug", "sit_down", "sit_up", "wave", "knock", "try_door", "listen_door", "sip",
	"writing", "picture", "turn_left", "turn_right", "about_left", "about_right"]
const BEAT := {"rake": 2.6, "sweep": 1.9}      # seconds of one stroke: such a clip starts over in step
const OVER := 0.6                    # seconds in which a long clip melts into its own beginning

## What can be held: the clip that shows how, the arms it takes, and the clips
## that have it in the hand already. `still` holds that clip at one moment.
const HOLDS := {
	"cup": {"over": "drink", "arms": "R", "own": ["drink", "sip"]},
	"umbrella": {"over": "umbrella", "arms": "L", "own": ["umbrella"]},
	"paper_open": {"over": "read", "arms": "LR", "own": ["read"]},
	"parcel": {"over": "carry", "arms": "LR", "own": ["carry"]},
	"bread_tray": {"over": "tray", "arms": "LR", "own": ["tray"]},
	"torch": {"over": "torch", "arms": "R", "own": ["torch"]},
	"cigarette": {"over": "smoke", "arms": "R", "own": ["smoke"]},
	"shopping_bag": {"over": "bag", "arms": "L", "own": ["bag"]},
	"suitcase": {"over": "bag", "arms": "L", "own": []},
	"handset": {"over": "phone", "arms": "R", "own": ["phone"]},
	"clipboard": {"over": "clipboard", "arms": "L", "own": ["clipboard", "writing"]},
	"camera": {"over": "picture", "arms": "R", "own": ["picture"], "still": 0.0},
	"rake": {"over": "rake", "arms": "LR", "own": ["rake"], "still": 0.0},
	"broom": {"over": "sweep", "arms": "LR", "own": ["sweep"], "still": 0.0},
	"pockets": {"over": "pockets", "arms": "LR", "own": ["pockets"]},        # nothing in the hands: they are in the jacket
	"fire": {"over": "warm", "arms": "LR", "own": ["warm"]},
	"up": {"over": "hands_up", "arms": "LR", "own": ["hands_up"]},
}

static var _motion := {}             # sex -> AnimationLibrary
static var _tables := {}             # motion.json
static var _grips := {}              # grips.json
static var _looks := {}              # name -> {part: Material}
static var _wraps := {}              # sex -> {name: [Mesh, Skin]}
static var _wool := {}               # knit, tweed -> Material


class Hold:
	var thing := ""
	var node: Node3D                 # in the hand
	var clip: Animation
	var bones := PackedInt32Array()
	var tracks := PackedInt32Array()
	var weight := 0.0
	var wanted := true
	var time := 0.0
	var still := -1.0
	var own: Array = []

var who := ""
var sex := "m"
var skeleton: Skeleton3D
var player: AnimationPlayer
var clip := ""                       # the one that plays, or played last
var target := Vector3.INF            # what they look at
var free := true                     # the head may turn
var dozing := false
var chilly := 0.0                    # how much of the breath shows
var holds: Array[Hold] = []
var wrapped := false                 # cap, scarf and gloves are on

var _rng := RandomNumberGenerator.new()
var _hands := {}                     # "L", "R" -> BoneAttachment3D
var _twin := false
var _late := 0.0
var _frame := 0
var _look := 0.0                     # 0 looking ahead .. 1 at the target
var _look_yaw := 0.0
var _look_pitch := 0.0
var _dart := Vector2.ZERO            # eyes never rest on one point
var _next_dart := 0.0
var _blink := 0.0
var _next_blink := 1.0
var _jaw := 0.0
var _words := ""
var _word_time := 0.0
var _word_span := 1.0
var _breath: CPUParticles3D
var _breathing := 0.0
var _wrap: MeshInstance3D
var _bones := {}
var _ahead := {}                     # bone -> the way it faces, in its own axes


static func forget() -> void:
	_motion.clear()
	_looks.clear()
	_wraps.clear()
	_wool.clear()


# --- The motion of everybody ----------------------------------------------------

static func table(of: String) -> Dictionary:
	if _tables.is_empty():
		_tables = (load(DIR + "motion.json") as JSON).data
		_grips = (load(DIR + "grips.json") as JSON).data
		for s: String in _grips:                     # a suitcase hangs from the fist like a bag
			var bag: Array = _grips[s]["shopping_bag"]["at"]
			_grips[s]["suitcase"] = {"hand": "L", "at": bag.duplicate()}
	return _tables[of]


## The motion of one sex: turning bones and the height of the hips, nothing else.
static func motion(of: String) -> AnimationLibrary:
	if _motion.has(of):
		return _motion[of]
	table(of)
	var scene := (load(DIR + "motion_%s.glb" % of) as PackedScene).instantiate()
	var source := scene.find_children("*", "AnimationPlayer", true, false)[0] as AnimationPlayer
	var library := AnimationLibrary.new()
	for name in source.get_animation_list():
		var a := source.get_animation(name).duplicate(true) as Animation
		for t in range(a.get_track_count() - 1, -1, -1):
			var path := a.track_get_path(t)
			var bone := path.get_concatenated_subnames()
			var type := a.track_get_type(t)
			if bone.is_empty() or type == Animation.TYPE_SCALE_3D or (type == Animation.TYPE_POSITION_3D and bone != PELVIS):
				a.remove_track(t)
			else:
				a.track_set_path(t, NodePath("Skeleton3D:" + bone))
		a.loop_mode = Animation.LOOP_NONE if name in ONCE else Animation.LOOP_LINEAR
		library.add_animation(name, a)
		if not name in ONCE and a.length > 5.0:      # it does not end where it began: two of it take turns
			library.add_animation(name + "~", a)
	scene.free()
	_motion[of] = library
	return library


static func _material(name: String, part: String) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	if part == "opacity":
		m.albedo_texture = load(DIR + name + "_hair.png")
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		m.alpha_scissor_threshold = 0.42
		m.alpha_antialiasing_mode = BaseMaterial3D.ALPHA_ANTIALIASING_ALPHA_TO_COVERAGE
		m.alpha_antialiasing_edge = 0.25
		m.roughness = 0.62                            # (every card has a face on both sides: no need to draw backs)
		m.metallic_specular = 0.3
		return m
	if part == "glasses":
		m.albedo_texture = load(DIR + name + "_glasses.png")
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.roughness = 0.12
		m.metallic_specular = 0.7
		return m
	m.albedo_texture = load(DIR + "%s_%s_diff.jpg" % [name, part])
	m.normal_enabled = true
	m.normal_texture = load(DIR + "%s_%s_nor.jpg" % [name, part])
	m.roughness_texture = load(DIR + "%s_%s_rough.jpg" % [name, part])
	m.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
	m.roughness = 1.0
	m.metallic_specular = 0.42
	if part == "head":
		m.subsurf_scatter_enabled = true              # Forward+: light bleeds a little through ears and nose
		m.subsurf_scatter_strength = 0.10
		m.subsurf_scatter_skin_mode = true
	return m


## The model of `name`: a Node3D facing +z with a Skeleton3D child, dressed.
static func model(name: String) -> Node3D:
	var root := Node3D.new()
	root.name = "Model"
	var scene := (load(DIR + name + ".glb") as PackedScene).instantiate()
	var bones := scene.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	bones.owner = null
	for n in bones.find_children("*", "", true, false):
		n.owner = null
	bones.get_parent().remove_child(bones)
	bones.name = "Skeleton3D"
	bones.transform = Transform3D.IDENTITY
	root.add_child(bones)
	scene.free()
	if not _looks.has(name):
		_looks[name] = {}
	for mesh: MeshInstance3D in bones.find_children("*", "MeshInstance3D", true, false):
		for s in mesh.mesh.get_surface_count():
			var part := String(mesh.mesh.surface_get_material(s).resource_name)
			if not _looks[name].has(part):
				_looks[name][part] = _material(name, part)
			mesh.set_surface_override_material(s, _looks[name][part])
		mesh.visibility_range_end = DRAWN
		mesh.visibility_range_end_margin = 4.0
		mesh.custom_aabb = AABB(Vector3(-0.9, -0.1, -0.9), Vector3(1.8, 2.1, 1.8))
	return root


static func clip_player(root: Node3D, of: String) -> AnimationPlayer:
	var p := AnimationPlayer.new()
	p.name = "Clips"
	root.add_child(p)
	p.root_node = NodePath("..")
	p.add_animation_library("", motion(of))
	p.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL      # the face is turned after the clip, never before
	return p


## A new body for one of the people in projects/06-townsfolk/cast.json.
static func make(name: String, of: String) -> PersonBody:
	var b := PersonBody.new()
	b.name = "Body"
	b.who = name
	b.sex = of
	b._rng.seed = hash(name)
	var root := model(name)
	b.add_child(root)
	b.skeleton = root.get_node("Skeleton3D")
	b.player = clip_player(root, of)
	for bone: String in ["Neck", "Head", "REye", "LEye", "MJaw", "REyeBlinkTop", "LEyeBlinkTop"]:
		var i := b.skeleton.find_bone("Bip01 " + bone)
		b._bones[bone] = i
		if i >= 0:
			b._ahead[bone] = b.skeleton.get_bone_global_rest(i).basis.inverse() * Vector3.BACK
	b._next_blink = b._rng.randf_range(0.5, 4.0)
	return b


# --- Against the cold -----------------------------------------------------------

## What everybody of one sex puts on, made to measure by projects/06-townsfolk/winter.py.
static func wraps(of: String) -> Dictionary:
	if not _wraps.has(of):
		var all := {}
		var scene := (load(DIR + "winter_%s.glb" % of) as PackedScene).instantiate()
		for m: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
			all[String(m.name)] = [m.mesh, m.skin]
		scene.free()
		_wraps[of] = all
	return _wraps[of]


static func wool(cloth: String) -> StandardMaterial3D:
	if not _wool.has(cloth):
		var m := StandardMaterial3D.new()
		m.albedo_texture = load(DIR + cloth + "_diff.jpg")
		m.vertex_color_use_as_albedo = true           # the dye
		m.normal_enabled = true
		m.normal_texture = load(DIR + cloth + "_nor.jpg")
		m.roughness = 0.96
		m.metallic_specular = 0.22
		m.rim_enabled = true                          # the fuzz catches the light at the edge
		m.rim = 0.28
		m.rim_tint = 0.65
		_wool[cloth] = m
	return _wool[cloth]


## Cap, scarf and gloves on, or off again.
func wrap_up(on: bool) -> void:
	if on == wrapped:
		return
	wrapped = on
	var mine: Array = wraps(sex).get(who, [])
	if _wrap == null and not mine.is_empty():
		_wrap = MeshInstance3D.new()
		_wrap.name = "Winter"
		_wrap.mesh = mine[0]
		_wrap.skin = mine[1]
		for s in _wrap.mesh.get_surface_count():
			_wrap.set_surface_override_material(s, wool(String(_wrap.mesh.surface_get_material(s).resource_name)))
		_wrap.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_wrap.visibility_range_end = DRAWN
		_wrap.visibility_range_end_margin = 4.0
		_wrap.custom_aabb = AABB(Vector3(-0.9, -0.1, -0.9), Vector3(1.8, 2.1, 1.8))
		skeleton.add_child(_wrap)
		_wrap.skeleton = NodePath("..")
	if _wrap:
		_wrap.visible = on


# --- Clips ----------------------------------------------------------------------

func has(name: String) -> bool:
	return player.has_animation(name)


## Go over to a clip. The same one again does nothing while it still plays.
func play(name: String, blend := 0.45, speed := 1.0) -> void:
	if not has(name):
		name = "idle"
	if name == clip and player.is_playing():
		player.speed_scale = speed
		return
	clip = name
	_twin = false
	player.speed_scale = speed
	player.play(name, blend)
	player.seek(0.0)


func length() -> float:
	return player.get_animation(clip).length if has(clip) else 0.0


func time() -> float:
	return player.current_animation_position if player.is_playing() else length()


func over() -> bool:
	return not player.is_playing()


## A long clip is a piece out of a longer day: its end does not meet its
## beginning. Shortly before the end the other of the pair starts, and they melt.
func _round_again() -> void:
	if not has(clip + "~") or not player.is_playing():
		return
	if player.current_animation_position < player.current_animation_length - OVER:
		return
	_twin = not _twin
	var beat: float = BEAT.get(clip, 0.0)
	player.play(clip + ("~" if _twin else ""), OVER * 0.8)
	player.seek(fposmod(-OVER, beat) if beat > 0.0 else 0.0)


# --- In the hands ---------------------------------------------------------------

func _hand(side: String) -> BoneAttachment3D:
	if not _hands.has(side):
		var a := BoneAttachment3D.new()
		a.name = "Hand" + side
		skeleton.add_child(a)
		a.bone_name = "Bip01 %s Hand" % side
		_hands[side] = a
	return _hands[side]


func holding(thing: String) -> Hold:
	for h in holds:
		if h.thing == thing:
			return h
	return null


## Take something into the hand. It stays there, whatever the legs do, until `drop`.
func hold(thing: String, tint := Color.WHITE, at_once := false) -> Node3D:
	var h := holding(thing)
	if h == null:
		var how: Dictionary = HOLDS[thing]
		h = Hold.new()
		h.thing = thing
		h.own = how["own"]
		h.still = how.get("still", -1.0)
		h.clip = motion(sex).get_animation(how["over"])
		h.time = _rng.randf() * h.clip.length
		for side: String in how["arms"]:
			for part: String in ["Clavicle", "UpperArm", "Forearm", "Hand", "Finger0", "Finger01", "Finger02", "Finger1", "Finger11", "Finger12",
					"Finger2", "Finger21", "Finger22", "Finger3", "Finger31", "Finger32", "Finger4", "Finger41", "Finger42"]:
				var bone := "Bip01 %s %s" % [side, part]
				var t := h.clip.find_track(NodePath("Skeleton3D:" + bone), Animation.TYPE_ROTATION_3D)
				var i := skeleton.find_bone(bone)
				if t >= 0 and i >= 0:
					h.bones.append(i)
					h.tracks.append(t)
		table(sex)
		var grip: Dictionary = _grips[sex].get(thing, {})
		if grip:
			var g: Array = grip["at"]
			h.node = Things.make(thing, tint)
			h.node.transform = Transform3D(Vector3(g[0], g[1], g[2]), Vector3(g[3], g[4], g[5]), Vector3(g[6], g[7], g[8]), Vector3(g[9], g[10], g[11]))
			if thing == "suitcase":
				h.node.transform *= Transform3D(Basis.IDENTITY, Vector3(0, -0.445, 0))
			_hand(grip["hand"]).add_child(h.node)
		holds.append(h)
	h.wanted = true
	if at_once:
		h.weight = 1.0
	return h.node


func drop(thing := "") -> void:
	for h in holds:
		if thing.is_empty() or h.thing == thing:
			h.wanted = false


func _carry(delta: float) -> void:
	for n in range(holds.size() - 1, -1, -1):
		var h := holds[n]
		h.weight = move_toward(h.weight, 1.0 if h.wanted else 0.0, delta * 2.6)
		if h.weight <= 0.0 and not h.wanted:
			if h.node:
				h.node.queue_free()
			holds.remove_at(n)
			continue
		h.time = fposmod(h.time + delta, h.clip.length)
		if h.node:
			h.node.visible = h.weight > 0.35
			if h.thing == "umbrella":                 # it goes up
				var open := smoothstep(0.35, 1.0, h.weight)
				h.node.scale = Vector3(lerpf(0.12, 1.0, open), lerpf(1.12, 1.0, open), lerpf(0.12, 1.0, open))
		if clip in h.own:
			h.time = time()
			continue
		var at := h.still if h.still >= 0.0 else h.time
		# the last second leads back to the first
		var back := smoothstep(h.clip.length - 1.0, h.clip.length, at) if h.still < 0.0 else 0.0
		var w := smoothstep(0.0, 1.0, h.weight)
		for k in h.bones.size():
			var q := h.clip.rotation_track_interpolate(h.tracks[k], at)
			if back > 0.0:
				q = q.slerp(h.clip.rotation_track_interpolate(h.tracks[k], at - h.clip.length + 1.0), back)
			if w < 1.0:
				q = skeleton.get_bone_pose_rotation(h.bones[k]).slerp(q, w)
			skeleton.set_bone_pose_rotation(h.bones[k], q)


# --- Frame by frame -------------------------------------------------------------

## `gap` is how far the eye is: from afar a body moves in fewer steps, and has no face.
func advance(delta: float, gap := 0.0) -> void:
	_frame += 1
	_late += delta
	var every := 1 if gap < 28.0 else (2 if gap < 45.0 else 3)
	if _frame % every:
		return
	delta = _late
	_late = 0.0
	_round_again()
	player.advance(delta)
	if holds:
		_carry(delta)
	if gap < 18.0:
		_face(delta)
	_breathe(delta, gap < 16.0)
	if _wrap:                                         # near by, the peak of a cap shades the eyes
		_wrap.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if gap < 12.0 else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## Say something: the mouth follows the letters for that many seconds.
func speak(words: String, seconds: float) -> void:
	_words = words.to_lower()
	_word_time = 0.0
	_word_span = maxf(seconds, 0.1)


func hush() -> void:
	_words = ""


func _mouth(delta: float) -> float:
	if _words.is_empty():
		return 0.0
	_word_time += delta
	if _word_time >= _word_span:
		_words = ""
		return 0.0
	var c := _words[mini(int(_word_time / _word_span * _words.length()), _words.length() - 1)]
	if c in "a":
		return 1.0
	if c in "oe":
		return 0.75
	if c in "iuy":
		return 0.45
	if c in "mbp.,;:?!-":
		return 0.0
	return 0.22


func _face(delta: float) -> void:
	var head: int = _bones["Head"]
	var eye_level := skeleton.get_bone_global_pose(head).origin
	var yaw := 0.0
	var pitch := 0.0
	var on := 0.0
	if target != Vector3.INF and free:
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
	_next_dart -= delta
	if _next_dart < 0.0:
		_next_dart = _rng.randf_range(0.5, 2.4)
		_dart = Vector2(_rng.randf_range(-0.05, 0.05), _rng.randf_range(-0.03, 0.03)) * (1.0 if weight > 0.5 else 3.0)
	for eye: String in ["REye", "LEye"]:
		_rest(eye)
		if weight > 0.5:
			_aim(eye, _look_yaw + _dart.x, _look_pitch + _dart.y, weight, 0.42)
		else:
			_glance(eye)
	_lids(delta)
	if _bones["MJaw"] >= 0:
		_jaw = lerpf(_jaw, _mouth(delta), 1.0 - exp(-20.0 * delta))
		_rest("MJaw")
		_tip("MJaw", _jaw * 0.11)


func _rest(bone: String) -> void:
	var i: int = _bones[bone]
	if i >= 0:
		skeleton.set_bone_pose_rotation(i, skeleton.get_bone_rest(i).basis.get_rotation_quaternion())


## Eyes that wander a little from where the head points.
func _glance(bone: String) -> void:
	var i: int = _bones[bone]
	if i < 0:
		return
	var facing: Vector3 = (skeleton.get_bone_global_pose(i).basis * _ahead[bone]).normalized()
	var side := Vector3(-facing.z, 0.0, facing.x).normalized()
	_spin(i, Basis(Vector3.UP, _dart.x) * Basis(side, _dart.y))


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
	if dozing:
		shut = maxf(shut, 0.7)
	for lid: String in ["REyeBlinkTop", "LEyeBlinkTop"]:
		if _bones[lid] >= 0:
			_rest(lid)
			_tip(lid, shut * LID_ANGLE)


## In the cold every breath out is a small cloud.
func _breathe(delta: float, near: bool) -> void:
	if not near or chilly < 0.08:
		if _breath:
			_breath.emitting = false
		return
	if _breath == null:
		_breath = Things.vapour(Color(0.80, 0.84, 0.90, 0.16), 0.30, 14, 1.5, 0.12)
		add_child(_breath)
	_breathing += delta / (2.4 if player.speed_scale > 1.2 or clip in ["run", "jog", "walk_fast"] else 3.7)
	var phase := fposmod(_breathing, 1.0)
	var out := phase < 0.30 or not _words.is_empty()
	_breath.emitting = out
	if out:
		var head := skeleton.get_bone_global_pose(_bones["Head"])
		var facing: Vector3 = (head.basis * _ahead["Head"]).normalized()
		var mouth := head.origin + facing * 0.13 + Vector3(0, 0.02, 0)
		_breath.position = skeleton.transform * mouth
		_breath.direction = (facing + Vector3(0, -0.12, 0)).normalized()
		_breath.initial_velocity_min = 0.25
		_breath.initial_velocity_max = 0.55
		(_breath.mesh as QuadMesh).size = Vector2.ONE * lerpf(0.16, 0.30, chilly)
