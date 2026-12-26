class_name Birds
extends Node3D
## Birds that mind what goes on under them: pigeons in the market square,
## sparrows on the lawns, crows on the ground and on the wires, and now and
## then geese going over high up in a V.
##
## On the ground they walk and peck. Whoever walks into them, a car, the dog or
## a shot sends the whole flock up; it wheels over the roofs and comes down
## again somewhere quiet. At night the small ones sleep up on the ridges.
##
## One MultiMesh to a kind and pose. The wings beat in bird.gdshader.

const DIR := "res://assets/animals/"
## metres a second in the air; beats a second; half the wing span; walking speed on the ground
const KINDS := {
	"pigeon": {"fast": 10.0, "beat": 6.5, "span": 0.30, "walk": 0.32, "shy": 3.6, "seen": 75.0},
	"sparrow": {"fast": 8.0, "beat": 13.0, "span": 0.13, "walk": 0.0, "shy": 5.0, "seen": 42.0},
	"crow": {"fast": 9.0, "beat": 3.9, "span": 0.42, "walk": 0.40, "shy": 7.5, "seen": 110.0},
}
const GEESE := 17

enum {DOWN, UP, LANDING}

class Bird:
	var at := Vector3.ZERO
	var vel := Vector3.ZERO
	var yaw := 0.0
	var mood := DOWN
	var t := 0.0
	var pick := 0.0                  # pecking, 0..1
	var step := Vector3.ZERO         # walking to
	var walking := false
	var to := Vector3.ZERO           # landing at
	var phase := 0.0
	var tone := 0.5
	var size := 1.0
	var bank := 0.0
	var flap := 1.0
	var perch := Transform3D.IDENTITY

class Flock:
	var kind := ""
	var birds: Array[Bird] = []
	var home := Vector3.ZERO
	var radius := 6.0
	var on: Array = []               # kinds of ground
	var wires := false               # sits where it was put, does not walk
	var up := false
	var air := 0.0                   # seconds still to fly
	var turn := 0.0
	var way := 1.0
	var quiet := 0.0
	var asleep := false
	var call_in := 5.0

var wild: Wildlife
var map: WalkMap
var flocks: Array[Flock] = []
var rng := RandomNumberGenerator.new()
var _sit := {}
var _fly := {}
var _geese: MultiMesh
var _geese_node: MultiMeshInstance3D
var _geese_in := 45.0
var _geese_t := -1.0
var _geese_from := Vector3.ZERO
var _geese_way := Vector3.ZERO
var _geese_voice: AudioStreamPlayer3D
var _roosts: Array = []              # places on the ridges of roofs


static func attach(manager: Wildlife) -> Birds:
	var b := Birds.new()
	b.name = "Birds"
	b.wild = manager
	b.map = manager.map
	b.rng.seed = 4711
	b.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	manager.add_child(b)
	b._build()
	return b


func _build() -> void:
	var scene := (load(DIR + "birds.glb") as PackedScene).instantiate()
	var meshes := {}
	for mi: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
		var words := String(mi.name).split("_")
		meshes[words[0] + "_" + words[1]] = mi.mesh
	scene.free()
	for k: String in KINDS:
		_sit[k] = _many(meshes[k + "_sit"], 72, k)
		_fly[k] = _many(meshes[k + "_fly"], 72, k)
	_geese = _many(meshes["goose_fly"], GEESE, "goose")
	_geese_node = get_node("goose") as MultiMeshInstance3D
	_geese_node.visible = false


func _many(mesh: Mesh, most: int, kind: String) -> MultiMesh:
	var m := ShaderMaterial.new()
	m.shader = load("res://scripts/nature/bird.gdshader")
	m.set_shader_parameter("coat", load(DIR + "birds.jpg"))
	m.set_shader_parameter("half_span", 0.72 if kind == "goose" else float(KINDS[kind]["span"]))
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = mesh
	mm.instance_count = most
	mm.visible_instance_count = 0
	var node := MultiMeshInstance3D.new()
	node.name = kind
	node.multimesh = mm
	node.material_override = m
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	node.custom_aabb = AABB(Vector3(-400, -20, -400), Vector3(800, 200, 800))
	add_child(node)
	return mm


## A flock that lives on the ground around `at`.
func settle(kind: String, at: Vector2, radius: float, count: int, on: Array) -> void:
	var f := Flock.new()
	f.kind = kind
	f.home = map.on_ground(at.x, at.y)
	f.radius = radius
	f.on = on
	for i in count:
		var b := _hatch(kind)
		var p := map.near(f.home, radius, on, rng)
		b.at = p if p != Vector3.INF else f.home
		b.yaw = rng.randf() * TAU
		f.birds.append(b)
	flocks.append(f)


