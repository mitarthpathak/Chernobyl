class_name WindLitter
extends Node3D
## Paper on the move (WorldPass.build calls attach()): sheets of old
## newspaper and flyers blown along the streets in gusts, and two plastic bags
## caught on the fences, flapping.
##
## Each sheet is a light flat thing with a little grip on the ground. It lies
## still until a gust beats that grip, then slides and turns with the wind,
## and a strong gust gets under an edge and lifts it: it tumbles over once or
## twice, falls slowly and lands flat, face up or face down. The gusts run
## down the street, so neighbouring sheets go together. Over anything but
## road, pavement and paths (a lawn, a kerb it cannot climb, a wall) it is
## caught and lies there; caught, or at the end of its run, it goes back
## upwind only while neither place is in view. The ground is found by ray, so
## the sheets follow the kerbs and the camber. Only while the town is shown.
## They answer to the weather (scripts/climate/): a storm sends them flying,
## and rain sticks them to the road.

const SHEETS := 12
const BAG_WIND := Vector3(0.94, 0.0, 0.34)
const OK_GROUND := ["ground_road", "ground_sidewalks", "ground_paths"]
const RUN := 34.0                               # metres a sheet goes before it starts again
const WIND := 4.2                               # m/s at the top of a gust
const FALL := 0.9                               # m/s: paper does not fall faster than this
const REST := 5.0                               # seconds caught before it may start again (out of view)
## Where the sheets start, and the way each street funnels the wind: east
## along Ashgrove Street (road z 10.2..18.1), south down Mill Road (x 0..7).
const STARTS := [[Vector3(-28.0, 0, 11.5), Vector3(0.97, 0, 0.12)], [Vector3(-24.0, 0, 14.5), Vector3(0.98, 0, 0.05)],
	[Vector3(-18.0, 0, 17.0), Vector3(0.97, 0, -0.1)], [Vector3(-12.0, 0, 12.5), Vector3(0.96, 0, 0.15)],
	[Vector3(-6.0, 0, 15.5), Vector3(0.98, 0, 0.0)], [Vector3(-26.0, 0, 9.4), Vector3(1.0, 0, 0.0)],
	[Vector3(-20.0, 0, 18.9), Vector3(1.0, 0, 0.0)], [Vector3(2.0, 0, 21.0), Vector3(0.1, 0, 1.0)],
	[Vector3(5.0, 0, 24.0), Vector3(-0.08, 0, 1.0)], [Vector3(3.5, 0, 30.0), Vector3(0.05, 0, 1.0)],
	[Vector3(1.0, 0, 36.0), Vector3(0.0, 0, 1.0)], [Vector3(-14.0, 0, 13.0), Vector3(0.95, 0, 0.2)]]
var wp: WorldPass
var rng := RandomNumberGenerator.new()
var _sheets: Array[Sheet] = []
var _bags: Array = []         # [node, anchor, seed]
var _t := 0.0
var _strength := 1.0          # of the weather's wind
var _soaked := 0.0            # wet paper sticks
var stats := {"sheets": 0, "bags": 0}


class Sheet:
	var node: MeshInstance3D
	var start: Vector3
	var dir: Vector3              # down the street, the way the wind funnels
	var pos: Vector3              # on the ground under it
	var vel := Vector3.ZERO       # flat
	var height := 0.0             # above the ground while it flies
	var vy := 0.0
	var yaw := 0.0
	var spin := 0.0               # rad/s about the vertical
	var roll := 0.0               # about its own width: 0 face up, PI face down, between while it tumbles
	var roll_rate := 0.0
	var travelled := 0.0
	var grip := 0.5               # how hard it must blow (0..1) to move it
	var seed := 0.0
	var caught := 0.0             # seconds lying caught
	var air := 0.0                # 0 lying, 1 in the air: eases the flutter in and out


static func attach(world_pass: WorldPass) -> Dictionary:
	if world_pass.town == null:
		return {}
	var w := WindLitter.new()
	w.name = "wind_litter"
	w.wp = world_pass
	world_pass.add_child(w)
	return w._build()


