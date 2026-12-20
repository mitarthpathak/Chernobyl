class_name HomeFurnish
extends RefCounted
## Work in room coordinates. The solid partition is at the back, with the
## entrance at the right. A corner unit never needs to cover a sash window.

const BACK := 0
const FAR := 1
const FRONT := 2
const NEAR := 3
const RUGS := ["rug", "diamond", "vine"]
## Width, height and depth of solid parts. Cushions, towel ends and handles
## are soft. A bent antenna above the TV does not block the camera.
const SOLIDS := {
	"Settee": Vector3(1.52, 0.86, 0.78),
	"Daybed": Vector3(2.06, 0.85, 0.78),
	"Armchair": Vector3(0.927, 0.87, 0.78),
	"WallUnit": Vector3(1.952, 1.96, 0.52),
	"Television": Vector3(1.23, 1.058, 0.52),
	"TeaTable": Vector3(0.907, 0.435, 0.448),
	"IronBed": Vector3(0.991, 0.548, 2.11),
	"DoubleBed": Vector3(1.414, 0.548, 2.11),
	"Wardrobe": Vector3(0.91, 2.05, 0.552),
	"MirrorRobe": Vector3(1.105, 2.05, 0.561),
	"Bedside": Vector3(0.482, 0.539, 0.403),
	"Hob": Vector3(0.568, 0.891, 0.597),
	"Cooler": Vector3(0.588, 1.55, 0.614),
	"Basin": Vector3(1.217, 0.868, 0.598),
	"Cupboards": Vector3(1.18, 0.644, 0.35),
	"Table": Vector3(1.03, 0.754, 0.649),
	"Chair": Vector3(0.4, 0.775, 0.416),
	"Tub": Vector3(1.423, 0.527, 0.695),
	"Bath": Vector3(1.423, 0.527, 0.695),
	"Lavatory": Vector3(0.411, 0.653, 0.621),
	"Washstand": Vector3(0.531, 0.86, 0.403),
	"Radiator": Vector3(0.962, 0.651, 0.148),
	"Coats": Vector3(0.791, 1.76, 0.289),
	"Dresser": Vector3(1.105, 0.808, 0.478),
	"Washer": Vector3(0.694, 1.029, 0.632),
	"EnamelBowl": Vector3(0.38, 0.541, 0.356),
	"Crockery": Vector3(1.018, 0.64, 0.23),
	"TeaStand": Vector3(0.942, 0.785, 0.412),
	"BreadBin": Vector3(0.942, 0.785, 0.412),
	"BathShelf": Vector3(1.018, 0.64, 0.23),
}
var home: HomeShell
var plan: HomePlan
var key: String
var centre: Vector2
var along: Vector2
var normal: Vector2
var width: float
var depth: float
var rng := RandomNumberGenerator.new()


func _init(shell: HomeShell) -> void:
	home = shell
	plan = home.plan
	rng.seed = plan.serial + 1279


func arrange(room: String) -> void:
	key = room
	var r := plan.clear_room(room)
	centre = r.get_center()
	normal = Vector2.UP if centre.y < plan.depth / 2 else Vector2.DOWN
	if room in ["Hall", "Passage"]:
		normal = Vector2.UP
	elif plan.side_entry and room == "Bath":
		normal = -plan.into_room[room]
	elif plan.side_entry and room in ["Kitchen", "Bedroom"]:
		normal = Vector2.LEFT if centre.x < plan.width * 0.5 else Vector2.RIGHT
	along = Vector2(-normal.y, normal.x)
	if (plan.portals[room] - centre).dot(along) < 0.0:
		along *= -1
	width = absf(along.dot(r.size))
	depth = absf(normal.dot(r.size))
	match key:
		"Living":
			_living()
		"Kitchen":
			_kitchen()
		"Bedroom":
			_bedroom()
		"Bath":
			_bath()
		"Hall":
			_hall()
		"Passage":
			_rug(centre, r.size - Vector2(0.27, 0.57), "runner")
			var end := FAR if plan.into_room.Bath.dot(along) > 0.0 else NEAR
			_hall_shelf(end, depth * 0.5)