## Crows that sit on the wires (Crows hands over its rows).
func perched(kind: String, places: Array) -> void:
	var left := places.duplicate()
	while not left.is_empty():
		var f := Flock.new()
		f.kind = kind
		f.wires = true
		var first: Transform3D = left.pop_back()
		f.home = first.origin
		f.radius = 14.0
		var rest_of: Array = []
		var mine: Array = [first]
		for p: Transform3D in left:
			if p.origin.distance_to(first.origin) < 14.0 and mine.size() < 12:
				mine.append(p)
			else:
				rest_of.append(p)
		left = rest_of
		for p: Transform3D in mine:
			var b := _hatch(kind)
			b.perch = p
			b.at = p.origin
			b.yaw = p.basis.get_euler().y
			f.birds.append(b)
		flocks.append(f)


func _hatch(_kind: String) -> Bird:
	var b := Bird.new()
	b.phase = rng.randf()
	b.tone = rng.randf()
	b.size = rng.randf_range(0.93, 1.07)
	b.t = rng.randf_range(0.0, 3.0)
	return b


func roosts(places: Array) -> void:
	_roosts = places


# --- Every frame ----------------------------------------------------------------------

func _process(delta: float) -> void:
	var counts := {}
	for k: String in KINDS:
		counts[k + "s"] = 0
		counts[k + "f"] = 0
	for f in flocks:
		var far := Vector2(wild.eye.x - f.home.x, wild.eye.z - f.home.z).length()
		if f.up:
			_in_the_air(f, delta)
		elif far < float(KINDS[f.kind]["seen"]) + f.radius:
			_on_the_ground(f, delta, far)
		_show(f, counts)
	for k: String in KINDS:
		(_sit[k] as MultiMesh).visible_instance_count = counts[k + "s"]
		(_fly[k] as MultiMesh).visible_instance_count = counts[k + "f"]
	_fly_geese(delta)


func _show(f: Flock, counts: Dictionary) -> void:
	var seen: float = KINDS[f.kind]["seen"]
	for b in f.birds:
		if b.mood == DOWN:
			var n: int = counts[f.kind + "s"]
			if n >= 72 or b.at.distance_to(wild.eye) > seen:
				continue
			var mm: MultiMesh = _sit[f.kind]
			var turn := Basis(Vector3.UP, b.yaw) * Basis(Vector3.RIGHT, b.pick * 0.85)
			mm.set_instance_transform(n, Transform3D(turn.scaled(Vector3.ONE * b.size), b.at))
			mm.set_instance_custom_data(n, Color(0, 0, 0, b.tone))
			counts[f.kind + "s"] = n + 1
		else:
			var n: int = counts[f.kind + "f"]
			if n >= 72:
				continue
			var mm: MultiMesh = _fly[f.kind]
			var flat := Vector2(b.vel.x, b.vel.z).length()
			var turn := Basis(Vector3.UP, b.yaw) * Basis(Vector3.RIGHT, -atan2(b.vel.y, maxf(flat, 1.0)) * 0.8) * Basis(Vector3.BACK, b.bank)
			mm.set_instance_transform(n, Transform3D(turn.scaled(Vector3.ONE * b.size), b.at))
			mm.set_instance_custom_data(n, Color(b.phase, b.flap, 0.12 + 0.25 * (1.0 - b.flap), b.tone))
			counts[f.kind + "f"] = n + 1


