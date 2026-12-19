class_name LeftHandGrip
extends SkeletonModifier3D
## Puts the left hand on the rifle's fore grip, after the animation has played.
##
## Mixamo's rifle clips leave the left hand open under the weapon, and in the
## idle and walk clips it does not quite reach it. This modifier, a child of
## the Skeleton3D, runs after the AnimationTree has posed it:
##
##   1. turns the left hand so the palm faces the fore grip from the left,
##      fingers forward round the front of it;
##   2. bends the arm (an analytic two-bone IK, keeping the elbow on the side
##      the clip put it) so that palm lands on GRIP_AT;
##   3. wraps fingers and thumb around the grip, independent of clip curl.
##
## `weight` (0..1) is set by CharacterRig every frame: full while aiming,
## standing and walking, none at a run, where the clip carries the rifle in
## one hand.

## rifle.glb's own space: +Z muzzle, +Y up (tools/rifle_fit.gd has how it
## relates to rifle.py's gun space). The fore grip is a 35 mm post hanging
## under the handguard at z 0.306, from y 0.022 down to -0.054.
## Looking down the rifle's +Z axis, the shooter's left is local +X.
## Putting the palm on the other side turns the wrist nearly half a turn
## and puts the pinky above the index finger even with zero palm error.
const GRIP_AT := Vector3(0.031, -0.014, 0.300)
const FINGERS := Vector3(-0.12, -0.12, 1.0)
const PALM_FACES := Vector3(-1.0, 0.0, 0.0)
const FINGER_NAMES := ["Index", "Middle", "Ring", "Pinky", "Thumb"]
## Knuckles to fingertips in millimetres in the model's frame. Each joint
## aims along its segment. Its actual length always comes from the rig.
## The thumb comes round the back while the fingers fan across the front.
const WRAP := [
	[Vector3(-5, 9, 339), Vector3(-24, 8, 316), Vector3(-20, 7, 292)],
	[Vector3(-6, -12, 337), Vector3(-24, -13, 311), Vector3(-18, -13, 283)],
	[Vector3(-3, -32, 334), Vector3(-24, -32, 315), Vector3(-19, -31, 289)],
	[Vector3(10, -50, 331), Vector3(-11, -49, 330), Vector3(-22, -48, 315)],
	[Vector3(-3, 15, 259), Vector3(-31, 14, 277), Vector3(-31, 12, 304)],
]

var rifle: Node3D
var weight := 0.0
var carry := 0.0
var last_error := INF            # metres from the palm to GRIP_AT after the last solve (the pose is
                                 # only modified inside the modification, so measure it there)

var _arm := -1
var _fore := -1
var _hand := -1
var _right_hand := -1
var _left_arm := PackedInt32Array()
var _right_arm := PackedInt32Array()
var _fingers: Array[PackedInt32Array] = []


## Find the bones. False if the skeleton is not a Mixamo-style human.
func setup(skeleton: Skeleton3D, held: Node3D) -> bool:
	rifle = held
	_arm = _bone(skeleton, "LeftArm")
	_fore = _bone(skeleton, "LeftForeArm")
	_hand = _bone(skeleton, "LeftHand")
	_right_hand = _bone(skeleton, "RightHand")
	_left_arm = PackedInt32Array([_arm, _fore, _hand])
	_right_arm = PackedInt32Array(
		[_bone(skeleton, "RightArm"), _bone(skeleton, "RightForeArm"), _right_hand]
	)
	_fingers.clear()
	for finger in FINGER_NAMES:
		var chain := PackedInt32Array()
		for joint in 4:
			chain.append(_bone(skeleton, "LeftHand%s%d" % [finger, joint + 1]))
		_fingers.append(chain)
	return _arm != -1 and _fore != -1 and _hand != -1 and _right_hand != -1 and _has_knuckles()


func _has_knuckles() -> bool:
	for i in 4:
		if _fingers[i][0] == -1:
			return false
	return true