func _at(u: float, v: float) -> Vector2:
	return centre + (u - width / 2.0) * along + (v - depth / 2.0) * normal


func _position(side: int, u: float, inset: float) -> Vector2:
	match side:
		FAR:
			return _at(inset, u)
		NEAR:
			return _at(width - inset, u)
		FRONT:
			return _at(u, depth - inset)
		_:
			return _at(u, inset)


func _direction(side: int) -> Vector2:
	return [normal, along, -normal, -along][side]


func _put(
	part: String, side: int, u: float, inset := 0.029, y := 0.0, scale := 1.0
) -> MeshInstance3D:
	var node := home.library.furnish(part, plan.serial)
	var direction := _direction(side)
	var basis := Basis(Vector3.UP, atan2(direction.x, -direction.y))
	var pos := HomePlan.xyz(_position(side, u, inset), y)
	node.transform = Transform3D(basis.scaled(Vector3.ONE * scale), pos)
	node.layers = home.layer
	node.set_meta("home_piece", part)
	if part == "Bath":
		node.name = "SeatBath"
	home.add_child(node, true)
	if SOLIDS.has(part):
		var size: Vector3 = SOLIDS[part] * scale
		var offset := Vector3(0, size.y, size.z) * 0.5
		home.collision(home.objects, pos + basis * offset, size, basis)
	return node


## Avoid glass, entrances and the edge of neighbouring rooms when hanging art.
func _free(side: int, pos: float, span: float) -> bool:
	var limit := width if side == BACK or side == FRONT else depth
	if pos < span * 0.5 + 0.057 or pos > limit - span * 0.5 - 0.057:
		return false
	var origin := _position(side, pos, 0.0)
	var n := _direction(side)
	for cut in plan.openings:
		var diff: Vector2 = cut.centre - origin
		if absf(diff.dot(n)) > 0.21:
			continue
		if absf(diff.cross(n)) < (float(cut.span) + span) * 0.5 + 0.147:
			return false
	return true


func _picture(side: int, at: float, y := 1.393) -> void:
	if _free(side, at, 0.7):
		_put("Frame%d" % rng.randi_range(0, 3), side, at, 0.007, y)


func _rug(at: Vector2, size: Vector2, mat := "rug") -> void:
	var a := at - size * 0.5
	var b := at + size * 0.5
	var uv := 1.0 if mat == "rug" else size.y / size.x
	if mat == "rug":
		var choice := (plan.serial >> 11) % RUGS.size()
		# Keep the sitting-room pattern out of the bedroom and entrance.
		if key != "Living":
			choice = (choice + (1 if key == "Bedroom" else 2)) % RUGS.size()
		mat = RUGS[choice]
	home.finishes[key].append(mat)
	home.wear.quad(
		mat,
		HomePlan.xyz(a, 0.007),
		HomePlan.xyz(Vector2(b.x, a.y), 0.007),
		HomePlan.xyz(b, 0.007),
		HomePlan.xyz(Vector2(a.x, b.y), 0.007),
		Vector2.ZERO,
		Vector2.RIGHT,
		Vector2(1, uv),
		Vector2(0, uv)
	)


func _living() -> void:
	var long := width > 3.1 and rng.randf() < 0.64
	var wall := "WallUnit" if (width > 3.1 and plan.serial % 3 != 1) else "Television"
	var unit_x := width * rng.randf_range(0.414, 0.532)
	_put(wall, BACK, unit_x, 0.049)
	_put("Daybed" if long else "Settee", FRONT, width * 0.48, 0.103)
	if width > 3.45 and depth > 2.944:
		_put("Armchair", FAR, depth * 0.431, 0.104)
	if width > 3.63 and depth > 3.315:
		_put("TeaTable", BACK, width * 0.464, depth * 0.467)
	if wall == "Television":
		_picture(BACK, unit_x + 0.224, 1.607)
	else:
		_picture(FAR, depth * 0.744)
	if width > 4.02:
		_put("Bedside", FRONT, width * 0.48 + (1.38 if long else 1.161), 0.125)
	var r := plan.clear_room(key)
	_rug(centre, Vector2(minf(2.54, r.size.x * 0.697), minf(3.04, r.size.y * 0.687)))


