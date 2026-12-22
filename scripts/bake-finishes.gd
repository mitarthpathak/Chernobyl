extends SceneTree
## Offline data maps for the original photographic plates. Leaves all albedo
## pixels untouched. From the root, run with Godot 4.7.2 after git lfs pull:
## godot --headless --path game --script ../scripts/bake-finishes.gd
## Optionally select a subset by appending -- macadam aggregate

const PATH := "res://assets/finishes/"
# Normal strength, dry roughness, roughness variation, cavity strength.
const SETTINGS := {
	"macadam": [2.4, 0.78, 0.17, 1.4],
	"aggregate": [2.05, 0.81, 0.14, 1.25],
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


func _bake(key: String, settings: Array) -> bool:
	var src := Image.new()
	if src.load_png_from_buffer(FileAccess.get_file_as_bytes(PATH + key + ".png")) != OK:
		return false
	src.convert(Image.FORMAT_L8)
	var size := src.get_size()
	var scale := minf(1.0, 1024.0 / maxi(size.x, size.y))
	size = Vector2i(Vector2(size) * scale)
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
		var cavity := clampf(-pores - 0.74 * joints, 0.0, 0.42)
		var polish := clampf(2.9 * joints + 0.9 * pores, -1.0, 1.0)
		var rough: float = settings[1] - settings[2] * polish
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
