extends SkeletonModifier3D
## The build of the man under the clothes, before anything else moves the
## bones (CharacterRig adds it first): MakeHuman's average male has narrow,
## sloping shoulders that the field jacket hangs off. Here the collarbones
## start further out and higher, which squares the shoulders and broadens
## the upper chest and back that are skinned to them.
##
## Only where the shoulder bones start moves: no bone is scaled. (A bone's
## pose has no shear, so a chest scaled across would twist everything the
## later modifiers turn: the spine lean, the aim.)

const SHOULDER_OUT := 0.03       # metres, each side
const SHOULDER_UP := 0.018
const SHOULDER_BACK := 0.006     # a little back: the chest open, not hunched

var body: Node3D                 # the rig: its basis gives the body's right, up and forward
var _shoulders: PackedInt32Array = []  # left, right


func setup(skeleton: Skeleton3D, rig: Node3D) -> bool:
	body = rig
	_shoulders = PackedInt32Array([LeftHandGrip._bone(skeleton, "LeftShoulder"), LeftHandGrip._bone(skeleton, "RightShoulder")])
	return not -1 in _shoulders


func _process_modification() -> void:
	var sk := get_skeleton()
	if sk == null or body == null:
		return
	var to_skeleton := sk.global_transform.basis.orthonormalized().inverse() * body.global_transform.basis.orthonormalized()
	var right := (to_skeleton * Vector3.RIGHT).normalized()
	var up := (to_skeleton * Vector3.UP).normalized()
	var back := (to_skeleton * Vector3.BACK).normalized()
	var metre := 1.0 / maxf(sk.global_transform.basis.get_scale().x, 0.0001)    # skeleton units per metre
	for i in 2:
		var side := -right if i == 0 else right
		var pose := sk.get_bone_global_pose(_shoulders[i])
		pose.origin += (side * SHOULDER_OUT + up * SHOULDER_UP + back * SHOULDER_BACK) * metre
		sk.set_bone_global_pose(_shoulders[i], pose)