static func _bone(skeleton: Skeleton3D, suffix: String) -> int:
	for bone in skeleton.get_bone_count():
		var n := skeleton.get_bone_name(bone)
		var split := n.length() - suffix.length()
		if n.ends_with(suffix) and (split == 0 or n[split - 1] in [":", "_"]):
			return bone
	return -1


## Orthonormal frame with x along `forward` and z as close to `normal` as it can be.
static func _frame(forward: Vector3, normal: Vector3) -> Basis:
	var x := forward.normalized()
	var z := (normal - x * normal.dot(x)).normalized()
	return Basis(x, z.cross(x), z)


## The middle of the palm: between the wrist and the knuckles, nearer the knuckles.
func _palm(sk: Skeleton3D) -> Vector3:
	var wrist := sk.get_bone_global_pose(_hand).origin
	var knuckles := Vector3.ZERO
	for i in 4:
		knuckles += sk.get_bone_global_pose(_fingers[i][0]).origin
	return wrist.lerp(knuckles / 4.0, 0.62)


## The hand's own frame: fingers, and the way the palm faces (for a left hand
## the palm is on the side of -(fingers x index-to-pinky)).
func _hand_frame(sk: Skeleton3D) -> Basis:
	var wrist := sk.get_bone_global_pose(_hand).origin
	var fingers := sk.get_bone_global_pose(_fingers[1][0]).origin - wrist
	var index := sk.get_bone_global_pose(_fingers[0][0]).origin
	var across := sk.get_bone_global_pose(_fingers[3][0]).origin - index
	return _frame(fingers, -fingers.cross(across))


## Where the palm is, against where it should be, in metres of rifle space: for checks.
func palm_error() -> float:
	return last_error


func _process_modification() -> void:
	var sk := get_skeleton()
	if sk == null or rifle == null or _hand == -1 or weight <= 0.001:
		return
	if carry > 0.0 and -1 not in _right_arm:
		_lower(sk)
	# The rifle, in skeleton space: it rides on the right hand.
	var rifle_t := sk.get_bone_global_pose(_right_hand) * rifle.transform
	var rifle_rot := rifle_t.basis.orthonormalized()

	# 1. The turn that brings the hand from the clip's pose onto the handguard.
	var hand := sk.get_bone_global_pose(_hand)
	var want := _frame(rifle_rot * FINGERS, rifle_rot * PALM_FACES)
	var turn := Quaternion.IDENTITY.slerp(Quaternion(want * _hand_frame(sk).inverse()), weight)
	var palm_offset := _palm(sk) - hand.origin
	var goal := rifle_t * GRIP_AT - Basis(turn) * palm_offset
	goal = hand.origin.lerp(goal, weight)

	# 2. Keep the elbow under the palm and on the outside of the body.
	var down := rifle_rot * Vector3(0.38, -1.0, 0)
	_reach(sk, _left_arm, goal, Basis(turn) * hand.basis, down, weight)

	# 3. The idle and aim clips have different amounts of finger curl.
	# An additive curl drives the fingertips back through the palm in aim.
	var offset := _palm(sk) - rifle_t * GRIP_AT
	for index in _fingers.size():
		_wrap_digit(sk, index, rifle_t, offset)
	last_error = (rifle_t.affine_inverse() * _palm(sk)).distance_to(GRIP_AT)


func _wrap_digit(sk: Skeleton3D, index: int, mount: Transform3D, offset: Vector3) -> void:
	var chain := _fingers[index]
	for i in 3:
		if chain[i] == -1 or chain[i + 1] == -1:
			continue
		var pose := sk.get_bone_global_pose(chain[i])
		var end := sk.get_bone_global_pose(chain[i + 1]).origin
		var point: Vector3 = mount * (WRAP[index][i] * 0.001) + offset
		var aim := (point - pose.origin).normalized()
		var now := (end - pose.origin).normalized()
		if aim.is_zero_approx() or now.is_zero_approx():
			continue
		var bend := Quaternion.IDENTITY.slerp(Quaternion(now, aim), weight)
		pose.basis = Basis(bend) * pose.basis
		sk.set_bone_global_pose(chain[i], pose)


