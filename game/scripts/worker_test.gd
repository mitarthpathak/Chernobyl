class_name WorkerTest
extends Node
## Exercise the shipped rig and modifiers at fixed animation times. Read the
## poses at skeleton_updated, before the modifier stack restores the clip.

const STEP := 1.0 / 60.0
const ACTIVE := ["idle", "walk", "carry", "carry walk", "aim", "aim walk", "first"]
const CLIPS := ["idle", "walk", "run", "rifle_aim", "jump", "fire", "land"]
const ANCHORS := [-0.267, 0.350]

var rig: CharacterRig
var sk: Skeleton3D
var tree: AnimationTree
var strap: MeshInstance3D
var _mode := ""
var _frame := 0
var _ok := true
var _poses := 0
var _grips := 0
var _max_gap := 0.0
var _min_order := INF
var _max_twist := 0.0
var _bad := 0
var _concealed := false
var _fired := false
var _indices := {}
var _head_scale := 0.0


static func start(parent: Node) -> void:
	var test := WorkerTest.new()
	parent.add_child(test)
	test._exercise.call_deferred()


func _check(label: String, ok: bool) -> void:
	_ok = _ok and ok
	print("TEST worker ", label, ": ", "PASS" if ok else "FAIL")


func _exercise() -> void:
	rig = CharacterRig.create()
	if not rig or not rig.grip or not rig.rifle or not rig.aim_pose:
		_check("complete player rig", false)
		get_tree().quit(1)
		return
	add_child(rig)
	sk = rig.skeleton
	tree = rig.model.get_node("AnimationTree")
	strap = rig.model.find_child("ShoulderSling", true, false)
	var worker := rig.model.find_child("Millworker", true, false) as MeshInstance3D
	_check("two skinned meshes", worker != null and strap != null)
	if not _ok:
		get_tree().quit(1)
		return
	_check("65 local rests and parents match the clip source", _same_rig())
	_check("six motion sources keep the rig without a second body", _motion_sources())
	if OS.has_feature("town"):
		_check("town export retains one set of six original maps", _shared_maps())
	_check("normal maps, tangent frames, dye and cap weights", _materials(worker))
	var player := rig.model.get_node("Clips") as AnimationPlayer
	for clip in CLIPS:
		_check("animation " + clip, player.has_animation(clip))
	for suffix in ["Head", "Spine2", "LeftHand", "RightHand", "LeftHandIndex1", "LeftHandPinky1"]:
		_indices[suffix] = LeftHandGrip._bone(sk, suffix)
	_check("required pose bones", not -1 in _indices.values())
	if not _ok:
		get_tree().quit(1)
		return
	tree.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	sk.modifier_callback_mode_process = Skeleton3D.MODIFIER_CALLBACK_MODE_PROCESS_MANUAL
	sk.skeleton_updated.connect(_measure)
	await _run_poses()
	_check("finite transforms across %d poses" % _poses, _poses >= 500 and _bad == 0)
	_check("palm gap %.2f mm in %d samples" % [_max_gap * 1000, _grips],
			_grips >= 200 and _max_gap < 0.005)
	_check("index above pinky, at least %.1f mm" % (_min_order * 1000),
			_grips > 0 and _min_order > 0.04)
	_check("wrist roll under 60 degrees, peak %.1f" % _max_twist,
			_grips > 0 and _max_twist < 60.0)
	_check("fire one-shot played", _fired)
	_check("first-person head hidden", _concealed)
	_check("third-person head restored", _head_scale > 0.95)
	_check("landed once", rig.landings == 1)
	print("TEST worker-selftest passed: ", _ok)
	await ErrorCatcher.quit_quietly(get_tree())