func _build() -> Dictionary:
	rng.seed = 6400
	var paper := _paper_material(Color(0.82, 0.8, 0.72))
	var flyer := _paper_material(Color(0.86, 0.78, 0.5))
	for i in SHEETS:
		var s: Vector3 = STARTS[i][0]
		var dir: Vector3 = (STARTS[i][1] as Vector3).normalized()
		var g := wp._surface(s.x, s.z)
		if g.is_empty() or not (String(g[0]) in OK_GROUND):
			continue
		var quad := QuadMesh.new()
		quad.size = Vector2(rng.randf_range(0.28, 0.42), rng.randf_range(0.36, 0.55)) if i % 3 else Vector2(0.21, 0.29)
		var mi := MeshInstance3D.new()
		mi.mesh = quad
		mi.material_override = paper if i % 3 else flyer
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visibility_range_end = 60.0
		add_child(mi)
		var sheet := Sheet.new()
		sheet.node = mi
		sheet.start = Vector3(s.x, float(g[1]), s.z)
		sheet.dir = dir
		sheet.seed = rng.randf() * 100.0
		sheet.grip = rng.randf_range(0.3, 0.45) if i % 3 == 0 else rng.randf_range(0.4, 0.62)    # flyers are lighter
		sheet.yaw = atan2(dir.x, dir.z) + rng.randf_range(-1.2, 1.2)
		sheet.roll = PI if rng.randf() < 0.4 else 0.0
		# spread them along their runs so they are not all at the start
		var along := rng.randf() * 6.0
		var there := wp._surface(s.x + dir.x * along, s.z + dir.z * along)
		if not there.is_empty() and String(there[0]) in OK_GROUND:
			sheet.pos = Vector3(s.x + dir.x * along, float(there[1]), s.z + dir.z * along)
			sheet.travelled = along
		else:
			sheet.pos = sheet.start
		_sheets.append(sheet)
		_pose(sheet, 0.0)
	# plastic bags snagged on the fences: a few cards that flap round their anchor
	for at: Vector3 in [Vector3(-31.0, 0.0, 30.0), Vector3(38.6, 0.0, 12.0)]:
		var bag := Node3D.new()
		add_child(bag)
		bag.position = at + Vector3(0, 1.1, 0)
		for k in 3:
			var q := QuadMesh.new()
			q.size = Vector2(0.32, 0.4)
			var mi := MeshInstance3D.new()
			mi.mesh = q
			mi.material_override = _paper_material(Color(0.9, 0.9, 0.88) if k else Color(0.85, 0.85, 0.82), true)
			mi.position = Vector3(0.12 * k, -0.05 * k, 0)
			mi.rotation = Vector3(0, k * 0.7, 0)
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			bag.add_child(mi)
		_bags.append([bag, bag.position, rng.randf() * 100.0])
	stats["sheets"] = _sheets.size()
	stats["bags"] = _bags.size()
	return stats


