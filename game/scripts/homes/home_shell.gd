class_name HomeShell
extends Node3D
## The geometry of one occupied ground floor. Boxes carry the collision of
## smooth wall runs. Beading, jambs, stains and skirting never snag a capsule.

const WALLS := ["stripe", "paper", "plaster", "paint"]
const BROWNS := ["floor", "parquet", "carpet"]
const KITCHENS := ["lino", "rosette", "marble"]
const CASING := Color(0.77, 0.71, 0.59)
const SMALL := 0.001

var plan: HomePlan
var library: HomeLibrary
var layer: int
var structure := StaticBody3D.new()
var objects := StaticBody3D.new()
var clear_air: FogVolume
var rng := RandomNumberGenerator.new()
var finishes := {}
var fixtures: Array[Dictionary] = []
var wall_runs := {}
var switches: Dictionary[String, HomeRocker] = {}
var keepsakes: Array[MeshInstance3D] = []
var wear := MillKit.new()


func configure(floor_plan: HomePlan, parts: HomeLibrary, bit: int) -> void:
	plan = floor_plan
	library = parts
	layer = bit
	name = plan.lot
	transform = plan.frame
	rng.seed = plan.serial
	structure.name = "Partitions"
	objects.name = "Furniture"
	add_child(structure)
	add_child(objects)
	var size := Vector3(plan.width - 0.06, 0.106, plan.depth - 0.06)
	var centre := HomePlan.xyz(plan.bounds.get_center())
	collision(structure, centre - Vector3.UP * 0.053, size)
	collision(structure, centre + Vector3.UP * (plan.height + 0.053), size)


func build_room(key: String) -> void:
	var r := plan.rooms[key]
	wall_runs[key] = []
	var kit := MillKit.new()
	var wall := _wallpaper(key)
	var floor_key := _floor_type(key)
	finishes[key] = [wall, floor_key]
	var a := HomePlan.xyz(Vector2(r.position.x, r.end.y))
	var b := HomePlan.xyz(Vector2(r.end.x, r.position.y))
	kit.box(floor_key, a - Vector3.UP * 0.04, b, Color.WHITE, false, "-y+x-x+z-z")
	var ceiling := Vector3.UP * plan.height
	kit.box("ceiling", a + ceiling, b + ceiling + Vector3.UP * 0.04, CASING, false, "+y+x-x+z-z")
	for side in 4:
		_wall(kit, key, side, wall)
	_commit(kit, key)


func finish_wear() -> void:
	_commit(wear, "Wear", false)
	for key in plan.rooms:
		HomeRocker.install(self, key)
	wall_runs.clear()


func collision(body: StaticBody3D, at: Vector3, size: Vector3, basis_at := Basis()) -> void:
	var box := BoxShape3D.new()
	box.size = size
	var shape := CollisionShape3D.new()
	shape.shape = box
	shape.transform = Transform3D(basis_at, at)
	body.add_child(shape)


func _commit(kit: MillKit, label: String, shadows := true) -> void:
	if not kit.has_geometry():
		return
	var mesh := ArrayMesh.new()
	for key: String in kit._surfaces:
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, kit._surface_arrays(key))
		mesh.surface_set_material(mesh.get_surface_count() - 1, library.finish(key, plan.serial))
	var mi := MeshInstance3D.new()
	mi.name = label
	mi.mesh = mesh
	mi.layers = layer
	mi.cast_shadow = (
		GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
		if shadows
		else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	)
	add_child(mi)


func _wallpaper(room: String) -> String:
	match room:
		"Bath":
			return "ceramic" if plan.serial % 3 == 2 else "mint"
		"Kitchen":
			return "paint" if plan.serial % 3 == 1 else "plaster"
		"Hall", "Passage":
			return WALLS[plan.serial % WALLS.size()]
		"Living":
			return "stripe" if plan.serial % 5 < 2 else "paper"
		_:
			return WALLS[rng.randi_range(0, WALLS.size() - 1)]


func _floor_type(room: String) -> String:
	match room:
		"Bath":
			return "ceramic" if (plan.serial >> 18) % 2 else "mint"
		"Kitchen":
			# Use different bits from the cabinet and fabric choices. This
			# leaves the room random stream independent of the floor library.
			return KITCHENS[(plan.serial >> 27) % KITCHENS.size()]
		"Hall", "Passage":
			return "floor" if plan.serial % 3 != 1 else "parquet"
		_:
			return BROWNS[rng.randi_range(0, BROWNS.size() - 1)]


func _wall(kit: MillKit, key: String, side: int, paper: String) -> void:
	var rect := plan.rooms[key]
	var a := HomePlan.corner(rect, side)
	var length := a.distance_to(HomePlan.corner(rect, side + 1))
	var u: Vector2 = HomePlan.ALONG[side]
	var normal := Vector2(-u.y, u.x)
	var exterior := not plan.bounds.has_point(a + u * length * 0.5 - normal * 0.04)
	var thick := HomePlan.LINING if exterior else HomePlan.PLASTER
	var cuts: Array[Dictionary] = []
	for opening in plan.openings:
		var delta: Vector2 = opening.centre - a
		if absf(delta.cross(u)) > SMALL:
			continue
		var middle := delta.dot(u)
		if middle > 0.0 and middle < length:
			var start := middle - float(opening.span) * 0.5
			cuts.append({"cut": opening, "start": start, "end": middle * 2 - start})
	cuts.sort_custom(func(l: Dictionary, r: Dictionary) -> bool: return l.start < r.start)
	var cursor := 0.0
	var line := Run.new(self, kit, key, a, normal, thick, paper)
	for hole in cuts:
		line.wall(cursor, hole.start)
		line.opening(hole.start, hole.end, hole.cut)
		cursor = hole.end
	line.wall(cursor, length)