## Inspect the actual imports even if the player already has a fitted clip cache.
func _motion_sources() -> bool:
	for clip: String in CLIPS:
		if clip == "land":
			continue  # The landing comes from the final part of the jump.
		var scene := load(CharacterRig.DIR + clip + ".fbx") as PackedScene
		if not scene:
			return false
		var state := scene.get_state()
		var skeleton := false
		var motion := false
		for i in state.get_node_count():
			match state.get_node_type(i):
				&"Skeleton3D":
					skeleton = true
				&"AnimationPlayer":
					motion = true
				&"MeshInstance3D":
					return false
		if not skeleton or not motion:
			return false
	return true


## The FBX importer extracts identical textures beside every clip in the editor.
## Only the Town export preset filters those copies out of the pack.
func _shared_maps() -> bool:
	for id in [0, 1, 2, 4, 6, 7]:
		var suffix := "_%d.png" % id
		if not ResourceLoader.exists(CharacterRig.DIR + "character" + suffix):
			return false
		for clip: String in CLIPS:
			if clip != "land" and ResourceLoader.exists(CharacterRig.DIR + clip + suffix):
				return false
	return true


func _run_poses() -> void:
	var walk := Vector3.FORWARD * CharacterRig.WALK_SPEED
	var sprint := Vector3.FORWARD * CharacterRig.RUN_SPEED
	await _cycle("idle", 80)
	await _cycle("walk", 108, walk)
	await _cycle("sprint", 64, sprint)
	_check("support hand releases in sprint", rig.grip.weight < 0.01)
	rig.close_quarters = true
	await _cycle("carry", 68)
	await _cycle("carry walk", 108, walk)
	_check("low carry in a small room", rig.grip.carry > 0.99)
	rig.aiming = true
	await _cycle("aim", 80)
	_check("aim cancels low carry", rig.grip.carry < 0.01)
	rig.close_quarters = false
	await _cycle("aim walk", 100, walk)
	rig.fire()
	await _cycle("fire", 48)
	rig.first_person = true
	rig.look_pitch = 0.42
	await _cycle("first", 64)
	rig.first_person = false
	rig.look_pitch = 0.0
	rig.aiming = false
	rig.jump()
	await _cycle("takeoff", 10, Vector3.UP * CharacterRig.JUMP_SPEED, false)
	await _cycle("apex", 10, Vector3.ZERO, false)
	await _cycle("fall", 14, Vector3.DOWN * CharacterRig.JUMP_SPEED, false)
	await _cycle("land", 50)
	rig.set_equipped(false)
	await _cycle("slung", 54)
	_check("both webbing loops meet rifle", _sling_fits())
	await _cycle("running slung", 62, sprint)
	_check("slung while running", strap.visible and not rig.is_armed())
	rig.set_equipped(true)
	await _cycle("draw", 58)
	_check("webbing away, hands holding again", not strap.visible and rig.is_armed())


func _cycle(label: String, frames: int, v := Vector3.ZERO, grounded := true) -> void:
	_mode = label
	for i in frames:
		_frame = i
		rig.update(v, grounded, STEP)
		tree.advance(STEP)
		sk.advance(STEP)
		await get_tree().process_frame
		if label == "fire" and tree.get("parameters/fire/active"):
			_fired = true


func _pose(suffix: String) -> Transform3D:
	return sk.get_bone_global_pose(_indices[suffix])


func _measure() -> void:
	_poses += 1
	for i in sk.get_bone_count():
		var xf := sk.get_bone_global_pose(i)
		if not xf.is_finite() or xf.origin.length() > 3.0:
			_bad += 1
	_head_scale = _pose("Head").basis.get_scale().x
	if _mode == "first" and _head_scale < 0.01:
		_concealed = true
	if _frame < 30 or _mode not in ACTIVE:
		return
	_grips += 1
	_max_gap = maxf(_max_gap, rig.grip.palm_error())
	var mount := _pose("RightHand") * rig.rifle.transform
	var across := _pose("LeftHandIndex1").origin - _pose("LeftHandPinky1").origin
	_min_order = minf(_min_order, across.dot(mount.basis.y.normalized()))
	var wrist: int = _indices.LeftHand
	var delta := sk.get_bone_rest(wrist).basis.inverse() * sk.get_bone_pose(wrist).basis
	var q := delta.get_rotation_quaternion()
	var twist := wrapf(2.0 * atan2(q.y, q.w), -PI, PI)
	_max_twist = maxf(_max_twist, absf(rad_to_deg(twist)))


