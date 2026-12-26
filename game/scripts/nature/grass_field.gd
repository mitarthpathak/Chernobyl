class_name GrassField
extends Node3D
## Real blades of grass on the lawns, the vacant lots and the road's verges, in
## a wide thin field and a narrow thick one round the camera.
##
## One mesh each and no work from frame to frame: grass.gdshader puts every
## tuft on the ground by itself, from the weather's map of the ground
## (SkyHeights) and a map made here once from the lawns' meshes: how much
## grows (their vertex colour says where the earth is bare) and how high (the
## overgrown lots). Climate hands over its map when it has one; until then
## there is no grass.

## Metres across, tufts a metre along one side, blades to a tuft.
const FIELDS := [
	{"side": 8.5, "tufts": 9.5, "blades": 8, "tall": 0.155, "wide": 0.0065},
	{"side": 27.0, "tufts": 3.6, "blades": 6, "tall": 0.20, "wide": 0.011},
]
## Share of the tufts that is drawn, by quality.
const SHARE := {"low": 0.35, "medium": 0.6, "high": 1.0, "ultra": 1.0}
## The town's lawns; a surface counts when its material is a lawn.
const LAWNS := ["ground_lawns", "ground_lawns_west", "ground_mill_road", "ground_mill_yard"]

var _nodes: Array[MultiMeshInstance3D] = []
var _materials: Array[ShaderMaterial] = []
var _quality := ""
var _main: Node


## `town` is town.gd's $Town, `heights` Climate's map of the ground.
static func sow(main: Node, town: Node3D, heights: SkyHeights) -> GrassField:
	if "--no-nature" in OS.get_cmdline_user_args() or DisplayServer.get_name() == "headless":
		return null
	var f := GrassField.new()
	f.name = "GrassField"
	f._main = main
	f.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	main.add_child(f)
	f._sow(town, heights)
	return f


func _sow(town: Node3D, heights: SkyHeights) -> void:
	var growth := growth_map(town)
	for i in FIELDS.size():
		var d: Dictionary = FIELDS[i]
		var m := ShaderMaterial.new()
		m.resource_name = "nature_grass"
		m.shader = load("res://scripts/nature/grass.gdshader")
		m.set_shader_parameter("growth", growth)
		m.set_shader_parameter("ground", load("res://assets/town/textures/withered_grass_diff_2k.jpg"))
		m.set_shader_parameter("side", d["side"])
		m.set_shader_parameter("tall", 1.0)
		m.set_shader_parameter("inner", 0.0 if i == 0 else float(FIELDS[0]["side"]))
		heights.give_to(m)
		_materials.append(m)
		var node := MultiMeshInstance3D.new()
		node.name = "grass_%d" % i
		node.multimesh = _tufts(d, m, i)
		node.custom_aabb = AABB(Vector3(-400, -60, -400), Vector3(800, 160, 800))
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		add_child(node)
		_nodes.append(node)


## Tufts scattered over the square, in no order, so that fewer of them is still an even field.
func _tufts(d: Dictionary, material: Material, salt: int) -> MultiMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = 700 + salt
	var side: float = d["side"]
	var n := int(side * float(d["tufts"]))
	var cell := side / n
	var spots := PackedVector2Array()
	for j in n:
		for i in n:
			spots.append(Vector2((i + rng.randf()) * cell, (j + rng.randf()) * cell))
	for i in range(spots.size() - 1, 0, -1):
		var k := rng.randi_range(0, i)
		var t := spots[i]
		spots[i] = spots[k]
		spots[k] = t
	var buffer := PackedFloat32Array()
	buffer.resize(spots.size() * 12)
	for i in spots.size():
		var b := i * 12
		buffer[b] = 1.0
		buffer[b + 5] = 1.0
		buffer[b + 10] = 1.0
		buffer[b + 3] = spots[i].x
		buffer[b + 11] = spots[i].y
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = _tuft(d, material, rng)
	mm.instance_count = spots.size()
	mm.buffer = buffer
	return mm


