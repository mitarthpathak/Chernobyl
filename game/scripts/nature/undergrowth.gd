class_name Undergrowth
extends RefCounted
## What grows below the trees, between the town's last fences and the dark of
## the wood (WorldSurround calls build()): young maples and birches, thickets
## with their last leaves on, small hemlocks, bracken gone rusty, green wood
## ferns, goldenrod and asters gone to seed, and cattails and reeds where the
## ground lies low.
##
## Nothing here is solid and nothing stands where the player can walk: the
## first plants start MARGIN metres outside the walls. Batches of CHUNK metres;
## WorldSurround fades them with the distance and the quality setting.

const FOLDER := "res://assets/nature/"
const MARGIN := 2.2
const REACH := 34.0
const CHUNK := 24.0
## Metres at which the young trees and the plants fade, by quality.
const TREES := {"high": 62.0, "low": 40.0}
const PLANTS := {"high": 44.0, "low": 27.0}
## plant -> [cell across, cell down, height, how many cards or fronds]
const SHEET := {
	"bracken": [0, 0, 0.95, 7], "fern": [2, 0, 0.62, 9], "goldenrod": [0, 1, 1.25, 3],
	"aster": [1, 1, 0.95, 3], "cattail": [2, 1, 1.75, 3], "reed": [3, 1, 2.10, 3]}

static var _plant_meshes := {}

var s: WorldSurround
var rng := RandomNumberGenerator.new()
var stats := {}
var _lots := {}                # [square, what] -> Array[Transform3D]
var _kinds := WoodKinds.new()
var _patches := FastNoiseLite.new()
var _damp := FastNoiseLite.new()


func _init(surround: WorldSurround) -> void:
	s = surround
	rng.seed = 1031
	_patches.seed = 58
	_patches.frequency = 0.055
	_damp.seed = 95
	_damp.frequency = 0.034


func build() -> Dictionary:
	if "--no-nature" in OS.get_cmdline_user_args():
		return {}
	var t0 := Time.get_ticks_msec()
	var box := Rect2(WorldSurround.PLAY[0])
	for r: Rect2 in WorldSurround.PLAY:
		box = box.merge(r)
	box = box.grow(REACH)
	var step := 2.3
	var z := box.position.y
	while z < box.end.y:
		var x := box.position.x
		while x < box.end.x:
			var p := Vector2(x + rng.randf_range(-1.1, 1.1), z + rng.randf_range(-1.1, 1.1))
			var roll := rng.randf()
			x += step
			var away := s.play_distance(p)
			if away < MARGIN or away > REACH or s.in_buildings(p):
				continue
			_grow(p, away, roll)
		z += step
	for key: Array in _lots:
		var what: String = key[1]
		var node: MultiMeshInstance3D
		if SHEET.has(what):
			node = _batch(_plant(what), _lots[key], "undergrowth_" + what)
			s.ranged.append([node, PLANTS, false])
		else:
			node = NatureKit.batch(what, _lots[key])
			s.ranged.append([node, TREES, what == "hemlock_c"])
		node.visibility_range_end_margin = 3.0
		s.add_child(node)
	stats["batches"] = _lots.size()
	stats["ms"] = Time.get_ticks_msec() - t0
	return stats


## What comes up at p, if anything: by the light (the edge has more), by the
## trees overhead and by how low the ground lies.
func _grow(p: Vector2, away: float, roll: float) -> void:
	var patch := _patches.get_noise_2d(p.x, p.y)
	var edge := 1.0 - smoothstep(4.0, REACH, away)
	if roll > lerpf(0.14, 0.62, edge) * lerpf(0.35, 1.45, clampf(patch * 1.4 + 0.5, 0.0, 1.0)):
		return
	var at := s.spot(p)
	if at == Vector3.INF:
		return
	var over := _kinds.at(p, 0.25)                   # what the grove round here is
	var dark := over.begins_with("pine") or over.begins_with("hemlock")
	var low := _damp.get_noise_2d(p.x, p.y) > 0.30
	var dice := rng.randf()
	if low and dice < 0.80:
		_several("cattail" if dice < 0.36 else "reed", at, rng.randi_range(3, 7), 1.1)
	elif dark:
		if dice < 0.20:
			_one("hemlock_c", at, rng.randf_range(0.45, 1.15))
		elif dice < 0.78:
			_several("fern", at, rng.randi_range(1, 4), 0.9)
		else:
			_several("bracken", at, rng.randi_range(1, 3), 1.2)
	elif dice < 0.17:
		_one(["sapling_gold", "sapling_oak", "sapling_birch"][rng.randi_range(0, 2)], at, rng.randf_range(0.7, 1.45))
	elif dice < 0.33:
		_one(["bush_red", "bush_oak", "bush_gold", "bush_oak"][rng.randi_range(0, 3)], at, rng.randf_range(0.7, 1.3))
	elif dice < 0.62:
		_several("bracken", at, rng.randi_range(2, 5), 1.3)
	elif dice < 0.84:
		_several("goldenrod", at, rng.randi_range(2, 6), 1.0)
	else:
		_several("aster", at, rng.randi_range(1, 4), 0.9)


