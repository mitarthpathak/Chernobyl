class_name HouseShade
extends RefCounted
## The shadows of number 14, from two dozen meshes instead of six hundred surfaces.
##
## Every lamp in the house, the street lamps outside it and each stretch of
## moonlight draw all that is in their reach again for their shadows, most of them
## every frame: at the gate that was twelve of seventeen thousand draw calls. Only
## the doors ever move. So the rest is copied once, when the house is ready, into
## plain meshes that are not seen and only throw shadows, one to a corner of a
## room; the originals no longer do. The shadows are the same ones.

const CELL := Vector3(3.5, 2.7, 3.5)
const LARGE := 5.0                   # metres: walls and floors go together, whatever corner they are in


## `moves` says of a node whether it can move. Returns [surfaces, meshes made of them].
static func attach(house: Node3D, moves: Callable) -> Vector2i:
	var corners := {}                    # [corner, seen from both sides] -> [points, normals, index]
	var into := house.global_transform.affine_inverse()
	var layers := 0
	var taken := 0
	for part: MeshInstance3D in house.find_children("*", "MeshInstance3D", true, false):
		if part.mesh == null or part.skin or not part.is_visible_in_tree() or moves.call(part) \
				or not part.cast_shadow in [GeometryInstance3D.SHADOW_CASTING_SETTING_ON, GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED] or not _plain(part):
			continue
		var at := into * part.global_transform
		var box := at * part.get_aabb()
		var corner := Vector3i((box.get_center() / CELL).floor()) if box.size.length() < LARGE else Vector3i(99, floori(box.get_center().y / CELL.y), 99)
		var mirrored := at.basis.determinant() < 0.0
		for s in part.mesh.get_surface_count():
			if _clear(part.get_active_material(s)):
				continue
			# a sheet that shows from one side only throws a shadow from that side only
			var both := part.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED or _both_sides(part.get_active_material(s))
			var key := [corner, both]
			if not corners.has(key):
				corners[key] = [PackedVector3Array(), PackedVector3Array(), PackedInt32Array()]
			var all: Array = corners[key]
			var a := part.mesh.surface_get_arrays(s)
			var points: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			var normals: PackedVector3Array = a[Mesh.ARRAY_NORMAL] if a[Mesh.ARRAY_NORMAL] != null else PackedVector3Array()
			if normals.size() != points.size():
				normals.resize(points.size())
				normals.fill(Vector3.UP)
			var index: PackedInt32Array = a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
			if index.is_empty():
				index = PackedInt32Array(range(points.size()))
			var first: int = all[0].size()
			for i in index.size():
				index[i] += first
			all[0].append_array(at * points)
			all[1].append_array(Transform3D(at.basis.orthonormalized(), Vector3.ZERO) * normals)
			if mirrored:
				index.reverse()
			all[2].append_array(index)
			taken += 1
		layers |= part.layers
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for key: Array in corners:
		var plain := StandardMaterial3D.new()
		plain.resource_name = "shade"
		plain.cull_mode = BaseMaterial3D.CULL_DISABLED if key[1] else BaseMaterial3D.CULL_BACK
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = corners[key][0]
		arrays[Mesh.ARRAY_NORMAL] = corners[key][1]
		arrays[Mesh.ARRAY_INDEX] = corners[key][2]
		var made := ImporterMesh.new()
		made.add_surface(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, plain, "shade")
		if key[0].x != 99:                                       # the walls stay exact, or light finds a way past them
			made.generate_lods(25.0, 60.0, [])
		var node := MeshInstance3D.new()
		node.name = "Shade_%d_%d_%d%s" % [key[0].x, key[0].y, key[0].z, "_both" if key[1] else ""]
		node.mesh = made.get_mesh()
		node.layers = layers
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		node.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		house.add_child(node)
	return Vector2i(taken, corners.size())


static func _both_sides(m: Material) -> bool:
	return m is BaseMaterial3D and m.cull_mode == BaseMaterial3D.CULL_DISABLED


## Glass that is more clear than not lets the light by. (The porch lamp stands in a glass box,
## and thrown as a solid shadow that box kept all of its light in.)
static func _clear(m: Material) -> bool:
	return m is BaseMaterial3D and m.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED and m.albedo_color.a < 0.5


## Nothing with holes cut by a picture (it takes that picture to throw the shadow), and
## nothing that bends.
static func _plain(part: MeshInstance3D) -> bool:
	for s in part.mesh.get_surface_count():
		var m := part.get_active_material(s)
		if part.mesh.surface_get_primitive_type(s) != Mesh.PRIMITIVE_TRIANGLES:
			return false
		if m is BaseMaterial3D and m.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED and m.albedo_texture:
			return false
		if m is ShaderMaterial and (m.shader.code.contains("ALPHA") or m.shader.code.contains("discard") or m.shader.code.contains("VERTEX")):
			return false
	return true