## Hold the rifle diagonally across the front of the coat in close quarters.
## The shoulder line follows the clip. A straight downward turn of the right
## arm would put the fore grip well beyond the reach of the other hand.
func _lower(sk: Skeleton3D) -> void:
	var left := sk.get_bone_global_pose(_arm).origin
	var right := sk.get_bone_global_pose(_right_arm[0]).origin
	var up := sk.global_basis.orthonormalized().inverse() * Vector3.UP
	var across := (right - left).slide(up).normalized()
	var front := up.cross(across)
	var metre := 1.0 / maxf(sk.global_basis.get_scale().x, 0.0001)
	var centre := (left + right) * 0.5
	var at := centre + (across * 0.04 + front * 0.294 - up * 0.184) * metre
	var axis := (front * 0.29 - across * 0.73 - up * 0.65).normalized()
	var mount := Transform3D(Basis.looking_at(-axis, up), at)
	var target := mount * rifle.transform.affine_inverse()
	var amount := weight * carry
	var hand := sk.get_bone_global_pose(_right_hand)
	var wrist := hand.interpolate_with(target, amount)
	_reach(sk, _right_arm, wrist.origin, wrist.basis, across * 0.43 - up, amount)


## Analytic two-bone solve, preserving the original segment lengths. Split
## the hand's axial twist with the forearm to avoid pinching the glove.
func _reach(
	sk: Skeleton3D,
	bones: PackedInt32Array,
	goal: Vector3,
	angle: Basis,
	bend_toward: Vector3,
	amount: float
) -> void:
	var wrist := sk.get_bone_global_pose(bones[2]).origin
	var upper := sk.get_bone_global_pose(bones[0])
	var root := upper.origin
	var elbow := sk.get_bone_global_pose(bones[1]).origin
	var la := root.distance_to(elbow)
	var lb := elbow.distance_to(wrist)
	var to_goal := goal - root
	var reach := clampf(to_goal.length(), absf(la - lb) + 1e-4, la + lb - 1e-4)
	var aim := to_goal.normalized()
	var bend := elbow - root
	var pole := bend - aim * bend.dot(aim)
	if pole.length_squared() < 1e-8:
		pole = upper.basis.x
	pole = pole.normalized()
	# Let the elbow come beneath the palm rather than across the chest.
	var down := bend_toward.slide(aim)
	if down.length_squared() > 0.0001:
		pole = pole.lerp(down.normalized(), 0.69 * amount).normalized()
	var cos_a := clampf((la * la + reach * reach - lb * lb) / (2.0 * la * reach), -1.0, 1.0)
	var new_elbow := root + aim * la * cos_a + pole * la * sqrt(1.0 - cos_a * cos_a)
	var new_wrist := root + aim * reach

	var swing := Quaternion((elbow - root).normalized(), (new_elbow - root).normalized())
	upper.basis = Basis(swing) * upper.basis
	sk.set_bone_global_pose(bones[0], upper)
	var fore := sk.get_bone_global_pose(bones[1])
	var wrist_now := sk.get_bone_global_pose(bones[2]).origin
	var from := (wrist_now - fore.origin).normalized()
	var toward := (new_wrist - fore.origin).normalized()
	fore.basis = Basis(Quaternion(from, toward)) * fore.basis
	# Roll the forearm into the turn. A large twist concentrated at the
	# wrist collapses the skinned cuff. This rotation preserves both ends.
	var neutral := fore.basis * sk.get_bone_rest(bones[2]).basis
	var delta := (angle * neutral.inverse()).orthonormalized()
	var twist := delta.get_rotation_quaternion()
	var axis := (new_wrist - new_elbow).normalized()
	var roll := 2.0 * atan2(axis.dot(Vector3(twist.x, twist.y, twist.z)), twist.w)
	fore.basis = Basis(axis, wrapf(roll, -PI, PI) * 0.7 * amount) * fore.basis
	sk.set_bone_global_pose(bones[1], fore)
	var placed := sk.get_bone_global_pose(bones[2])
	placed.basis = angle
	sk.set_bone_global_pose(bones[2], placed)
