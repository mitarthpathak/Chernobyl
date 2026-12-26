extends SceneTree
## Offline data maps for the original photographic plates. Leaves all albedo
## pixels untouched. From the root, run with Godot 4.7.2 after git lfs pull:
## godot --headless --path game --script ../scripts/bake-finishes.gd
## Optionally select a subset by appending -- macadam aggregate

const PATH := "res://assets/finishes/"
# Normal strength, dry roughness, roughness variation, cavity strength.
const SETTINGS := {
	"dead_lawn": [2.48, 0.87, 0.10, 1.35],
	"mud_ground": [3.24, 0.76, 0.26, 2.03],
	"dead_leaves_atlas": [1.48, 0.83, 0.13, 1.13],
	"bark_oak": [3.6, 0.86, 0.12, 2.21],
	"tyre_rubber": [3.24, 0.78, 0.14, 1.71],
	"macadam": [2.4, 0.78, 0.17, 1.4],
	"aggregate": [2.05, 0.81, 0.14, 1.25],
	"sill": [2.65, 0.69, 0.24, 1.67],
	"sheathing": [2.15, 0.75, 0.18, 1.65],
	"kiln": [2.65, 0.84, 0.12, 1.8],
	"shingle": [1.84, 0.81, 0.11, 1.5],
	"eggshell": [1.76, 0.67, 0.22, 1.42],
	"rosehip": [0.47, 0.86, 0.06, 0.13],
	"pinstripe": [0.64, 0.85, 0.08, 0.18],
	"oak": [2.15, 0.49, 0.32, 1.72],
	"porcelain": [2.72, 0.31, 0.1, 1.42],
	"limewash": [2.1, 0.88, 0.09, 1.24],
	"walnut": [1.96, 0.42, 0.18, 1.02],
	"duck": [1.83, 0.77, 0.16, 0.74],
	"selvedge": [2.06, 0.81, 0.11, 0.7],
	"fisherman": [2.36, 0.87, 0.12, 0.75],
	"buffalo": [1.3, 0.85, 0.09, 0.29],
	"buckskin": [2.68, 0.58, 0.29, 1.23],
	"enamel": [1.69, 0.43, 0.42, 1.39],
}


func _initialize() -> void:
	var names := OS.get_cmdline_user_args()
	if names.is_empty():
		names = PackedStringArray(SETTINGS.keys())
	for key in names:
		if not key in SETTINGS or not _bake(key, SETTINGS[key]):
			push_error("Cannot bake %s" % key)
			quit(1)
			return
		print("Baked ", key)
	quit()


func _blur(light: Image, scale: int) -> PackedByteArray:
	var small := light.duplicate() as Image
	var size := light.get_size()
	small.resize(size.x / scale, size.y / scale, Image.INTERPOLATE_LANCZOS)
	small.resize(size.x, size.y, Image.INTERPOLATE_CUBIC)
	return small.get_data()


# In these red bricks, light mortar sits behind the face. Use the red
# component in excess of green as a clay mask, independent of brightness.
func _clay_weight(src: Image, size: Vector2i) -> PackedByteArray:
	var clay := src.duplicate() as Image
	clay.convert(Image.FORMAT_RGB8)
	clay.resize(size.x, size.y, Image.INTERPOLATE_LANCZOS)
	var weights := PackedByteArray()
	weights.resize(size.x * size.y)
	var rgb := clay.get_data()
	for i in weights.size():
		var chroma := float(rgb[3 * i] - rgb[3 * i + 1])
		weights[i] = roundi(255.0 * smoothstep(10.0, 45.0, chroma))
	return _blur(Image.create_from_data(size.x, size.y, false, Image.FORMAT_L8, weights), 3)


func _bake(key: String, settings: Array) -> bool:
	var src := Image.new()
	var file := PATH + key + ".png"
	if key in ["bark_oak", "tyre_rubber", "dead_lawn", "mud_ground", "dead_leaves_atlas"]:
		file = "res://assets/town/textures/gen/" + key + ".png"
	if src.load_png_from_buffer(FileAccess.get_file_as_bytes(file)) != OK:
		return false
	var size := src.get_size()
	var scale := minf(1.0, 1024.0 / maxi(size.x, size.y))
	size = Vector2i(Vector2(size) * scale)
	var clay := _clay_weight(src, size) if key == "kiln" else PackedByteArray()
	src.convert(Image.FORMAT_L8)
	src.resize(size.x, size.y, Image.INTERPOLATE_LANCZOS)
	var grain := src.get_data()
	var middle := _blur(src, 4)
	var broad := _blur(src, 24)
	var relief := PackedByteArray()
	var surface := PackedByteArray()
	relief.resize(grain.size())
	surface.resize(grain.size() * 3)
	# Separate pores and joints from broad changes of colour. A shadow
	# in a joint gives occlusion. Individual pale grains remain diffuse.
	for i in grain.size():
		var pores := (grain[i] - middle[i]) / 255.0
		var joints := (middle[i] - broad[i]) / 255.0
		if not clay.is_empty():
			joints = joints * 0.18 + (clay[i] / 255.0 - 0.8) * 0.31
		var cavity := clampf(-pores - 0.74 * joints, 0.0, 0.42)
		var polish := clampf(2.9 * joints + 0.9 * pores, -1.0, 1.0)
		var rough: float = settings[1] - settings[2] * polish
		if key == "porcelain":
			var grout := 1.0 - smoothstep(119.0, 173.0, float(grain[i]))
			rough = lerpf(rough, 0.88, grout)
		relief[i] = clampi(roundi(128 + 255 * (pores * 0.46 + joints * 0.88)), 0, 255)
		surface[3 * i] = clampi(roundi(255.0 * (1.0 - settings[3] * cavity)), 0, 255)
		surface[3 * i + 1] = clampi(roundi(255.0 * rough), 0, 255)
		# Blue is zero for these non-metal surfaces.
	var normal := Image.create_from_data(size.x, size.y, false, Image.FORMAT_L8, relief)
	normal.convert(Image.FORMAT_RGBA8)
	normal.bump_map_to_normal_map(settings[0])
	normal.convert(Image.FORMAT_RGB8)
	var orm := Image.create_from_data(size.x, size.y, false, Image.FORMAT_RGB8, surface)
	var base := PATH + key
	return normal.save_png(base + "_n.png") == OK and orm.save_png(base + "_orm.png") == OK
