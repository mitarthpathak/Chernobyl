extends SkeletonModifier3D
## Both arms hanging at the sides, for when the rifle is slung on the back
## (G, scripts/player.gd). The idle, walk and run clips all carry a rifle, so
## without this the hands would hold an empty space in front of the chest.
##
## After the animation, the aim pose and the left-hand grip: by `weight` each
## upper arm turns to hang down and a little out, each forearm to hang down
## with a slight bend at the elbow forward. The hands and fingers follow as the
## clip has them. Each arm swings a little against the leg on its own side,
## read from the thigh, so it keeps time with whatever clip the legs play.
## First the chest is turned square to the way the body faces: the rifle clips
## stand bladed, side-on to the target, which looks wrong with empty hands and
## swings the slung rifle round to one side.

const SIDES := ["Left", "Right"]
## Directions in the body's own frame: x out to that side, y up, z forward.
const UPPER := Vector3(0.16, -1.0, 0.02)
const FORE := Vector3(0.06, -1.0, 0.30)
const SWING := 0.55              # arm swing, against the thigh's forward lean

var weight := 0.0
var body: Node3D                 # the rig: its basis gives the body's right, up and forward

var _arms: Array[PackedInt32Array] = []    # per side: upper arm, forearm, hand
var _legs: Array[PackedInt32Array] = []    # per side: thigh, shin (empty: no swing)
var _spine := PackedInt32Array()


func setup(skeleton: Skeleton3D, rig: Node3D) -> bool:
	body = rig
	_arms.clear()
	_legs.clear()
	_spine.clear()
	for bone in AimPose.SPINE:
		var index := LeftHandGrip._bone(skeleton, bone)
		if index != -1:
			_spine.append(index)
	for side in SIDES:
		var chain := PackedInt32Array()
		for part in ["Arm", "ForeArm", "Hand"]:
			chain.append(LeftHandGrip._bone(skeleton, side + part))
		if not -1 in chain:
			_arms.append(chain)
		var leg := PackedInt32Array([LeftHandGrip._bone(skeleton, side + "UpLeg"), LeftHandGrip._bone(skeleton, side + "Leg")])
		if not -1 in leg:
			_legs.append(leg)
	return _arms.size() == 2


func _process_modification() -> void:
	var sk := get_skeleton()
	if sk == null or body == null or weight < 0.001:
		return
	var to_skeleton := sk.global_transform.basis.orthonormalized().inverse() * body.global_transform.basis.orthonormalized()
	var right := (to_skeleton * Vector3.RIGHT).normalized()
	var up := (to_skeleton * Vector3.UP).normalized()
	var forward := (to_skeleton * Vector3.FORWARD).normalized()
	if not _spine.is_empty():
		# square the chest: the line between the shoulders onto the body's right
		var across := sk.get_bone_global_pose(_arms[1][0]).origin - sk.get_bone_global_pose(_arms[0][0]).origin
		across -= up * across.dot(up)
		if across.length() > 0.0001:
			var angle := clampf(across.signed_angle_to(right, up), -0.9, 0.9) * weight
			var step := Basis(up, angle / float(_spine.size()))
			for bone in _spine:
				var pose := sk.get_bone_global_pose(bone)
				pose.basis = step * pose.basis
				sk.set_bone_global_pose(bone, pose)
	for i in _arms.size():
		var chain: PackedInt32Array = _arms[i]
		var out := -right if i == 0 else right
		var step := 0.0
		if _legs.size() == 2:
			var thigh := sk.get_bone_global_pose(_legs[i][1]).origin - sk.get_bone_global_pose(_legs[i][0]).origin
			if thigh.length() > 0.0001:
				step = -clampf(thigh.normalized().dot(forward), -0.6, 0.6) * SWING
		var upper := (out * UPPER.x + up * UPPER.y + forward * (UPPER.z + step)).normalized()
		var fore := (out * FORE.x + up * FORE.y + forward * (FORE.z + step * 1.4)).normalized()
		_point(sk, chain[0], chain[1], upper)
		_point(sk, chain[1], chain[2], fore)


## Turn `bone` so the line from it to `child` points along `wanted` (by weight).
## The bones below move with it.
func _point(sk: Skeleton3D, bone: int, child: int, wanted: Vector3) -> void:
	var pose := sk.get_bone_global_pose(bone)
	var now := sk.get_bone_global_pose(child).origin - pose.origin
	if now.length() < 0.0001:
		return
	var turn := Quaternion.IDENTITY.slerp(Quaternion(now.normalized(), wanted), weight)
	pose.basis = Basis(turn) * pose.basis
	sk.set_bone_global_pose(bone, pose)
