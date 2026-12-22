extends SceneTree
## Bake the two wall decal normals from this checkout. No scene or renderer needed.
## From the repository root, after git lfs pull
## godot --headless --path game --script ../projects/03-town/domestic/relief.gd

const SOURCE := "res://assets/town/textures/gen/"
const OUT := "res://assets/town/domestic/"


func _initialize() -> void:
	var paint := _normal("peeling_paint", "peeling", 1024, 0.78, 2.4)
	var water := _normal("ceiling_water_stains", "stain", 512, 0.16, 0.58)
	quit(0 if paint == OK and water == OK else 1)


func _normal(source: String, dest: String, size: int, grain: float, strength: float) -> Error:
	var image := Image.new()
	var err := image.load_png_from_buffer(FileAccess.get_file_as_bytes(SOURCE + source + ".png"))
	if err != OK:
		return err
	image.convert(Image.FORMAT_RGBA8)
	# Keep the height flat outside the decal. A flake has a distinct edge
	# and surface grain. Dried water leaves a much shallower ridge.
	var pixels := image.get_data()
	var height := PackedByteArray()
	height.resize(pixels.size() / 4)
	for i in height.size():
		var p := i * 4
		var luma := (pixels[p] + 2.0 * pixels[p + 1] + pixels[p + 2]) / 1020.0
		height[i] = roundi(pixels[p + 3] * lerpf(1.0, luma, grain))
	var bump := Image.create_from_data(
		image.get_width(), image.get_height(), false, Image.FORMAT_L8, height
	)
	if bump.get_size() != Vector2i(size, size):
		bump.resize(size, size, Image.INTERPOLATE_LANCZOS)
	bump.convert(Image.FORMAT_RGBA8)
	bump.bump_map_to_normal_map(strength)
	bump.convert(Image.FORMAT_RGB8)
	return bump.save_png(OUT + dest + "_normal.png")