func _kitchen() -> void:
	var scale := minf(1.0, (width - 0.071) / 2.473)
	var base := (width - 2.473 * scale) * rng.randf_range(0.41, 0.544)
	var sink := base + 1.267 * scale
	_put("Cooler", BACK, base + 0.306 * scale, 0.029, 0., scale)
	_put("Basin", BACK, sink, 0.029, 0., scale)
	_put("Cupboards", BACK, sink, 0.013, 1.443, scale)
	_put("Hob", BACK, base + 2.179 * scale, 0.029, 0., scale)
	_put("Clock", BACK, base + 2.179 * scale, 0.018, 1.786)
	var x := clampf(width * 0.381, 0.72, 1.84)
	var rack := _shelf("Crockery", 1.328)
	if rack < 0.0:
		_picture(FAR, 0.972)
	if width > 3.02 and depth > 3.43:
		_put("Radiator", FAR, depth * 0.51, 0.031)
	elif depth > 3.75 and rack > 1.15:
		# Allow for the fridge at one end and an aisle beside the table
		# if the only free patch of wall is at the other end.
		_put("TeaStand" if plan.serial % 2 == 0 else "BreadBin", FAR, rack, 0.019)
		if depth - rack < 1.96:
			x = minf(1.81, width - 0.64)
	_put("Table", FRONT, x, 0.111)
	_put("Chair", BACK, x - 0.138, depth - 1.219)
	if width > 3.46:
		_put("Chair", NEAR, depth - 0.494, width - x - 0.994)
	if width > 3.72 and depth > 4.4:
		# The large kitchen takes a serving chest and a separate work mat.
		_put("Dresser", FAR, depth - 1.092)
		for window: Dictionary in plan.openings:
			if window.state != "bay":
				continue
			for i in [-1, 1]:
				var pos: Vector2 = window.centre + window.axis * (float(i) * 0.649)
				var pot := _put("Pot", FAR, 0.0, 0.0, 0.0, 0.79 if i == 1 else 1.0)
				pot.position = HomePlan.xyz(pos - window.inward * 0.224, window.sill)
		var mat := normal.abs() * 0.637 + along.abs() * 1.86
		_rug(_at(sink, 1.057), mat, "runner")


func _shelf(model: String, y: float) -> float:
	var positions := [depth * 0.494, 0.987, depth - 0.913, depth * 0.72]
	for pos: float in positions:
		if _free(FAR, pos, 1.018):
			_put(model, FAR, pos, 0.011, y)
			return pos
	return -1.0


func _bedroom() -> void:
	var double := width > 3.22 and depth > 3.06 and rng.randf() > 0.148
	var bed := "DoubleBed" if double else "IronBed"
	var bed_width := 1.549 if double else 1.131
	var mirror := width > bed_width + 1.855 and plan.serial % 2 == 0
	var x := (width - bed_width - (1.729 if mirror else 1.548)) * 0.367 + bed_width * 0.5
	x = maxf(x, bed_width * 0.5 + 0.05)
	_put(bed, BACK, x)
	_put("Bedside", BACK, x + bed_width * 0.5 + 0.27)
	_put("MirrorRobe" if mirror else "Wardrobe", BACK, width - (0.621 if mirror else 0.509))
	_picture(BACK, x, 1.349)
	if depth > 3.47 and _free(FAR, depth - 0.669, 1.116):
		_put("Dresser", FAR, depth - 0.669, 0.038)
	elif depth > 3.09 and _free(FRONT, width - 0.669, 1.116):
		_put("Dresser", FRONT, width - 0.669, 0.038)
	if width > 3.4 and depth > 3.41:
		_put("Radiator", FRONT, width * 0.463)
	if width > 4.0 and depth > 4.4:
		_put("Armchair", FRONT, width - 0.679, 0.148)
		_picture(FRONT, width - 0.755, 1.469)
		_rug(_at(width * 0.487, depth * 0.557), Vector2(2.434, 2.924))
	else:
		var size := along.abs() * 0.806 + normal.abs() * minf(1.96, depth * 0.52)
		_rug(_at(width * 0.694, depth * 0.566), size)


