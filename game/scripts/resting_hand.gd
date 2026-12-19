class_name RestingHand
extends RefCounted
## Relax a hand once it has left the rifle. The source clips keep the trigger
## hand closed even in the run. Put the twist in the forearm, keeping the
## wrist straight and the thumb forward when the arm hangs down.

const DIGITS := ["Thumb", "Index", "Middle", "Ring", "Pinky"]
const HANG := [0.18, 0.29, 0.16]
const PUMP := [0.51, 0.72, 0.43]

var _fore: int
var _wrist: int
var _palm_in_forearm: Vector3
var _joints := PackedInt32Array()
var _open: Array[Quaternion] = []
var _curled: Array[Quaternion] = []


func _init(sk: Skeleton3D, side: String, fore: int, wrist: int) -> void:
	_fore = fore
	_wrist = wrist
	# Hands point outwards, palms down in the rest pose.
	_palm_in_forearm = sk.get_bone_global_rest(fore).basis.inverse() * Vector3.DOWN
	for finger in DIGITS.size():
		for phalanx in 3:
			var suffix := "%sHand%s%d" % [side, DIGITS[finger], phalanx + 1]
			var index := LeftHandGrip._bone(sk, suffix)
			if index < 0:
				continue
			var rest := sk.get_bone_global_rest(index).basis.orthonormalized()
			var local := sk.get_bone_rest(index).basis.get_rotation_quaternion()
			var along := rest.y
			var axis := rest.inverse() * along.cross(Vector3.DOWN).normalized()
			if axis.is_zero_approx():
				continue
			var amount := 0.28 if finger == 0 else 0.63 + 0.13 * finger
			_joints.append(index)
			_open.append(local * Quaternion(axis, amount * HANG[phalanx]))
			_curled.append(local * Quaternion(axis, amount * PUMP[phalanx]))


func relax(sk: Skeleton3D, inside: Vector3, run: float, weight: float) -> void:
	var fore := sk.get_bone_global_pose(_fore)
	var along := (sk.get_bone_global_pose(_wrist).origin - fore.origin).normalized()
	var palm := (fore.basis * _palm_in_forearm).slide(along)
	var inward := inside.slide(along)
	if not palm.is_zero_approx() and not inward.is_zero_approx():
		var turn := palm.signed_angle_to(inward, along)
		fore.basis = Basis(along, turn * weight) * fore.basis
		sk.set_bone_global_pose(_fore, fore)
	var straight := sk.get_bone_rest(_wrist).basis.get_rotation_quaternion()
	sk.set_bone_pose_rotation(_wrist, sk.get_bone_pose_rotation(_wrist).slerp(straight, weight))
	for i in _joints.size():
		var at := _joints[i]
		var target := _open[i].slerp(_curled[i], run)
		sk.set_bone_pose_rotation(at, sk.get_bone_pose_rotation(at).slerp(target, weight))