func _paper_material(c: Color, thin := false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.9
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	if thin:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.albedo_color.a = 0.75
		m.roughness = 0.4
	return m


## How hard it is blowing now, 0..1: a slow swell with gusts on it.
func _gust(seed: float) -> float:
	var g := 0.5 + 0.5 * sin(_t * 0.31 + seed * 0.1) * sin(_t * 0.13 + 1.7)
	g += 0.35 * maxf(sin(_t * 1.3 + seed), 0.0) * maxf(sin(_t * 0.27 + seed * 0.3), 0.0)
	return clampf(g * lerpf(1.0, _strength, 0.4), 0.0, 1.0)


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	delta = minf(delta, 0.1)
	_t += delta
	var climate := Climate.current
	_strength = climate.strength if climate else 1.0
	_soaked = climate.wet * 0.5 + climate.snow if climate else 0.0
	for sheet in _sheets:
		_blow(sheet, delta)
	for bag: Array in _bags:
		var n: Node3D = bag[0]
		var seed: float = bag[2]
		var gust := _gust(seed)
		n.rotation = Vector3(sin(_t * 9.0 + seed) * 0.5 * gust, atan2(BAG_WIND.x, BAG_WIND.z) + sin(_t * 2.0 + seed) * 0.3,
			-0.6 * gust + sin(_t * 13.0 + seed) * 0.25 * gust)
		n.position = (bag[1] as Vector3) + BAG_WIND * gust * 0.12


func _blow(s: Sheet, delta: float) -> void:
	# the gust where this sheet is: it runs down the street, so neighbours go together
	var gust := _gust(s.seed * 0.08 - s.pos.dot(s.dir) * 0.35)
	var flying := s.height > 0.0 or s.vy > 0.0
	# on the ground it moves only while the gust beats its grip
	var push := 1.0 if flying else clampf((gust - s.grip - _soaked) / 0.22, 0.0, 1.0)
	var veer := s.dir.cross(Vector3.UP) * 0.3 * sin(_t * 0.23 + s.seed)
	var wind := (s.dir + veer).normalized() * gust * WIND * lerpf(1.0, _strength, 0.6) * push
	s.vel += (wind - s.vel) * clampf((1.8 if flying else 1.1) * delta, 0.0, 1.0)
	if not flying:
		s.vel = s.vel.move_toward(Vector3.ZERO, (1.0 - push) * 4.0 * delta)    # friction: it stops quickly
	var speed := s.vel.length()
	# a strong gust gets under an edge and lifts it
	if not flying and push > 0.7 and speed > 1.2 and rng.randf() < delta * 0.35 * push:
		s.vy = rng.randf_range(0.9, 1.9) * push
		s.roll_rate = rng.randf_range(4.0, 7.5) * (1.0 if rng.randf() < 0.5 else -1.0)
		flying = true
	if flying:
		s.vy = maxf(s.vy - 5.5 * delta, -FALL)
		s.height += s.vy * delta
		s.roll += s.roll_rate * delta
		s.roll_rate = move_toward(s.roll_rate, 0.0, 2.0 * delta)
		if s.height <= 0.0:
			s.height = 0.0
			s.vy = 0.0
			s.roll_rate = 0.0
	else:
		# lying: settle flat, face up or face down, whichever is nearer
		s.roll = move_toward(s.roll, roundf(s.roll / PI) * PI, 5.0 * delta)
	# it turns as it goes, and stops turning when it stops
	var turn := sin(_t * 0.9 + s.seed * 3.0) * minf(speed, 2.5) * (1.6 if flying else 0.8)
	s.spin = lerpf(s.spin, turn, clampf(3.0 * delta, 0.0, 1.0))
	s.yaw += s.spin * delta
	if speed > 0.01:
		var next := s.pos + s.vel * delta
		var g := wp._surface(next.x, next.z)
		if not g.is_empty() and String(g[0]) in OK_GROUND and s.travelled < RUN:
			s.travelled += speed * delta
			s.pos = Vector3(next.x, float(g[1]), next.z)
			s.caught = 0.0
		else:
			s.vel = Vector3.ZERO           # against the kerb, the lawn, the wall: it lies there
			s.caught += delta
	elif s.travelled >= RUN:
		s.caught += delta
	s.air = move_toward(s.air, 1.0 if flying else 0.0, 4.0 * delta)
	if s.caught > REST and not flying and not _seen(s.pos) and not _seen(s.start):
		s.pos = s.start
		s.travelled = 0.0
		s.caught = 0.0
		s.vel = Vector3.ZERO
	_pose(s, speed)


func _pose(s: Sheet, speed: float) -> void:
	# sliding, the leading edge lifts and flutters a little
	var edge := minf(speed * 0.1, 0.22) * (0.6 + 0.4 * sin(_t * 11.0 + s.seed)) * (1.0 - s.air)
	var wobble := sin(_t * 6.0 + s.seed) * 0.35 * s.air
	var b := Basis(Vector3.UP, s.yaw) * Basis(Vector3.FORWARD, wobble) \
		* Basis(Vector3.RIGHT, s.roll + edge) * Basis(Vector3.RIGHT, -PI / 2.0)
	s.node.transform = Transform3D(b, s.pos + Vector3(0, 0.012 + s.height, 0))


## Whether a camera could see this spot: then a sheet does not jump there or away.
func _seen(p: Vector3) -> bool:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return false
	return cam.global_position.distance_to(p) < 60.0 and cam.is_position_in_frustum(p + Vector3.UP * 0.05)
