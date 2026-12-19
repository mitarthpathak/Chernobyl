extends SkeletonModifier3D
## The body's own movement on top of the clips, after the aim pose and the
## left-hand grip (CharacterRig sets the inputs every frame):
##
##   - `weight`: the rifle slung (G). The idle, walk and run clips all carry a
##     rifle, so the chest is turned square (the rifle clips stand bladed) and
##     the arms are posed here instead: walking they hang and swing against
##     the leg on their own side (read from the thigh, so they keep time with
##     whatever the legs play); sprinting (`run` 0..1) the elbows bend to a
##     right angle and the arms pump hard, fore and aft, as in a real sprint;
##   - `lean` (x to the right, y forward, radians): the chest leans forward
##     into a sprint and into speeding up, back when stopping, and sideways
##     into a turn. The neck takes most of it back, so the head stays level
##     like a runner's. Not while aiming (`aim`): the rifle stays on the sight.
##     Slung, the forward lean is measured and set rather than added: the
##     rifle clips run crouched, a combat run, and an empty-handed sprint is
##     upright with a lean of ten degrees or so.

const SIDES := ["Left", "Right"]
## Directions in the body's own frame: x out to that side, y up, z forward.
const UPPER := Vector3(0.16, -1.0, 0.02)         # walking: hanging
const FORE := Vector3(0.06, -1.0, 0.30)
const UPPER_SPRINT := Vector3(0.14, -1.0, -0.05)   # sprinting: elbows back and bent
const FORE_SPRINT := Vector3(0.0, -0.05, 1.0)
const SWING := 0.55              # arm swing, against the thigh's forward lean
const SWING_SPRINT := 1.15
const HEAD_LEVEL := 0.75         # how much of the lean the neck takes back
const BASE_PITCH := 0.04         # slung, the trunk's own forward lean at a walk (radians)

var weight := 0.0
var run := 0.0
var lean := Vector2.ZERO
var aim := 0.0
var body: Node3D                 # the rig: its basis gives the body's right, up and forward

var _arms: Array[PackedInt32Array] = []    # per side: upper arm, forearm, hand
var _hands: Array[RestingHand] = []
var _legs: Array[PackedInt32Array] = []    # per side: thigh, shin (empty: no swing)
var _spine := PackedInt32Array()
var _neck := -1


func setup(skeleton: Skeleton3D, rig: Node3D) -> bool:
	body = rig
	_arms.clear()
	_hands.clear()
	_legs.clear()
	_spine.clear()
	for bone in AimPose.SPINE:
		var index := LeftHandGrip._bone(skeleton, bone)
		if index != -1:
			_spine.append(index)
	_neck = LeftHandGrip._bone(skeleton, "Neck")
	for side in SIDES:
		var chain := PackedInt32Array()
		for part in ["Arm", "ForeArm", "Hand"]:
			chain.append(LeftHandGrip._bone(skeleton, side + part))
		if not -1 in chain:
			_arms.append(chain)
			_hands.append(RestingHand.new(skeleton, side, chain[1], chain[2]))
		var leg := PackedInt32Array([
			LeftHandGrip._bone(skeleton, side + "UpLeg"),
			LeftHandGrip._bone(skeleton, side + "Leg")
		])
		if not -1 in leg:
			_legs.append(leg)
	return _arms.size() == 2


func _process_modification() -> void:
	var sk := get_skeleton()
	if sk == null or body == null:
		return
	var frame := body.global_transform.basis.orthonormalized()
	var to_skeleton := sk.global_transform.basis.orthonormalized().inverse() * frame
	var right := (to_skeleton * Vector3.RIGHT).normalized()
	var up := (to_skeleton * Vector3.UP).normalized()
	var forward := (to_skeleton * Vector3.FORWARD).normalized()
	_lean(sk, right, up, forward)
	if weight < 0.001:
		return
	if not _spine.is_empty():
		# square the chest: the line between the shoulders onto the body's right
		var left := sk.get_bone_global_pose(_arms[0][0]).origin
		var across := sk.get_bone_global_pose(_arms[1][0]).origin - left
		across -= up * across.dot(up)
		if across.length() > 0.0001:
			var angle := clampf(across.signed_angle_to(right, up), -0.9, 0.9) * weight
			_turn_spine(sk, Basis(up, angle / float(_spine.size())))
	var swing_amount := lerpf(SWING, SWING_SPRINT, run)
	for i in _arms.size():
		var chain: PackedInt32Array = _arms[i]
		var out := -right if i == 0 else right
		var step := 0.0
		if _legs.size() == 2:
			var hip := sk.get_bone_global_pose(_legs[i][0]).origin
			var thigh := sk.get_bone_global_pose(_legs[i][1]).origin - hip
			if thigh.length() > 0.0001:
				step = -clampf(thigh.normalized().dot(forward), -0.6, 0.6) * swing_amount
		var u := UPPER.lerp(UPPER_SPRINT, run)
		var f := FORE.lerp(FORE_SPRINT, run)
		var upper := (out * u.x + up * u.y + forward * (u.z + step)).normalized()
		# sprinting, the forearm keeps near its right angle to the upper arm as
		# it pumps: up in front of the chest, down by the hip behind
		var advance := f.z + step * lerpf(1.4, 0.3, run)
		var fore := (out * f.x + up * (f.y + step * 0.8 * run) + forward * advance).normalized()
		_point(sk, chain[0], chain[1], upper, weight)
		_point(sk, chain[1], chain[2], fore, weight)
		_hands[i].relax(sk, -out, run, weight)


## Lean the chest (a share on each spine bone), and level the head again.
func _lean(sk: Skeleton3D, right: Vector3, up: Vector3, forward: Vector3) -> void:
	if _spine.is_empty():
		return
	var amount := lean * (1.0 - aim)
	if weight > 0.001 and _neck != -1:
		# slung: from the trunk's lean in the clip to the lean wanted
		var trunk := sk.get_bone_global_pose(_neck).origin - sk.get_bone_global_pose(_spine[0]).origin
		var pitch_now := atan2(trunk.dot(forward), trunk.dot(up))
		amount.y = lerpf(amount.y, amount.y + BASE_PITCH - pitch_now, weight)
	if amount.length() < 0.0005:
		return
	var tilt := Basis(right, -amount.y) * Basis(forward, amount.x)
	var rotation := tilt.get_rotation_quaternion()
	var share := Basis(Quaternion.IDENTITY.slerp(rotation, 1.0 / float(_spine.size())))
	_turn_spine(sk, share)
	if _neck != -1:
		var neck := sk.get_bone_global_pose(_neck)
		neck.basis = Basis(Quaternion.IDENTITY.slerp(rotation.inverse(), HEAD_LEVEL)) * neck.basis
		sk.set_bone_global_pose(_neck, neck)


func _turn_spine(sk: Skeleton3D, step: Basis) -> void:
	for bone in _spine:
		var pose := sk.get_bone_global_pose(bone)
		pose.basis = step * pose.basis
		sk.set_bone_global_pose(bone, pose)


## Turn `bone` so the line from it to `child` points along `wanted` (by `amount`).
## The bones below move with it.
func _point(sk: Skeleton3D, bone: int, child: int, wanted: Vector3, amount: float) -> void:
	var pose := sk.get_bone_global_pose(bone)
	var now := sk.get_bone_global_pose(child).origin - pose.origin
	if now.length() < 0.0001:
		return
	var turn := Quaternion.IDENTITY.slerp(Quaternion(now.normalized(), wanted), amount)
	pose.basis = Basis(turn) * pose.basis
	sk.set_bone_global_pose(bone, pose)