## A tuft: blades leaning out from one root, each a tapering strip of two parts.
func _tuft(d: Dictionary, material: Material, rng: RandomNumberGenerator) -> Mesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var tall: float = d["tall"]
	var spread := 0.5 / float(d["tufts"])
	for k in int(d["blades"]):
		var turn := rng.randf() * TAU
		var face := rng.randf() * TAU
		var root := Vector3(cos(turn), 0, sin(turn)) * spread * sqrt(rng.randf())
		var out := Vector3(cos(turn), 0, sin(turn))
		var side := Vector3(cos(face), 0, sin(face)) * float(d["wide"]) * rng.randf_range(0.7, 1.2)
		var high := tall * rng.randf_range(0.5, 1.15)
		var lean := rng.randf_range(0.05, 0.75) * high
		var dice := rng.randf()
		var mid := root + out * lean * 0.32 + Vector3(0, high * 0.55, 0)
		var tip := root + out * lean + Vector3(0, high, 0)
		for v: Array in [[root - side, 0.0], [root + side, 0.0], [mid + side * 0.75, 0.55], [root - side, 0.0], [mid + side * 0.75, 0.55],
				[mid - side * 0.75, 0.55], [mid - side * 0.75, 0.55], [mid + side * 0.75, 0.55], [tip, 1.0]]:
			st.set_normal(Vector3.UP)
			st.set_uv(Vector2(0.5, v[1]))
			st.set_color(Color(dice, 0, 0))
			st.add_vertex(v[0])
	st.set_material(material)
	return st.commit()


func _process(_delta: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var at := cam.get_global_transform_interpolated().origin
	for m in _materials:
		m.set_shader_parameter("eye", at)
	if _main and "quality" in _main and _main.quality != _quality:
		_quality = _main.quality
		for node in _nodes:
			node.multimesh.visible_instance_count = int(node.multimesh.instance_count * float(SHARE.get(_quality, 1.0)))


# --- Where it grows ----------------------------------------------------------------------------

## Red: how thick the grass is; green: how high it stands. The same squares as SkyHeights.
static func growth_map(town: Node3D) -> ImageTexture:
	var wide := SkyHeights.WIDE
	var deep := SkyHeights.DEEP
	var thick := PackedByteArray()
	var wild := PackedByteArray()
	thick.resize(wide * deep)
	wild.resize(wide * deep)
	for nm: String in LAWNS:
		var mi := town.get_node_or_null(nm) as MeshInstance3D
		if mi == null or mi.mesh == null:
			continue
		var xf := mi.global_transform
		for s in mi.mesh.get_surface_count():
			var own := mi.mesh.surface_get_material(s)
			var label := own.resource_name if own else ""
			if not label.begins_with("lawn"):
				continue
			var high := 200 if label.contains("overgrown") else (60 if label.contains("dead") else 110)
			var full := 0.62 if label.contains("leafy") else 0.92
			_spread(mi.mesh.surface_get_arrays(s), xf, thick, wild, full, high)
	var data := PackedByteArray()
	data.resize(wide * deep * 2)
	for i in wide * deep:
		data[i * 2] = thick[i]
		data[i * 2 + 1] = wild[i]
	return ImageTexture.create_from_image(Image.create_from_data(wide, deep, false, Image.FORMAT_RG8, data))


static func _spread(arrays: Array, xf: Transform3D, thick: PackedByteArray, wild: PackedByteArray, full: float, high: int) -> void:
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var colours: PackedColorArray = arrays[Mesh.ARRAY_COLOR] if arrays[Mesh.ARRAY_COLOR] else PackedColorArray()
	var index: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var at := PackedVector2Array()
	var amount := PackedFloat32Array()
	at.resize(points.size())
	amount.resize(points.size())
	for i in points.size():
		var p := xf * points[i]
		at[i] = Vector2((p.x - SkyHeights.X0) / SkyHeights.STEP - 0.5, (p.z - SkyHeights.Z0) / SkyHeights.STEP - 0.5)
		var bare := colours[i].a if i < colours.size() else 0.0
		amount[i] = full * (1.0 - smoothstep(0.25, 0.70, bare))
	var wide := SkyHeights.WIDE
	var deep := SkyHeights.DEEP
	for t in range(0, index.size(), 3):
		var a := at[index[t]]
		var b := at[index[t + 1]]
		var c := at[index[t + 2]]
		var area := (b - a).cross(c - a)
		if absf(area) < 1e-6:
			continue
		var x0 := maxi(0, ceili(minf(a.x, minf(b.x, c.x))))
		var x1 := mini(wide - 1, floori(maxf(a.x, maxf(b.x, c.x))))
		var y0 := maxi(0, ceili(minf(a.y, minf(b.y, c.y))))
		var y1 := mini(deep - 1, floori(maxf(a.y, maxf(b.y, c.y))))
		for y in range(y0, y1 + 1):
			for x in range(x0, x1 + 1):
				var p := Vector2(x, y)
				var u := (b - p).cross(c - p) / area
				var v := (c - p).cross(a - p) / area
				var w := 1.0 - u - v
				if u < -0.001 or v < -0.001 or w < -0.001:
					continue
				var k := y * wide + x
				thick[k] = int(255.0 * (u * amount[index[t]] + v * amount[index[t + 1]] + w * amount[index[t + 2]]))
				wild[k] = high
