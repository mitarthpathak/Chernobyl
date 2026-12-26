class_name NatureKit
extends RefCounted
## The trees of projects/09-nature, ready to plant: white pines, hemlocks,
## maples, oaks, birches, saplings and bushes.
##
## `mesh(kind)` is the tree itself and `info(kind)` its size in metres. Far off
## a tree is its own picture on two crossed cards; all kinds share one mesh and
## one material for that, so a whole patch of mixed wood is one draw: see
## `far_batch`. Everything is loaded once and shared; `forget()` lets it go
## when the game quits.

const FOLDER := "res://assets/nature/"
const DIR := "res://scripts/nature/"

static var _meshes := {}
static var _info := {}
static var _sheet := Vector2i.ONE
static var _far_mesh: ArrayMesh


static func _load() -> void:
	if not _meshes.is_empty():
		return
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(FOLDER + "trees.json"))
	_info = data["trees"]
	_sheet = Vector2i(int(data["columns"]), int(data["rows"]))
	var foliage := _material("foliage", "foliage.gdshader", {"leaf_tex": "foliage.png", "leaf_nrm": "foliage_nor.png"})
	var birch := _material("birch", "stem.gdshader", {"bark_tex": "birch_bark.png", "bark_nrm": "birch_bark_nor.png"})
	var bark := _material("bark", "stem.gdshader", {})
	bark.set_shader_parameter("bark_tex", load("res://assets/town/textures/gen/bark_oak.png"))
	bark.set_shader_parameter("tile", Vector2(1.0, 1.6))
	bark.set_shader_parameter("tint", Vector3(0.62, 0.58, 0.54))
	var scene := (load(FOLDER + "trees.glb") as PackedScene).instantiate()
	for mi: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
		var mesh := mi.mesh as ArrayMesh
		for s in mesh.get_surface_count():
			var m := mesh.surface_get_material(s)
			match m.resource_name if m else "":
				"foliage": mesh.surface_set_material(s, foliage)
				"birch_bark": mesh.surface_set_material(s, birch)
				_: mesh.surface_set_material(s, bark)
		mesh.resource_name = "nature_" + String(mi.name)
		_meshes[String(mi.name)] = mesh
	scene.free()


static func _material(label: String, shader: String, textures: Dictionary) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.resource_name = "nature_" + label
	m.shader = load(DIR + shader)
	for t: String in textures:
		m.set_shader_parameter(t, load(FOLDER + textures[t]))
	return m


static func kinds() -> Array:
	_load()
	return _meshes.keys()


static func mesh(kind: String) -> Mesh:
	_load()
	return _meshes[kind]


## {height, radius, card, cell, heart, triangles}
static func info(kind: String) -> Dictionary:
	_load()
	return _info[kind]


## Copies of one kind, drawn together. `places` are their feet in the parent's
## space; the node stands in their middle, so that a visibility range is
## measured from there.
static func batch(kind: String, places: Array) -> MultiMeshInstance3D:
	var centre := _middle(places)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh(kind)
	mm.instance_count = places.size()
	for i in places.size():
		mm.set_instance_transform(i, (places[i] as Transform3D).translated(-centre))
	return _node(mm, centre, "nature_" + kind)


## The far stand-ins for any mixture of kinds. `trees` holds [kind, Transform3D].
static func far_batch(trees: Array) -> MultiMeshInstance3D:
	_load()
	var places := trees.map(func(t: Array) -> Transform3D: return t[1])
	var centre := _middle(places)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = _cards()
	mm.instance_count = trees.size()
	for i in trees.size():
		var d: Dictionary = _info[trees[i][0]]
		var size: float = d["card"]
		var half := minf(size * 0.5, float(d["radius"]) + 0.15)
		var tall := minf(size, float(d["height"]) + 0.2)
		var xf: Transform3D = trees[i][1]
		var dice := fposmod(xf.origin.x * 0.731 + xf.origin.z * 0.417, 1.0)
		mm.set_instance_transform(i, Transform3D(xf.basis * Basis.from_scale(Vector3(half, tall, half)),
			xf.origin - centre - xf.basis.y * 0.1))
		mm.set_instance_custom_data(i, Color(float(d["cell"]), half / size, tall / size, dice))
	var node := _node(mm, centre, "nature_far")
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return node


static func _node(mm: MultiMesh, at: Vector3, label: String) -> MultiMeshInstance3D:
	var node := MultiMeshInstance3D.new()
	node.name = label
	node.multimesh = mm
	node.position = at
	node.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
	return node


static func _middle(places: Array) -> Vector3:
	var centre := Vector3.ZERO
	for xf: Transform3D in places:
		centre += xf.origin
	return centre / maxf(places.size(), 1)


## Two cards standing across each other, a metre to each side and a metre tall.
static func _cards() -> ArrayMesh:
	if _far_mesh:
		return _far_mesh
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for side: Vector3 in [Vector3.RIGHT, Vector3.BACK]:
		for c: Vector2 in [Vector2(-1, 0), Vector2(1, 0), Vector2(1, 1), Vector2(-1, 0), Vector2(1, 1), Vector2(-1, 1)]:
			st.set_normal(Vector3.UP)
			st.add_vertex(side * c.x + Vector3.UP * c.y)
	var m := ShaderMaterial.new()
	m.resource_name = "nature_far"
	m.shader = load(DIR + "far_tree.gdshader")
	m.set_shader_parameter("cards", load(FOLDER + "tree_cards.png"))
	m.set_shader_parameter("sheet", Vector2(_sheet))
	st.set_material(m)
	_far_mesh = st.commit()
	_far_mesh.resource_name = "nature_far"
	return _far_mesh


## Let everything go (the game is quitting).
static func forget() -> void:
	_meshes.clear()
	_info.clear()
	_far_mesh = null