func _on_the_ground(f: Flock, delta: float, far: float) -> void:
	var k: Dictionary = KINDS[f.kind]
	f.quiet = maxf(f.quiet - delta, 0.0)
	_night(f, far)
	if f.quiet <= 0.0 and _disturbed(f):
		return
	f.call_in -= delta
	if f.call_in <= 0.0 and not f.birds.is_empty() and far < 70.0:
		_call(f)
	for b in f.birds:
		b.t -= delta
		if f.wires or f.asleep:
			if b.t <= 0.0:
				b.t = rng.randf_range(2.0, 14.0)
				b.yaw += rng.randf_range(-0.5, 0.5) if rng.randf() < 0.85 else PI
			continue
		if b.walking:
			var to := b.step - b.at
			to.y = 0.0
			var pace: float = k["walk"]
			if to.length() < 0.03:
				b.walking = false
			elif pace > 0.0:
				b.at += to.normalized() * minf(pace * delta, to.length())
				b.phase = fposmod(b.phase + delta * 2.6, 1.0)
				b.pick = 0.05 + 0.05 * sin(b.phase * TAU)             # the nod that goes with every step
			else:
				b.phase += delta * 5.5                                # sparrows hop
				b.at += to.normalized() * minf(0.9 * delta, to.length())
				b.at.y = map.height(b.at.x, b.at.z) + absf(sin(b.phase * PI)) * 0.045
			if b.walking and k["walk"] > 0.0:
				b.at.y = map.height(b.at.x, b.at.z)
			continue
		if b.t > 0.0:
			b.pick = move_toward(b.pick, 1.0 if fposmod(b.t, 0.62) < 0.26 and b.tone > 0.0 and b.to.x > 0.5 else 0.0, delta * 9.0)
			continue
		b.pick = 0.0
		b.t = rng.randf_range(0.5, 2.6)
		b.to.x = 1.0 if rng.randf() < 0.55 else 0.0                       # pecks for a while, or looks about
		if rng.randf() < 0.55:
			var to := b.at + Vector3(rng.randf_range(-0.6, 0.6), 0, rng.randf_range(-0.6, 0.6))
			if Vector2(to.x - f.home.x, to.z - f.home.z).length() < f.radius and map.kind(to.x, to.z) in f.on:
				b.step = to
				b.walking = true
				b.yaw = atan2(to.x - b.at.x, to.z - b.at.z)
		else:
			b.yaw += rng.randf_range(-0.9, 0.9)


## Small birds go up to the ridges when it gets dark.
func _night(f: Flock, far: float) -> void:
	if f.wires or f.asleep != wild.day or _roosts.is_empty() and not wild.day:
		return
	if far < 40.0 and not (f.asleep and wild.day):
		return
	f.asleep = not wild.day
	for b in f.birds:
		if f.asleep:
			b.at = _roost(f)
			b.pick = 0.0
			b.walking = false
			b.yaw = rng.randf() * TAU
		else:
			var p := map.near(f.home, f.radius, f.on, rng)
			b.at = p if p != Vector3.INF else f.home


func _roost(f: Flock) -> Vector3:
	var best: Vector3 = f.home + Vector3(0, 8, 0)
	var gap := INF
	for i in 14:
		var p: Vector3 = _roosts[rng.randi() % _roosts.size()]
		var d := p.distance_to(f.home) + rng.randf() * 14.0
		if d < gap:
			gap = d
			best = p
	return best + Vector3(rng.randf_range(-0.12, 0.12), 0, rng.randf_range(-0.12, 0.12))


func _disturbed(f: Flock) -> bool:
	if f.wires or f.asleep:
		return false
	var shy: float = KINDS[f.kind]["shy"]
	var who := Vector3.INF
	if wild.guest != Vector3.INF:
		var reach := shy + wild.guest_speed * 0.45
		for b in f.birds:
			if Vector2(b.at.x - wild.guest.x, b.at.z - wild.guest.z).length() < reach and absf(b.at.y - wild.guest.y) < 3.0:
				who = wild.guest
				break
	if who == Vector3.INF:
		for a in wild.hunters():
			if Vector2(a.position.x - f.home.x, a.position.z - f.home.z).length() < f.radius + 1.0 \
					and f.birds.any(func(b: Bird) -> bool: return b.at.distance_to(a.position) < 2.4):
				who = a.position
				break
	if who == Vector3.INF:
		for d in wild.traffic_near(f.home, f.radius + 7.0):
			if d.v > 1.0 and f.birds.any(func(b: Bird) -> bool: return b.at.distance_to(d.car.global_position) < 5.0):
				who = d.car.global_position
				break
	if who == Vector3.INF:
		return false
	scatter(f, who)
	return true


