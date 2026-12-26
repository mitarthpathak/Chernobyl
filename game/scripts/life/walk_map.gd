class_name WalkMap
extends Resource
## Where feet and paws can go: for every quarter metre of the map what the
## ground is, how high it lies and whether there is a roof over it.
##
## `walk_map()` is the town's, read from assets/life/walk_map.res. It is made
## from the real collision of the town by tools/bake_walk_map.gd: run that again
## after moving a wall, a fence or a building (life_test.gd compares the two).
##
##   var way := map.path(from, to)               # round everything that stands in the way
##   var spot := map.near(at, 6.0, [WalkMap.SOFT], rng)
##
## Parked cars come after the bake: whoever puts one down calls `block`.

enum {BLOCKED, SOFT, PAVED, ROAD, BOARDS, FENCE}     # FENCE: something low that a deer or a cat goes over
const COVER := 16                    # added to the kind where there is a roof
const TIGHT := 32                    # added where something solid is less than a quarter metre away

const FILE := "res://assets/life/walk_map.res"
const X0 := -96.0
const Z0 := -46.0
const STEP := 0.25
const WIDE := 544                    # x to 40
const DEEP := 732                    # z to 137
const COARSE := 2                    # cells of the way-finding grid are this many steps wide

@export var cells := PackedByteArray()
@export var levels := PackedByteArray()        # heights in centimetres, 16 bit

static var _town: WalkMap

var _feet: AStarGrid2D
var _hooves: AStarGrid2D             # may cross what is low, at a price


static func walk_map() -> WalkMap:
	if _town == null and ResourceLoader.exists(FILE):
		_town = load(FILE)
	return _town


static func forget() -> void:
	_town = null


func _index(x: float, z: float) -> int:
	var i := floori((x - X0) / STEP)
	var j := floori((z - Z0) / STEP)
	return j * WIDE + i if i >= 0 and j >= 0 and i < WIDE and j < DEEP else -1


## BLOCKED outside the map and where something stands.
func kind(x: float, z: float) -> int:
	var k := _index(x, z)
	return cells[k] & 15 if k >= 0 else BLOCKED


func covered(x: float, z: float) -> bool:
	var k := _index(x, z)
	return k >= 0 and cells[k] & COVER != 0


func open(x: float, z: float) -> bool:
	var k := kind(x, z)
	return k != BLOCKED and k != FENCE


## The ground's height, smooth between the readings. NAN outside the map.
func height(x: float, z: float) -> float:
	var fx := (x - X0) / STEP - 0.5
	var fz := (z - Z0) / STEP - 0.5
	var i := floori(fx)
	var j := floori(fz)
	if i < 0 or j < 0 or i >= WIDE - 1 or j >= DEEP - 1:
		return NAN
	var u := fx - i
	var v := fz - j
	var k := (j * WIDE + i) * 2
	var a := lerpf(levels.decode_s16(k), levels.decode_s16(k + 2), u)
	var b := lerpf(levels.decode_s16(k + WIDE * 2), levels.decode_s16(k + WIDE * 2 + 2), u)
	return lerpf(a, b, v) * 0.01


func on_ground(x: float, z: float) -> Vector3:
	return Vector3(x, height(x, z), z)


## Can one walk straight from a to b? `over` lets low things pass, `roomy`
## wants room for the elbows as well.
func clear(a: Vector3, b: Vector3, over := false, roomy := false) -> bool:
	var x := (a.x - X0) / STEP
	var z := (a.z - Z0) / STEP
	var dx := (b.x - a.x) / STEP
	var dz := (b.z - a.z) / STEP
	var n := maxi(ceili(sqrt(dx * dx + dz * dz) / 0.7), 1)
	dx /= n
	dz /= n
	for i in n + 1:
		var at_x := floori(x)
		var at_z := floori(z)
		if at_x < 0 or at_z < 0 or at_x >= WIDE or at_z >= DEEP:
			return false
		var c := cells[at_z * WIDE + at_x]
		var k := c & 15
		if k == BLOCKED or (k == FENCE and not over) or (roomy and c & TIGHT):
			return false
		x += dx
		z += dz
	return true