func _one(what: String, at: Vector3, size: float) -> void:
	var b := Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3(rng.randf_range(-1, 1), 0, rng.randf_range(-1, 1)).normalized(), rng.randf_range(0.0, 0.08))
	var key := [Vector2i(floori(at.x / CHUNK), floori(at.z / CHUNK)), what]
	if not _lots.has(key):
		_lots[key] = []
	_lots[key].append(Transform3D(b.scaled(Vector3.ONE * size), at - Vector3(0, 0.03, 0)))
	stats[what] = stats.get(what, 0) + 1


func _several(what: String, at: Vector3, count: int, spread: float) -> void:
	_one(what, at, rng.randf_range(0.75, 1.2))
	for i in count - 1:
		var a := rng.randf() * TAU
		var p := Vector2(at.x + cos(a) * spread * rng.randf_range(0.35, 1.0), at.z + sin(a) * spread * rng.randf_range(0.35, 1.0))
		if s.play_distance(p) < MARGIN * 0.8:
			continue
		var q := s.spot(p)
		if q != Vector3.INF:
			_one(what, q, rng.randf_range(0.6, 1.15))


static func _batch(mesh: Mesh, places: Array, label: String) -> MultiMeshInstance3D:
	var centre := Vector3.ZERO
	for xf: Transform3D in places:
		centre += xf.origin
	centre /= places.size()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = places.size()
	for i in places.size():
		mm.set_instance_transform(i, (places[i] as Transform3D).translated(-centre))
	var node := MultiMeshInstance3D.new()
	node.name = label
	node.multimesh = mm
	node.position = centre
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return node


# --- The plants themselves ------------------------------------------------------------------

## A plant from the sheet: ferns as a ring of arching fronds, the tall ones as
## cards standing across each other. Colour alpha is the height, for the wind.
static func _plant(what: String) -> Mesh:
	if _plant_meshes.has(what):
		return _plant_meshes[what]
	var d: Array = SHEET[what]
	var high: float = d[2]
	var count: int = d[3]
	var dice := RandomNumberGenerator.new()
	dice.seed = hash(what)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in count:
		var turn := TAU * k / count + dice.randf_range(-0.3, 0.3)
		if what == "bracken" or what == "fern":
			var cell := Vector2(int(d[0]) + k % 2, d[1])
			_strip(st, cell, turn, high * dice.randf_range(0.85, 1.25), dice.randf_range(0.45, 0.8) if what == "fern" else dice.randf_range(0.8, 1.15),
				1.15 if what == "fern" else 0.75, 4)
		else:
			_strip(st, Vector2(d[0], d[1]), PI * k / count + dice.randf_range(-0.2, 0.2), high, PI / 2, 0.0, 1)
	st.generate_tangents()
	if _plant_meshes.is_empty():
		var m := ShaderMaterial.new()
		m.resource_name = "nature_plants"
		m.shader = load("res://scripts/nature/plants.gdshader")
		m.set_shader_parameter("plant_tex", load(FOLDER + "plants.png"))
		_plant_meshes["material"] = m
	st.set_material(_plant_meshes["material"])
	var mesh := st.commit()
	mesh.resource_name = "plant_" + what
	_plant_meshes[what] = mesh
	return mesh


## One picture as a strip from the root outwards: rising at `rise` (radians
## from the ground) and falling over by `droop` on the way to its tip.
static func _strip(st: SurfaceTool, cell: Vector2, turn: float, long: float, rise: float, droop: float, parts: int) -> void:
	var out := Vector3(cos(turn), 0, sin(turn))
	var side := Vector3(-out.z, 0, out.x) * long * 0.5
	var upright := droop == 0.0
	if upright:
		side = out * long * 0.5
	var p := Vector3.ZERO
	var rows := []
	for i in parts + 1:
		var t := float(i) / parts
		var a := rise - droop * t * t
		var d := Vector3.UP if upright else out * cos(a) + Vector3.UP * sin(a)
		var n := out.cross(Vector3.UP) if upright else side.normalized().cross(d)
		rows.append([p, (n + Vector3.UP * (1.4 if upright else 0.4)).normalized() if n.y >= 0.0 else (-n + Vector3.UP * 0.4).normalized(), t])
		p += d * long / parts
	for i in parts:
		var a: Array = rows[i]
		var b: Array = rows[i + 1]
		for v: Array in [[a, -1], [b, -1], [b, 1], [a, -1], [b, 1], [a, 1]]:
			var row: Array = v[0]
			st.set_normal(row[1])
			st.set_uv((cell + Vector2(0.5 + 0.496 * v[1], 1.0 - row[2] * 0.994)) / Vector2(4, 2))
			st.set_color(Color(1, 1, 1, (row[0] as Vector3).y / long))
			st.add_vertex((row[0] as Vector3) + side * float(v[1]))


static func forget() -> void:
	_plant_meshes.clear()