## Up, all of them, away from `from`.
func scatter(f: Flock, from: Vector3) -> void:
	if f.up:
		f.air = maxf(f.air, 6.0)
		return
	var fast: float = KINDS[f.kind]["fast"]
	f.up = true
	f.asleep = false
	f.air = rng.randf_range(7.0, 13.0) if f.kind != "sparrow" else rng.randf_range(1.2, 2.6)
	f.turn = atan2(f.home.x - from.x, f.home.z - from.z)
	f.way = 1.0 if rng.randf() < 0.5 else -1.0
	for b in f.birds:
		var off := b.at - from
		off.y = 0.0
		b.mood = UP
		b.pick = 0.0
		b.walking = false
		b.t = clampf(off.length() * 0.045, 0.0, 0.7) + rng.randf() * 0.18            # the near ones first
		b.vel = (off.normalized() * 1.6 + Vector3(rng.randf_range(-1, 1), 3.4, rng.randf_range(-1, 1))) * (0.8 if fast < 9.0 else 1.0)
		b.yaw = atan2(b.vel.x, b.vel.z)
	if wild.eye.distance_to(f.home) < 90.0:
		match f.kind:
			"pigeon": wild.sound_at("wings_many", f.home + Vector3.UP * 2.0, 0.0, 1.0, 9.0)
			"sparrow": wild.sound_at("wings_%d" % (rng.randi() % 3), f.home + Vector3.UP, -12.0, 1.5, 5.0)
			"crow":
				wild.sound_at("wings_%d" % (rng.randi() % 3), f.home + Vector3.UP * 2.0, -8.0, 0.8, 7.0)
				wild.sound_at(["crow_1", "crow_2", "crow_4"][rng.randi() % 3], f.home + Vector3.UP * 5.0, 0.0, 1.0, 14.0)


func _in_the_air(f: Flock, delta: float) -> void:
	var k: Dictionary = KINDS[f.kind]
	var fast: float = k["fast"]
	f.air -= delta
	f.turn += f.way * fast / 17.0 * delta
	var high := {"pigeon": 13.0, "sparrow": 3.5, "crow": 17.0}[f.kind] as float
	var wide := {"pigeon": 15.0, "sparrow": 9.0, "crow": 22.0}[f.kind] as float
	var ground_y := f.home.y if not f.wires else -0.45
	var heading := Vector3(f.home.x + sin(f.turn) * wide, ground_y + high + sin(f.turn * 0.7) * 2.0, f.home.z + cos(f.turn) * wide)
	if f.air <= 0.0 and f.birds.all(func(b: Bird) -> bool: return b.mood != UP):
		if f.birds.all(func(b: Bird) -> bool: return b.mood == DOWN):
			f.up = false
			f.quiet = 1.5
			return
	elif f.air <= 0.0:
		_choose_places(f)
	for i in f.birds.size():
		var b := f.birds[i]
		if b.mood == DOWN:
			continue
		b.t -= delta
		if b.mood == UP and b.t > 0.0 and b.vel.y > 0.0 and b.at.y < f.home.y + 0.1 and not f.wires:
			continue                                                  # has not noticed yet
		var goal := heading + Vector3(sin(i * 2.4) * 2.6, cos(i * 1.7) * 1.3, cos(i * 2.4) * 2.6)
		var want := fast
		if b.mood == LANDING:
			goal = b.to
			var left := b.at.distance_to(goal)
			want = clampf(left * 1.5, 1.1, fast)
			if left > 7.0:
				goal.y += minf(left * 0.28, 4.0)
			if left < 0.22:
				b.mood = DOWN
				b.at = b.to
				b.bank = 0.0
				b.t = rng.randf_range(0.5, 3.0)
				if f.wires:
					b.yaw = b.perch.basis.get_euler().y
				continue
		var to := goal - b.at
		var steer := 2.1 if b.mood == UP else 4.5
		var before := atan2(b.vel.x, b.vel.z)
		b.vel = b.vel.lerp(to.normalized() * want, 1.0 - exp(-steer * delta))
		b.at += b.vel * delta
		if Vector2(b.vel.x, b.vel.z).length() > 0.3:
			var now := atan2(b.vel.x, b.vel.z)
			b.yaw = now
			b.bank = lerpf(b.bank, clampf(-angle_difference(before, now) / maxf(delta, 0.001) * 0.35, -0.8, 0.8), 1.0 - exp(-5.0 * delta))
		# beat hard going up and coming down, glide now and then on the level
		var hard := clampf(0.55 + b.vel.y * 0.16, 0.25, 1.0)
		if b.mood == LANDING and b.at.distance_to(b.to) < 3.0:
			hard = 1.0
		elif absf(b.vel.y) < 1.2 and sin(b.tone * 40.0 + f.air * 1.7) > 0.45:
			hard = 0.06
		b.flap = lerpf(b.flap, hard, 1.0 - exp(-8.0 * delta))
		b.phase = fposmod(b.phase + float(k["beat"]) * (0.75 + 0.45 * hard) * delta, 1.0)