func _bath() -> void:
	if plan.side_entry:
		# In the shallow cross passage the short bath spans the end wall.
		_put("Bath", BACK, width * 0.5)
		_put("Lavatory", FAR, depth - 0.434, 0.025, 0., 0.93)
		_put("Washstand", NEAR, depth - 0.412, 0.024, 0., 0.939)
		_put("Towel", FAR, 1.079, 0.026, 1.084)
	else:
		_put("Tub" if plan.serial % 3 else "Bath", FRONT, width * 0.485, 0.095)
		_put("Lavatory", BACK, width * 0.233)
		_put("Washstand", BACK, width * 0.583)
		_put("Towel", BACK, width * 0.837, 0.026, 1.092)
		if depth > 3.13:
			_put("Radiator", FAR, depth * 0.466)
		_shelf("BathShelf", 1.293)
		if width > 3.47 and depth > 3.32:
			_put("Washer", FRONT, 0.491)
		if width > 3.22:
			_put("EnamelBowl", FRONT, width - 0.407, 0.116)
		_rug(_at(width * 0.474, depth - 1.29), Vector2(0.979, 0.643), "runner")


func _hall() -> void:
	if not plan.side_entry:
		_put("Coats", BACK, width * 0.5)
		_rug(centre, Vector2(minf(0.892, width * 0.63), depth - 1.687), "runner")
	else:
		var side := FAR if plan.into_room.Living.dot(along) > 0 else NEAR
		if _free(side, 0.718, 0.98):
			_put("Coats", side, 0.718)
		else:
			_put("Coats", side, depth - 0.69)
		_rug(centre, Vector2(0.944, 1.762), "rug")
		return
	for side in [FAR, NEAR]:
		for fraction in [0.473, 0.596, 0.364]:
			if _free(side, depth * fraction, 0.756):
				_hall_shelf(side, depth * fraction)
				return


func _hall_shelf(side: int, at: float) -> void:
	var kit := MillKit.new()
	var p := _position(side, at - 0.359, 0.)
	var q := _position(side, at + 0.359, 0.246)
	var low := HomePlan.xyz(p.min(q), 0.896)
	var high := HomePlan.xyz(p.max(q), 0.939)
	kit.box("trim", low.min(high), low.max(high), Color.WHITE)
	for offset in [-0.302, 0.302]:
		p = _position(side, at + offset, 0.)
		q = _position(side, at + offset + 0.031, 0.164)
		low = HomePlan.xyz(p, 0.757)
		high = HomePlan.xyz(q, 0.898)
		kit.box("trim", low.min(high), low.max(high), Color.WHITE)
	home._commit(kit, "Shelf")
	home.collision(
		home.objects,
		HomePlan.xyz(_position(side, at, 0.123), 0.912),
		HomePlan.xyz(along.abs() * 0.246 + normal.abs() * 0.71, 0.092).abs()
	)
	var kind: String = ["Radio", "Camera", "AlarmClock"][(plan.serial / 97) % 3]
	var wide := kind == "Radio"
	var up := _direction(side)
	var near_left := Vector2(up.y, -up.x).dot(normal)
	var centre_u := at if wide else at - 0.087 * near_left
	var cup_u := at + (0.247 if wide else 0.152) * near_left
	home.keepsakes.append(_put(kind, side, centre_u, 0.053 if wide else 0.107, 0.94))
	home.keepsakes.append(_put("Mug", side, cup_u, 0.149, 0.94))
	_picture(side, at, 1.487)