## Mark the open cells beside closed ones, in a part of the map.
static func tighten(of: PackedByteArray, i0 := 0, j0 := 0, i1 := WIDE, j1 := DEEP) -> PackedByteArray:
	for j in range(maxi(j0, 1), mini(j1, DEEP - 1)):
		for i in range(maxi(i0, 1), mini(i1, WIDE - 1)):
			var k := j * WIDE + i
			var c := of[k] & 15
			if c == BLOCKED or c == FENCE:
				continue
			for n: int in [k - 1, k + 1, k - WIDE, k + WIDE, k - WIDE - 1, k - WIDE + 1, k + WIDE - 1, k + WIDE + 1]:
				var o := of[n] & 15
				if o == BLOCKED or o == FENCE:
					of[k] = of[k] | TIGHT
					break
	return of


# --- Ways -----------------------------------------------------------------------

func _build(hooves: bool) -> AStarGrid2D:
	var g := AStarGrid2D.new()
	g.region = Rect2i(0, 0, WIDE / COARSE, DEEP / COARSE)
	g.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	g.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	g.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	g.update()
	g.fill_solid_region(g.region, true)
	for j in g.region.size.y:
		for i in g.region.size.x:
			_set_point(g, Vector2i(i, j), hooves)
	return g


## Open or shut, and what it costs to go there, from the cells under one point of the grid.
func _set_point(g: AStarGrid2D, id: Vector2i, hooves: bool) -> void:
	var k := (id.y * WIDE + id.x) * COARSE
	var worst := 0
	var shut := false
	var tight := false
	for n: int in [k, k + 1, k + WIDE, k + WIDE + 1]:
		var c := cells[n] & 15
		tight = tight or cells[n] & TIGHT
		if c == BLOCKED:
			shut = true
			break
		if c == FENCE:
			worst = FENCE
		elif c == ROAD and worst == 0:
			worst = ROAD
	shut = shut or (worst == FENCE and not hooves)
	g.set_point_solid(id, shut)
	if shut:
		return
	if worst == FENCE:
		g.set_point_weight_scale(id, 6.0)
	elif tight and not hooves:
		g.set_point_weight_scale(id, 2.6)                  # nobody walks along a wall with a shoulder on it
	else:
		g.set_point_weight_scale(id, 1.5 if worst == ROAD else 1.0)


func _grid(hooves: bool) -> AStarGrid2D:
	if hooves:
		if _hooves == null:
			_hooves = _build(true)
		return _hooves
	if _feet == null:
		_feet = _build(false)
	return _feet


## Close the ground under something put down later: a box of `half` metres (x, z) turned like `xf`.
## What was there comes back, for `unblock` when the thing is taken away again.
func block(xf: Transform3D, half: Vector2) -> Dictionary:
	var before := {}
	var reach := half.length() + STEP
	var back := xf.affine_inverse()
	var j0 := floori((xf.origin.z - reach - Z0) / STEP)
	var i0 := floori((xf.origin.x - reach - X0) / STEP)
	var n := ceili(2.0 * reach / STEP) + 1
	for j in range(maxi(j0 - 2, 0), mini(j0 + n + 2, DEEP)):
		for i in range(maxi(i0 - 2, 0), mini(i0 + n + 2, WIDE)):
			before[j * WIDE + i] = cells[j * WIDE + i]
	for j in range(maxi(j0, 0), mini(j0 + n, DEEP)):
		for i in range(maxi(i0, 0), mini(i0 + n, WIDE)):
			var p := back * Vector3(X0 + (i + 0.5) * STEP, xf.origin.y, Z0 + (j + 0.5) * STEP)
			if absf(p.x) < half.x + 0.12 and absf(p.z) < half.y + 0.12:
				cells[j * WIDE + i] = BLOCKED | (cells[j * WIDE + i] & COVER)
				for g: AStarGrid2D in [_feet, _hooves]:
					if g:
						g.set_point_solid(Vector2i(i / COARSE, j / COARSE), true)
	cells = tighten(cells, i0 - 1, j0 - 1, i0 + n + 1, j0 + n + 1)
	if _feet:
		for j in range(maxi(j0 - 1, 0), mini(j0 + n + 1, DEEP)):
			for i in range(maxi(i0 - 1, 0), mini(i0 + n + 1, WIDE)):
				if cells[j * WIDE + i] & TIGHT:
					_feet.set_point_weight_scale(Vector2i(i / COARSE, j / COARSE), 2.6)
	return before