func _choose_places(f: Flock) -> void:
	var crowded := wild.guest != Vector3.INF and Vector2(wild.guest.x - f.home.x, wild.guest.z - f.home.z).length() < f.radius + 9.0
	for b in f.birds:
		if b.mood != UP:
			continue
		b.mood = LANDING
		if f.wires:
			b.to = b.perch.origin
			continue
		var p := Vector3.INF
		if not crowded:
			p = map.near(f.home, f.radius, f.on, rng)
		else:
			for i in 10:                                              # farther along the lawn
				p = map.near(f.home, f.radius + 16.0, f.on, rng, f.radius)
				if p != Vector3.INF and Vector2(wild.guest.x - p.x, wild.guest.z - p.z).length() > 14.0:
					break
		b.to = p if p != Vector3.INF else f.home
	if crowded and not f.wires:
		var middle := Vector3.ZERO
		for b in f.birds:
			middle += b.to / f.birds.size()
		f.home = Vector3(middle.x, map.height(middle.x, middle.z), middle.z) if map.open(middle.x, middle.z) else f.home


func _call(f: Flock) -> void:
	f.call_in = rng.randf_range(9.0, 30.0)
	if f.asleep:
		return
	var b := f.birds[rng.randi() % f.birds.size()]
	match f.kind:
		"crow":
			if wild.day or rng.randf() < 0.12:
				wild.sound_at("crow_%d" % (rng.randi() % 5), b.at, -5.0, rng.randf_range(0.94, 1.06), 12.0)
				f.call_in = rng.randf_range(12.0, 45.0) * maxf(flocks.size() * 0.25, 1.0)
		"sparrow":
			wild.sound_at("sparrows_%d" % (rng.randi() % 2), f.home, -8.0, rng.randf_range(0.95, 1.05), 5.0)


## A shot: every flock within hearing goes up.
func startle(at: Vector3) -> void:
	for f in flocks:
		if f.home.distance_to(at) < 130.0:
			scatter(f, at)


# --- Geese ------------------------------------------------------------------------------

func _fly_geese(delta: float) -> void:
	if _geese_t < 0.0:
		_geese_in -= delta
		if _geese_in <= 0.0 and wild.storm < 0.5:
			send_geese()
		return
	_geese_t += delta
	var across := Vector3(_geese_way.z, 0, -_geese_way.x)
	var lead := _geese_from + _geese_way * 13.0 * _geese_t
	for i in GEESE:
		var row := (i + 1) / 2
		var side := 1.0 if i % 2 == 1 else -1.0
		if i > 10:                                                    # one arm of the V is longer
			row = 5 + (i - 10)
			side = 1.0
		var sway := sin(_geese_t * 0.5 + row * 0.5) * 0.7
		var p := lead - _geese_way * (row * 1.9 + sin(i * 4.1) * 0.35) + across * side * (row * 1.45 + sway * 0.4) + Vector3(0, sin(_geese_t * 0.8 + i) * 0.35, 0)
		_geese.set_instance_transform(i, Transform3D(Basis(Vector3.UP, atan2(_geese_way.x, _geese_way.z)), p))
		_geese.set_instance_custom_data(i, Color(fposmod(_geese_t * 2.9 + i * 0.137, 1.0), 0.55, 0.08, fposmod(i * 0.37, 1.0)))
	_geese_voice.global_position = lead - _geese_way * 8.0
	if _geese_t > 38.0:
		_geese_t = -1.0
		_geese_node.visible = false
		_geese_in = rng.randf_range(150.0, 330.0)


func send_geese() -> void:
	_geese_t = 0.0
	_geese_way = Vector3(rng.randf_range(-0.5, 0.35), 0, 1.0).normalized()          # it is autumn: south
	var over := Vector3(wild.eye.x + rng.randf_range(-16, 16), wild.eye.y + rng.randf_range(42.0, 60.0), wild.eye.z + rng.randf_range(-10, 10))
	_geese_from = over - _geese_way * 13.0 * 17.0
	_geese.visible_instance_count = GEESE
	_geese_node.visible = true
	if _geese_voice == null:
		_geese_voice = AudioStreamPlayer3D.new()
		_geese_voice.stream = load(DIR + "audio/geese.ogg")
		_geese_voice.unit_size = 34.0
		_geese_voice.max_distance = 420.0
		_geese_voice.volume_db = 2.0
		_geese_voice.attenuation_filter_cutoff_hz = 20500.0
		add_child(_geese_voice)
	_geese_voice.global_position = over
	get_tree().create_timer(5.0, false).timeout.connect(_geese_voice.play)