## Coordinates along a single wall. All four orientations use the same
## moulding profiles and the same distances from the structural plane.
class Run:
	var shell: HomeShell
	var kit: MillKit
	var kind: String
	var start: Vector2
	var normal: Vector2
	var axis: Vector2
	var depth: float
	var style: String
	var dado: String
	var h: float

	func _init(
		home: HomeShell,
		m: MillKit,
		room: String,
		at: Vector2,
		n: Vector2,
		thickness: float,
		wall: String
	) -> void:
		shell = home
		kit = m
		kind = room
		start = at
		normal = n
		axis = Vector2(n.y, -n.x)
		depth = thickness
		style = wall
		h = shell.plan.height
		if room == "Kitchen":
			dado = "mint"
		elif room in ["Hall", "Passage"] or (room == "Living" and shell.plan.serial % 2):
			dado = "panels"

	func point(u: float, inset: float, y: float) -> Vector3:
		return HomePlan.xyz(start + u * axis + normal * inset, y)

	func wall(a: float, b: float) -> void:
		if b - a < SMALL:
			return
		# Leave the architrave and inside corners clear of a switch plate.
		if b - a > 0.373:
			var edge := start + normal * depth
			shell.wall_runs[kind].append(
				{
					"start": edge + axis * (a + 0.186),
					"end": edge + axis * (b - 0.186),
					"normal": normal
				}
			)
		_plane(a, b, 0.0, h)
		_solid(a, b, 0.0, h)
		_base(a, b)
		if b - a > 1.2:
			_flaking(a, b, shell.rng.randf())

	## Only the painted or papered area can peel. Use the existing draw
	## even on tiled walls so the furniture seed stays the same.
	func _flaking(a: float, b: float, chance: float) -> void:
		if kind == "Bath" or chance >= 0.38:
			return
		var edge := hash([shell.plan.serial, start, a])
		var size := minf(lerpf(0.42, 0.84, chance / 0.38), b - a - 0.4)
		var x := a + 0.2 if edge & 1 else b - 0.2 - size
		var y := 0.92 if dado else 0.16
		y += 0.19 * float((edge >> 1) & 7) / 7.0
		_patch("peeling", x, y, size, 0.69 * size, 0.49)

	func opening(a: float, b: float, cut: Dictionary) -> void:
		var low: float = cut.sill
		var top: float = cut.top
		var window := low > 0.01
		_plane(a, b, top, h)
		_solid(a, b, 0.0 if window else top, h)
		if window:
			_plane(a, b, 0, low)
			_base(a, b)
			var rear := -depth if cut.state == "bay" else -0.079
			_band("white", a - 0.085, b + 0.085, low - 0.059, low + 0.008, rear, 0.077)
			_patch("stain", a, 0.14, b - a, low - 0.15, 0.49)
		for x in [a - 0.031, b + 0.031]:
			_band("white", x - 0.031, x + 0.031, low, top, -depth, 0.028)
			_band("trim", x - 0.025, x - 0.016, low, top, 0.026, 0.037)
		_band("white", a - 0.067, b + 0.067, top, top + 0.082, -depth, 0.03)
		_band("trim", a - 0.077, b + 0.077, top + 0.061, top + 0.076, 0.027, 0.051)
		if not window:
			_band("trim", a, b, 0.0, 0.012, -depth + 0.002, 0.027)

	func _base(a: float, b: float) -> void:
		_band("trim", a, b, 0, 0.116, 0, 0.019)
		_band("trim", a, b, 0.103, 0.123, 0.014, 0.025)

	func _plane(a: float, b: float, lo: float, top: float) -> void:
		_band(style, a, b, lo, top, -depth + 0.002, 0.0)
		if not dado.is_empty() and lo < 0.79:
			_band(dado, a, b, lo, minf(top, 0.79), 0.0, 0.006)
			if top > 0.84:
				_band("trim", a, b, 0.78, 0.821, 0.0, 0.024)
		if top > h - 0.01:
			_band("white", a, b, h - 0.056, h, 0.0, 0.043)

	func _solid(a: float, b: float, lo: float, hi: float) -> void:
		var p := point(a, 0.0, lo)
		var q := point(b, depth, hi)
		shell.collision(shell.structure, (p + q) * 0.5, (q - p).abs())

	func _band(
		mat: String, a: float, b: float, lo: float, hi: float, near: float, far: float
	) -> void:
		var p := point(a, depth + near, lo)
		var q := point(b, depth + far, hi)
		kit.box(mat, p.min(q), p.max(q), Color.WHITE, false, "", 0.28)

	func _patch(mat: String, a: float, bottom: float, w: float, high: float, alpha: float) -> void:
		var z := depth + (0.008 if dado and bottom < 0.79 else 0.002)
		shell.wear.quad(
			mat,
			point(a, z, bottom),
			point(a, z, bottom + high),
			point(a + w, z, bottom + high),
			point(a + w, z, bottom),
			Vector2(0, 1),
			Vector2.ZERO,
			Vector2(1, 0),
			Vector2.ONE,
			Color(0.63, 0.55, 0.43, alpha)
		)
