class_name RoadRepair
extends RefCounted
## The old street mesh marks five resurfaced runs with flat quads. Use the
## same footprints, material and height for broken edges, packed aggregate
## and a thin tar seal. This also works where projected Decals are unavailable.

const ASPHALT := Color(0.93, 0.91, 0.876)
const SEAL := Color(0.57, 0.544, 0.516)
const TILE := 2.5

var _rng := RandomNumberGenerator.new()
var _mesh := SurfaceTool.new()
var _height: float
var _offset: Vector2


static func fit(town: Node3D, patches: Array) -> int:
	var node := town.get_node_or_null("road_patches") as MeshInstance3D
	if not node or not node.mesh or node.mesh.get_surface_count() != 1:
		return 0
	var surface := node.get_active_material(0) as StandardMaterial3D
	if not surface:
		return 0
	var finish := surface.duplicate() as StandardMaterial3D
	finish.vertex_color_use_as_albedo = true
	finish.vertex_color_is_srgb = true
	var builder := RoadRepair.new()
	builder._height = (node.global_transform * node.get_aabb().get_center()).y
	builder._rng.seed = 391
	builder._mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	for rect: Rect2 in patches:
		builder._cut(rect)
	builder._mesh.index()
	builder._mesh.generate_tangents()
	builder._mesh.set_material(finish)
	node.global_transform = Transform3D.IDENTITY
	node.mesh = builder._mesh.commit()
	return patches.size()


func _cut(r: Rect2) -> void:
	var centre := r.get_center()
	var corners := [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]
	var edge := PackedVector2Array()
	_offset = Vector2(_rng.randf(), _rng.randf())
	# Keep the order of the samples around the centre. Scale each radius
	# separately so a chip never reverses a triangle on a short side.
	for i in 4:
		var a: Vector2 = corners[i]
		var b: Vector2 = corners[(i + 1) % 4]
		var count := ceili(a.distance_to(b) / 0.109)
		var wave := 0.0
		for j in count:
			var p := a.lerp(b, float(j) / count)
			var corner := maxf(0.0, 1.0 - minf(j, count - j) * 0.34)
			wave = 0.66 * wave + _rng.randf_range(-0.034, 0.034)
			var nick := _rng.randf_range(0.031, 0.143) if _rng.randf() < 0.118 else 0.0
			edge.append(p + centre.direction_to(p) * (wave - corner * 0.152 - nick))
	var n := edge.size()
	var band := PackedVector2Array()
	var inner := PackedVector2Array()
	for p in edge:
		var v := p.direction_to(centre)
		band.append(p + v * _rng.randf_range(0.022, 0.076))
		inner.append(p + v * _rng.randf_range(0.097, 0.21))
	for i in n:
		var j := (i + 1) % n
		var pitch := SEAL * _rng.randf_range(0.8, 1.11)
		var faded := ASPHALT * _rng.randf_range(0.91, 1.047)
		_strip(edge[i], edge[j], band[i], band[j], pitch, SEAL)
		_strip(band[i], band[j], inner[i], inner[j], SEAL, faded)
		_point(inner[i], faded)
		_point(inner[j], faded)
		_point(centre, ASPHALT)


func _strip(a: Vector2, b: Vector2, c: Vector2, d: Vector2, outer: Color, inner: Color) -> void:
	_point(a, outer)
	_point(b, outer)
	_point(c, inner)
	_point(c, inner)
	_point(b, outer)
	_point(d, inner)


func _point(at: Vector2, shade: Color) -> void:
	shade.a = 1.0
	_mesh.set_color(shade)
	_mesh.set_uv(at / TILE + _offset)
	_mesh.set_normal(Vector3.UP)
	_mesh.add_vertex(Vector3(at.x, _height, at.y))