## It is gone: open the ground again. `before` is what `block` gave back.
func unblock(before: Dictionary) -> void:
	var touched := {}
	for k: int in before:
		cells[k] = before[k]
		touched[Vector2i((k % WIDE) / COARSE, (k / WIDE) / COARSE)] = true
	for hooves: bool in [false, true]:
		var g := _hooves if hooves else _feet
		if g:
			for id: Vector2i in touched:
				if g.is_in_boundsv(id):
					_set_point(g, id, hooves)


func _cell(p: Vector3) -> Vector2i:
	return Vector2i(floori((p.x - X0) / (STEP * COARSE)), floori((p.z - Z0) / (STEP * COARSE)))


## The nearest open cell of the way-finding grid (within two metres), or (-1, -1).
func _free(g: AStarGrid2D, p: Vector3) -> Vector2i:
	var c := _cell(p)
	for r in 5:
		var best := Vector2i(-1, -1)
		var gap := INF
		for dj in range(-r, r + 1):
			for di in range(-r, r + 1):
				if maxi(absi(di), absi(dj)) != r:
					continue
				var id := c + Vector2i(di, dj)
				if g.is_in_boundsv(id) and not g.is_point_solid(id):
					var d := (_middle(id) - Vector3(p.x, 0, p.z)).length_squared()
					if d < gap:
						gap = d
						best = id
		if best.x >= 0:
			return best
	return Vector2i(-1, -1)


func _middle(id: Vector2i) -> Vector3:
	return Vector3(X0 + (id.x + 0.5) * STEP * COARSE, 0.0, Z0 + (id.y + 0.5) * STEP * COARSE)


## A way from one place to another round everything solid, as few straight
## pieces as it takes, on the ground. Empty if there is none. `roomy` keeps
## the shoulders off walls and fences; an animal brushes past.
func path(from: Vector3, to: Vector3, hooves := false, roomy := true) -> PackedVector3Array:
	var out := PackedVector3Array()
	var g := _grid(hooves)
	var a := _free(g, from)
	var b := _free(g, to)
	if a.x < 0 or b.x < 0:
		return out
	var ids := g.get_id_path(a, b)
	if ids.is_empty():
		return out
	var raw := PackedVector3Array()
	raw.append(from)
	for i in range(1, ids.size() - 1):
		raw.append(_middle(ids[i]))
	raw.append(to if (_middle(b) - Vector3(to.x, 0, to.z)).length() < STEP * COARSE else _middle(b))
	# straighten: from each corner on to the farthest place in plain reach
	var at := 0
	out.append(on_ground(raw[0].x, raw[0].z))
	while at < raw.size() - 1:
		var far := at + 1
		var hop := 16
		while hop > 0:
			while far + hop < raw.size() and clear(raw[at], raw[far + hop], hooves, roomy):
				far += hop
			hop /= 2
		at = far
		out.append(on_ground(raw[at].x, raw[at].z))
	return out


## An open place of one of these kinds within `radius` of `at`; INF if none was found in a few throws.
func near(at: Vector3, radius: float, kinds: Array, rng: RandomNumberGenerator, least := 0.0, tries := 24) -> Vector3:
	for i in tries:
		var a := rng.randf() * TAU
		var r := lerpf(least, radius, sqrt(rng.randf()))
		var x := at.x + cos(a) * r
		var z := at.z + sin(a) * r
		if kind(x, z) in kinds and kind(x + 0.35, z) in kinds and kind(x - 0.35, z) in kinds and kind(x, z + 0.35) in kinds and kind(x, z - 0.35) in kinds:
			return on_ground(x, z)
	return Vector3.INF


## The nearest dry place: under a roof, open to walk to, and an arm's length from those in `taken`.
func shelter(at: Vector3, radius := 30.0, taken := PackedVector3Array()) -> Vector3:
	var best := Vector3.INF
	var gap := radius
	var n := int(radius / 0.75)
	for j in range(-n, n + 1):
		for i in range(-n, n + 1):
			var x := at.x + i * 0.75
			var z := at.z + j * 0.75
			var d := Vector2(i, j).length() * 0.75
			if d < gap and covered(x, z) and open(x, z) and covered(x + 0.5, z) and covered(x - 0.5, z) and covered(x, z + 0.5) and covered(x, z - 0.5):
				var free := true
				for t in taken:
					free = free and Vector2(t.x - x, t.z - z).length() > 0.95
				if free:
					gap = d
					best = on_ground(x, z)
	return best
