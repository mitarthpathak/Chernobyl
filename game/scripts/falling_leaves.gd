class_name FallingLeaves
extends GPUParticles3D
## Dry leaves round the camera: some come down out of the trees, some lie on
## the ground, and all of them go with the wind. In still air a few drift down
## and stay where they land; a gust lifts them and bowls them along the street
## until it drops or a wall stops them (scripts/climate/leaf_fall.gdshader).
##
## Climate gives them the map of the ground and the roofs (know()), so none
## falls through a ceiling. The leaves are the photo ones that hang on the trees
## (textures/gen/dead_leaves_atlas.png, 4 x 4).
## Fewer on Low (set_quality).

const LIFETIME := 16.0
const AREA := 34.0                 # width of the square they start in, metres

var _count_high := 420
var _count_low := 190


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	lifetime = LIFETIME
	preprocess = LIFETIME              # the air is already full of them on the first frame
	amount = _count_high
	randomness = 1.0
	local_coords = false
	fixed_fps = 0
	visibility_aabb = AABB(Vector3(-200.0, -60.0, -200.0), Vector3(400.0, 140.0, 400.0))
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	emitting = false                   # until the ground is known

	var motion := ShaderMaterial.new()
	motion.shader = load("res://scripts/climate/leaf_fall.gdshader")
	motion.set_shader_parameter("area", AREA)
	process_material = motion
	var look := ShaderMaterial.new()
	look.shader = load("res://scripts/climate/leaf_card.gdshader")
	look.set_shader_parameter("leaf_tex", load("res://assets/town/textures/gen/dead_leaves_atlas.png"))
	var quad := QuadMesh.new()
	quad.size = Vector2(1.0, 1.0)
	quad.material = look
	draw_pass_1 = quad


## Where the ground and the roofs are: from now on they fall.
func know(heights: SkyHeights) -> void:
	heights.give_to(process_material)
	_follow()
	emitting = true
	restart()


func set_quality(high: bool) -> void:
	amount = _count_high if high else _count_low


func _process(_delta: float) -> void:
	_follow()


func _follow() -> void:
	var cam := get_viewport().get_camera_3d()
	if cam:
		# where the camera is drawn (between physics steps), a little ahead of it
		var at := cam.get_global_transform_interpolated()
		(process_material as ShaderMaterial).set_shader_parameter("eye", at.origin - at.basis.z * Vector3(8.0, 0.0, 8.0))