func _same_rig() -> bool:
	var scene := load(CharacterRig.SOURCE) as PackedScene
	if not scene:
		return false
	var original := scene.instantiate()
	var other: Skeleton3D = original.find_children("*", "Skeleton3D", true, false)[0]
	var matches := sk.get_bone_count() == 65 and other.get_bone_count() == 65
	for i in sk.get_bone_count():
		var n := other.find_bone(sk.get_bone_name(i))
		if n < 0:
			matches = false
			break
		var parent := sk.get_bone_parent(i)
		var reference := other.get_bone_parent(n)
		if parent >= 0 and reference >= 0:
			matches = matches and sk.get_bone_name(parent) == other.get_bone_name(reference)
		else:
			matches = matches and parent == reference
		var a := sk.get_bone_rest(i)
		var b := other.get_bone_rest(n)
		matches = matches and a.origin.distance_to(b.origin) < 0.0001
		for axis in 3:
			matches = matches and a.basis[axis].distance_to(b.basis[axis]) < 0.0001
	original.free()
	return matches


func _materials(worker: MeshInstance3D) -> bool:
	var wanted := ["skin", "hair", "eyes", "lashes", "canvas", "rib", "hide",
			"flannel", "boots", "hardware", "denim"]
	var crest := false
	for i in worker.mesh.get_surface_count():
		var m := worker.get_active_material(i) as StandardMaterial3D
		if not m or not m.albedo_texture or not m.vertex_color_use_as_albedo:
			return false
		wanted.erase(m.resource_name)
		if m.resource_name not in ["eyes", "lashes"] and not m.normal_enabled:
			return false
		if m.resource_name in CharacterLook.WEAVES:
			var plate: String = CharacterLook.WEAVES[m.resource_name][0]
			var base := SurfacePlates.DIRECTORY + plate
			if (
				m.albedo_texture.resource_path != base + ".png"
				or not m.normal_texture or m.normal_texture.resource_path != base + "_n.png"
				or not m.roughness_texture or m.roughness_texture.resource_path != base + "_orm.png"
				or m.roughness_texture != m.ao_texture
			):
				return false
		var data := worker.mesh.surface_get_arrays(i)
		if data[Mesh.ARRAY_TANGENT] == null or data[Mesh.ARRAY_COLOR] == null:
			return false
		if m.resource_name != "rib":
			continue
		var points: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
		var bones: PackedInt32Array = data[Mesh.ARRAY_BONES]
		for j in points.size():
			if points[j].y > 1.815:
				if not String(worker.skin.get_bind_name(bones[4 * j])).ends_with("_Head"):
					return false
				crest = true
	return wanted.is_empty() and crest


func _sling_fits() -> bool:
	if not strap.visible or rig.rifle.get_parent().name != "SlingAttachment":
		return false
	var spine: int = _indices.Spine2
	if rig.rifle.get_parent().bone_idx != spine:
		return false
	var slung := sk.get_bone_global_rest(spine) * rig.rifle.transform
	var errors := [INF, INF]
	for i in strap.mesh.get_surface_count():
		var data := strap.mesh.surface_get_arrays(i)
		var points: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
		var bones: PackedInt32Array = data[Mesh.ARRAY_BONES]
		var weights: PackedFloat32Array = data[Mesh.ARRAY_WEIGHTS]
		for j in points.size():
			if weights[4 * j] < 0.999:
				continue
			if strap.skin.get_bind_name(bones[4 * j]) != sk.get_bone_name(spine):
				continue
			for end in ANCHORS.size():
				var target: Vector3 = slung * (Vector3.BACK * ANCHORS[end])
				errors[end] = minf(errors[end], points[j].distance_to(target))
	return maxf(errors[0], errors[1]) < 0.006
