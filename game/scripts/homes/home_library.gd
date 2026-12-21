class_name HomeLibrary
extends RefCounted
## Shared meshes stay in model space. Each house has a small palette of
## overrides, so the same cupboard can be painted several different colours.

const MODEL := "res://assets/town/furnishings.glb"
const HOUSE := "res://assets/house/house_"
const LOCAL := "res://assets/town/domestic/"
const WOOD := "smoked_walnut_veneer"
const CLOTH := "rough_linen"
const WOOL := "dirty_carpet"
const STEEL := "rusty_metal_02"
const SHEET := "sheet"
const TILE := "tile_bathroom"
const DECAL := "decal"
const FIRST_VISIT := [
	MODEL,
	HOUSE + TILE + "_diff.jpg",
	HOUSE + TILE + "_nor.jpg",
	HOUSE + TILE + "_arm.jpg",
	PhotoTextures.GEN + "ceiling_water_stains.png",
	PhotoTextures.GEN + "peeling_paint.png",
	LOCAL + "stain_normal.png",
	LOCAL + "peeling_normal.png",
]
const MATERIALS := {
	# Colour, detail set, roughness, metal, UV scale.
	"home_oak": ["cabinet_diff.jpg", WOOD, 0.46, 0, 1.0],
	"home_pine": ["wood_mid_diff.jpg", WOOD, 0.6, 0, 1.0],
	"home_walnut": ["wood_dark_diff.jpg", WOOD, 0.4, 0, 1.0],
	"home_tweed": ["woven_cloth", CLOTH, 0.93, 0, 1.0],
	"home_check": ["fabric_pattern_05_diff_2k.jpg", CLOTH, 0.8, 0, 1.0],
	"home_linen": ["fabric_curtain_diff.jpg", CLOTH, 0.89, 0, 1.0],
	"home_soft": ["fabric_pillow_diff.jpg", CLOTH, 0.91, 0, 1.0],
	"home_denim": ["fabric_bed_diff.jpg", CLOTH, 0.95, 0, 1.0],
	"home_paper": ["wall_plaster_cream", CLOTH, 0.86, 0, 0.36],
	"home_brass": ["enamel_diff.jpg", STEEL, 0.42, 0.79, 1.0],
	"home_steel": ["metal_galv_diff.jpg", STEEL, 0.5, 0.58, 1.0],
	"home_porcelain": ["porcelain_diff.jpg", STEEL, 0.33, 0, 1.0],
	"home_glass": ["enamel_diff.jpg", STEEL, 0.24, 0.33, 1.0],
	"home_milk": ["enamel_diff.jpg", STEEL, 0.51, 0, 1.0],
	"home_wash": ["enamel_almond_diff.jpg", WOOD, 0.54, 0, 1.0],
	"home_print": ["@landscapes", CLOTH, 0.66, 0, 1.0],
	"home_quilt": ["@jacquard", CLOTH, 0.83, 0, 1.0],
	"rug": ["@medallion", WOOL, 0.93, 0, 1.0],
	"vine": ["@vine", WOOL, 0.95, 0, 1.0],
	"diamond": ["@diamond", WOOL, 0.91, 0, 1.0],
	"runner": ["carpet_runner_diff.jpg", WOOL, 1.0, 0, 1.0],
	"floor": ["hardwood_floor", "wood_floor_worn", 0.74, 0, 0.54],
	"parquet": ["factory_floorboards", "wood_floor_worn", 0.7, 0, 0.42],
	"carpet": ["carpet_worn", WOOL, 0.95, 0, 0.62],
	"lino": ["kitchen_lino", WOOL, 0.6, 0, 0.56],
	"rosette": ["@rosette", SHEET, 1.0, 0, 0.82],
	"marble": ["@marble", SHEET, 1.0, 0, 0.82],
	"ceramic": ["bathroom_tiles", "", 0.51, 0, 0.68],
	"mint": ["tile_bathroom_diff.jpg", TILE, 1.0, 0, 0.65],
	"ceiling": ["ceiling_plaster", "", 0.92, 0, 0.32],
	"paper": ["wallpaper_floral", "", 0.82, 0, 0.72],
	"stripe": ["wallpaper_stripes", "", 0.88, 0, 0.65],
	"plaster": ["wall_plaster_cream", "", 0.84, 0, 0.5],
	"paint": ["wall_paint_teal", "", 0.81, 0, 0.61],
	"panels": ["panel_wood_diff.jpg", "dark_paneled_wood", 0.64, 0, 0.54],
	"trim": ["wood_mid_diff.jpg", WOOD, 0.67, 0, 0.76],
	"white": ["enamel_almond_diff.jpg", WOOD, 0.66, 0, 1.0],
	"stain": ["ceiling_water_stains", DECAL, 0.87, 0, 1.0],
	"peeling": ["peeling_paint", DECAL, 0.79, 0, 1.0],
}
const FABRICS := [
	Color("844d42"), Color("748187"), Color("6a7056"), Color("997348"), Color("537068")
]
const CABINETS := [
	Color("8faaa0"), Color("cbc19c"), Color("929b77"), Color("b5bcc4"), Color("bb854f")
]
const CARPENTRY := [
	Color("c4a185"), Color("f4dfc0"), Color("e5d2b0"), Color("caa899"), Color("fff3db")
]

var meshes: Dictionary[String, Mesh] = {}
var _stock: Dictionary[String, StandardMaterial3D] = {}
var _finishes: Dictionary[String, StandardMaterial3D] = {}
var _requests: Array[String] = []


## Read the room-specific textures and furniture when the first house comes
## into range. Scene instantiation and material setup stay on the main thread.
func warm_up() -> void:
	if not meshes.is_empty():
		return
	if _requests.is_empty():
		for path in FIRST_VISIT:
			if ResourceLoader.load_threaded_request(path) == OK:
				_requests.append(path)
		# Poll on a later frame, even if the files are already cached.
		if not _requests.is_empty():
			return
	for path in _requests:
		if ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			return
	load_parts()


func preparing() -> bool:
	return not _requests.is_empty()


## Each successful request must be collected, even if the scene is closing.
func collect() -> Array[Resource]:
	var ready: Array[Resource] = []
	for path in _requests:
		ready.append(ResourceLoader.load_threaded_get(path))
	_requests.clear()
	return ready


func load_parts() -> void:
	if not meshes.is_empty():
		return
	# A teleport can skip the entire approach. Keep any prefetched resources
	# alive while load() resolves them from Godot's cache.
	var ready := collect()
	if not ready.is_empty():
		for key in ["mint", "stain", "peeling"]:
			finish(key, 0)
	var packed := load(MODEL) as PackedScene
	var gallery := packed.instantiate()
	for part: MeshInstance3D in gallery.find_children("*", "MeshInstance3D", true, false):
		meshes[String(part.name)] = part.mesh
	gallery.free()


func finish(key: String, serial: int) -> StandardMaterial3D:
	if not _stock.has(key):
		_stock[key] = _material(key)
	var tint := Color.WHITE
	match key:
		"home_wash":
			tint = CABINETS[serial % CABINETS.size()]
		"home_tweed":
			tint = FABRICS[(serial / 7) % FABRICS.size()]
		"home_oak", "trim":
			tint = CARPENTRY[(serial / 3) % CARPENTRY.size()]
		"rug", "vine", "diamond", "home_quilt":
			tint = CARPENTRY[(serial / 11) % CARPENTRY.size()]
		_:
			return _stock[key]
	var name := key + tint.to_html()
	if not _finishes.has(name):
		var mat := _stock[key].duplicate() as StandardMaterial3D
		mat.albedo_color = tint
		_finishes[name] = mat
	return _finishes[name]


func furnish(key: String, serial: int) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.name = key
	node.mesh = meshes[key]
	for i in node.mesh.get_surface_count():
		var name := node.mesh.surface_get_material(i).resource_name
		node.set_surface_override_material(i, finish(name, serial))
	return node


func _material(key: String) -> StandardMaterial3D:
	var spec: Array = MATERIALS[key]
	var m := StandardMaterial3D.new()
	m.resource_name = "dwelling_" + key
	m.vertex_color_use_as_albedo = true
	m.albedo_texture = _texture(spec[0])
	m.roughness = spec[2]
	m.metallic = spec[3]
	m.uv1_scale = Vector3(spec[4], spec[4], 1.0)
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	var family: String = spec[1]
	if family == DECAL:
		m.normal_texture = _texture("@" + key + "_normal")
		m.normal_scale = 0.55
	elif family == SHEET:
		# The two prints use the same embossed roll, four tiles per repeat.
		m.normal_texture = _texture("@sheet_normal")
		m.normal_scale = 0.53
		m.roughness_texture = _texture("@sheet_rough")
		m.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
	elif family == "":
		m.normal_texture = PhotoTextures.bump_normal(m.albedo_texture, 3.0)
		m.normal_scale = 0.49
	else:
		var size := "1k" if family == STEEL else "2k"
		var normal := "_nor" if family == TILE else "_nor_gl_" + size
		var packed := "_arm" if family == TILE else "_arm_" + size
		m.normal_texture = load(HOUSE + family + normal + ".jpg")
		m.normal_scale = 0.108 if family == STEEL else 0.39
		if family != STEEL:
			m.roughness_texture = load(HOUSE + family + packed + ".jpg")
			m.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
	m.normal_enabled = true
	if family == CLOTH or key in ["home_quilt", "home_wash"]:
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
	if key in ["stain", "peeling"]:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
		m.render_priority = 1
	return m


func _texture(file: String) -> Texture2D:
	if file.begins_with("@"):
		return load(LOCAL + file.substr(1) + ".png")
	if file.ends_with(".jpg"):
		return load(HOUSE + file)
	return PhotoTextures.tex(file + ".png")
