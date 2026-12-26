class_name Wildlife
extends Node3D
## The animals of the town: who there is, where they live, and what all of
## them need to know about the player, the light and the rain.
##
## Added at the end of the town's build (Townsfolk.come_out). `--no-wildlife`
## leaves them out; the other self-tests run without them, because they walk
## fixed lines and compare pictures.
##
## By day: squirrels, pigeons, sparrows, crows, geese going over. By night:
## owls, and coyotes a long way off. At all hours a herd of deer, rabbits,
## three cats and a dog.

## Where deer come to graze: middle, how wide, and the way out they take, over
## the last fence and into the trees.
const DEER := [
	[Vector2(-21.5, 5.4), 3.4, [Vector2(-34.0, 17.0), Vector2(-94.6, 21.0), Vector2(-104.0, 24.0), Vector2(-128.0, 30.0)]],      # a front lawn on Ashgrove
	[Vector2(-34.0, 28.0), 4.0, [Vector2(-37.0, 47.0), Vector2(-94.6, 41.5), Vector2(-104.0, 44.0), Vector2(-130.0, 48.0)]],     # beside the empty lot
	[Vector2(-88.0, -21.0), 7.0, [Vector2(-94.6, -24.0), Vector2(-103.0, -28.0), Vector2(-128.0, -40.0)]],                        # behind the repair shop
	[Vector2(-87.0, 38.0), 5.0, [Vector2(-94.6, 40.0), Vector2(-104.0, 42.0), Vector2(-130.0, 40.0)]],
	[Vector2(-66.0, -34.0), 4.0, [Vector2(-66.0, -44.6), Vector2(-68.0, -53.0), Vector2(-72.0, -80.0)]],                          # the allotments
	[Vector2(-36.0, 80.0), 8.0, [Vector2(-53.2, 84.0), Vector2(-62.0, 86.0), Vector2(-90.0, 92.0)]],                              # the high path
	[Vector2(-24.0, 104.0), 8.0, [Vector2(-53.2, 104.0), Vector2(-62.0, 106.0), Vector2(-92.0, 108.0)]],
]
const RABBITS := [Vector2(8.6, 5.6), Vector2(-15.8, -16.4), Vector2(-33.6, 14.0), Vector2(-62.0, -36.5), Vector2(-86.0, 22.5), Vector2(-3.4, 78.0), Vector2(-30.0, 66.5), Vector2(-26.0, 47.0)]
## Trees that have a squirrel: names in town.gltf.
const SQUIRRELS := ["tree_0", "tree_2", "tree_4", "edgetree_2", "edgetree_0", "tree_9"]
## coat, size, and the places it has: x, z, degrees, and 1 for the top of what stands there (a bonnet, a crate).
const CATS := [
	["cat", 1.0, [[2.95, 1.75, 20.0, 0], [2.6, 5.2, 80.0, 0], [16.9, 16.95, -90.0, 1], [-1.6, 3.4, 40.0, 0], [6.2, 2.6, 10.0, 0]]],
	["cat_ginger", 1.06, [[22.4, 1.35, 10.0, 0], [18.2, 1.3, -30.0, 0], [23.4, 6.6, 160.0, 0], [16.2, 6.4, 60.0, 0]]],
	["cat_grey", 0.96, [[-55.4, 2.9, 30.0, 0], [-47.4, -8.9, 200.0, 0], [-68.6, -0.2, 90.0, 0], [-64.6, 4.4, 60.0, 0], [-46.6, 1.0, -90.0, 0]]],
]

static var current: Wildlife

var world: Node3D
var main: Node
var map: WalkMap
var surround: WorldSurround
var traffic: StreetTraffic

# what everybody asks
var guest := Vector3.INF             # where the player's feet are; INF while there is none about
var guest_speed := 0.0
var guest_way := Vector3.FORWARD
var eye := Vector3.ZERO              # the camera
var torch := Vector3.INF             # the player's lamp, when it is on
var beam := Vector3.FORWARD
var day := true
var rain := 0.0
var storm := 0.0

var animals: Array[Animal] = []
var dog: StrayDog
var herd := Deer.Herd.new()
var birds: Birds
var rng := RandomNumberGenerator.new()
var _shots := 0
var _herd_in := 0.0
var _presets: Node
var _night_call := 25.0
var _camera: Camera3D
var _last_guest := Vector3.INF


static func wanted() -> bool:
	for arg in OS.get_cmdline_user_args():
		if arg == "--no-wildlife" or arg == "--no-life":
			return false
		if arg.ends_with("-selftest") and arg != "--wildlife-selftest":
			return false
	return WalkMap.walk_map() != null


static func attach(world_root: Node3D) -> Wildlife:
	var w := Wildlife.new()
	w.name = "Wildlife"
	w.world = world_root
	w.map = WalkMap.walk_map()
	world_root.add_child(w)
	w._let_out()
	return w


func _enter_tree() -> void:
	current = self


func _exit_tree() -> void:
	if current == self:
		current = null


func _let_out() -> void:
	var t0 := Time.get_ticks_msec()
	rng.seed = 1986
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	for s: Node in world.find_children("WorldSurround", "", true, false):
		surround = s as WorldSurround
	traffic = world.get_node_or_null("StreetTraffic") as StreetTraffic
	for car: StreetCar in (traffic.parked if traffic else []):
		var middle := (car.front - car.back) / 2.0
		map.block(Transform3D(car.global_basis, car.global_position + car.global_basis.z * middle), Vector2(car.half, (car.front + car.back) / 2.0))
	_look_round()
	_deer()
	for at: Vector2 in RABBITS:
		if map.open(at.x, at.y):
			var r := Rabbit.new()
			add_child(r)
			r.ready_to_go(self, at)
			animals.append(r)
	_squirrels()
	_cats()
	dog = StrayDog.new()
	add_child(dog)
	dog.ready_to_go(self, Vector2(6.4, 11.6))
	animals.append(dog)
	_owls()
	_birds()
	print("wildlife: %d animals, %d birds in %d flocks, %d ms" % [animals.size(), birds.flocks.reduce(func(n: int, f: Birds.Flock) -> int: return n + f.birds.size(), 0),
		birds.flocks.size(), Time.get_ticks_msec() - t0])


func _deer() -> void:
	herd.wild = self
	for d: Array in DEER:
		if map.open(d[0].x, d[0].y):
			herd.places.append(d)
	for data: Array in [[true, 1.0], [false, 0.90], [false, 0.87], [false, 0.74]]:
		var d := Deer.new()
		add_child(d)
		d.ready_to_go(self, herd, data[0], data[1])
		animals.append(d)
	herd.settle(0)


func _squirrels() -> void:
	for t: Array in TownTrees.standing:
		if not String(t[2]) in SQUIRRELS:
			continue
		var trunk := NatureKit.trunk(t[0])
		if trunk.size() < 8:
			continue
		var s := Squirrel.new()
		add_child(s)
		s.ready_to_go(self, t[1], trunk)
		animals.append(s)


func _cats() -> void:
	for data: Array in CATS:
		var spots: Array = []
		for p: Array in data[2]:
			var at := map.on_ground(p[0], p[1])
			if p[3] == 1:
				at = _top_of(p[0], p[1])
			elif not map.open(p[0], p[1]):
				continue
			if at != Vector3.INF:
				spots.append([at, deg_to_rad(p[2]), map.covered(p[0], p[1])])
		if spots.is_empty():
			continue
		var c := Cat.new()
		add_child(c)
		c.ready_to_go(self, data[0], spots, data[1])
		animals.append(c)


## The highest solid thing at x, z below two metres: a bonnet, a wall, a crate.
func _top_of(x: float, z: float) -> Vector3:
	var q := PhysicsRayQueryParameters3D.create(Vector3(x, 1.9, z), Vector3(x, -4.0, z), 1)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	return hit["position"] if hit else Vector3.INF


## The small one in the oak by the bus stop, the white one on the shed at the allotments.
func _owls() -> void:
	for t: Array in TownTrees.standing:
		if t[2] == "tree_2":
			var branch := NatureKit.branch(t[0], 4.6)
			if branch != Vector3.INF:
				var o := Owl.new()
				add_child(o)
				o.ready_to_go(self, "screech_owl", t[1] * branch, 0.4, ["screech_owl_0", "screech_owl_0", "screech_owl_1"], Vector2(16.0, 42.0))
				animals.append(o)
	var q := PhysicsRayQueryParameters3D.create(Vector3(-52.0, 12.0, -40.2), Vector3(-52.0, -2.0, -40.2), 1)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit and (hit["position"] as Vector3).y > 1.2:
		var o := Owl.new()
		add_child(o)
		o.ready_to_go(self, "barn_owl", hit["position"], 0.2, ["barn_owl_0", "barn_owl_1"], Vector2(30.0, 80.0))
		animals.append(o)


func _birds() -> void:
	birds = Birds.attach(self)
	birds.settle("pigeon", Vector2(-60.5, -1.5), 4.2, 16, [WalkMap.PAVED])
	birds.settle("pigeon", Vector2(-50.5, 5.0), 2.4, 7, [WalkMap.PAVED])
	birds.settle("sparrow", Vector2(-4.0, 5.6), 2.6, 9, [WalkMap.SOFT])
	birds.settle("sparrow", Vector2(27.2, 5.0), 2.8, 8, [WalkMap.SOFT])
	birds.settle("sparrow", Vector2(-60.0, -33.6), 3.0, 9, [WalkMap.SOFT])
	birds.settle("crow", Vector2(-34.0, 38.0), 4.0, 5, [WalkMap.SOFT])
	birds.settle("crow", Vector2(-88.0, 28.0), 5.0, 6, [WalkMap.SOFT])
	birds.settle("crow", Vector2(0.5, 92.0), 3.5, 4, [WalkMap.SOFT])
	for c: Node in world.find_children("crows", "", true, false):
		if c is Crows:
			birds.perched("crow", (c as Crows).hand_over())


## The ridges of the roofs, once the climate has read how high everything is.
func _find_ridges() -> void:
	if Climate.current == null or Climate.current.heights == null:
		return
	var h := Climate.current.heights
	var out: Array = []
	for j in range(2, SkyHeights.DEEP - 2):
		for i in range(2, SkyHeights.WIDE - 2):
			var k := j * SkyHeights.WIDE + i
			var y := h.heights[k]
			if y < 3.0 or y > 13.0 or h.hard[k] == 0:
				continue
			var x := absf(h.heights[k - 1] - y) < 0.12 and absf(h.heights[k + 1] - y) < 0.12 \
				and h.heights[k - SkyHeights.WIDE] < y - 0.05 and h.heights[k + SkyHeights.WIDE] < y - 0.05
			var z := absf(h.heights[k - SkyHeights.WIDE] - y) < 0.12 and absf(h.heights[k + SkyHeights.WIDE] - y) < 0.12 \
				and h.heights[k - 1] < y - 0.05 and h.heights[k + 1] < y - 0.05
			if x or z:
				out.append(Vector3(SkyHeights.X0 + (i + 0.5) * SkyHeights.STEP, y, SkyHeights.Z0 + (j + 0.5) * SkyHeights.STEP))
	birds.roosts(out)


# --- What the others ask ------------------------------------------------------------------

## The land outside the map.
func outside(x: float, z: float) -> float:
	return surround.terrain_y(x, z) if surround else -0.45


func in_view(p: Vector3) -> bool:
	return _camera != null and _camera.is_position_in_frustum(p)


## How far off an animal minds a person: in the dark and in fog they are closer before it does.
func sees_far(by_day: float) -> float:
	return by_day * (1.0 if day else 0.72) * (1.15 if torch != Vector3.INF else 1.0)


func traffic_near(at: Vector3, reach: float) -> Array:
	var out: Array = []
	if traffic:
		for d in traffic.drives:
			if not d.resting and d.car.global_position.distance_to(at) < reach:
				out.append(d)
	return out


## Those small birds get up for.
func hunters() -> Array:
	return animals.filter(func(a: Animal) -> bool: return a.visible and (a is Cat or a is StrayDog) and a.speed > 0.05)


func sound_at(sound: String, at: Vector3, db := 0.0, pitch := 1.0, unit := 8.0) -> AudioStreamPlayer3D:
	var p := AudioStreamPlayer3D.new()
	p.stream = load(Animal.DIR + "audio/" + sound + ".ogg")
	p.volume_db = db
	p.pitch_scale = pitch
	p.unit_size = unit
	p.max_distance = 260.0
	p.attenuation_filter_cutoff_hz = 11000.0
	if AudioServer.get_bus_index("FeelSFX") >= 0:
		p.bus = "FeelSFX"
	add_child(p)
	p.global_position = at
	p.play()
	p.finished.connect(p.queue_free)
	return p


# --- Every frame ----------------------------------------------------------------------------

func _look_round(delta := 0.0) -> void:
	_camera = get_viewport().get_camera_3d()
	if _camera:
		eye = _camera.global_position
	main = get_tree().current_scene
	var player: Node3D = main.get("player") if main and "player" in main else null
	guest = player.global_position if player and player.visible else Vector3.INF
	if guest != Vector3.INF and delta > 0.0 and _last_guest != Vector3.INF:
		var moved := guest - _last_guest
		moved.y = 0.0
		if moved.length() < 3.0:
			guest_speed = lerpf(guest_speed, moved.length() / delta, 1.0 - exp(-6.0 * delta))
			if guest_speed > 0.4:
				guest_way = moved.normalized() if moved.length() > 0.0005 else guest_way
	elif guest == Vector3.INF:
		guest_speed = 0.0
	_last_guest = guest
	var lamp: SpotLight3D = player.get("flashlight") if player else null
	torch = lamp.global_position if lamp and lamp.is_visible_in_tree() and guest != Vector3.INF else Vector3.INF
	if lamp:
		beam = -lamp.global_basis.z
	if _presets == null and main:
		_presets = main.get_node_or_null("LightingPresets")
	if _presets:
		var h: float = _presets.get("time_hours")
		day = h >= 6.2 and h < 18.6
	var c := Climate.current
	rain = c.rain if c else 0.0
	storm = c.rain if c and c.kind == "storm" else 0.0


func _process(delta: float) -> void:
	_look_round(delta)
	if birds and birds._roosts.is_empty():
		_find_ridges()
	_herd_in -= delta
	if _herd_in <= 0.0:
		herd.step(0.15 - _herd_in)
		_herd_in = 0.15
	_hear_shots()
	_distant(delta)


func _hear_shots() -> void:
	var feel := main.get_node_or_null("GameFeel") if main else null
	var weapon: Object = feel.get("weapon") if feel else null
	if weapon == null:
		return
	var n: int = weapon.call("flash_count")
	if n > _shots and guest != Vector3.INF:
		frighten(guest)
	_shots = n


## Something loud at `at`.
func frighten(at: Vector3) -> void:
	for a in animals:
		if a.visible:
			a.startle(at)
	birds.startle(at)


## Far off, now and then: coyotes, a fox, a horned owl; by day a raven.
func _distant(delta: float) -> void:
	_night_call -= delta
	if _night_call > 0.0 or guest == Vector3.INF:
		return
	_night_call = rng.randf_range(55.0, 150.0)
	if storm > 0.4:
		return
	var a := rng.randf_range(PI * 0.55, PI * 1.9)              # the woods lie north, west and south
	var at := eye + Vector3(sin(a), 0.12, cos(a)) * 90.0
	if day:
		sound_at("raven", at, -4.0, 1.0, 16.0)
		return
	match rng.randi() % 5:
		0, 1: sound_at("horned_owl", at, -4.0, rng.randf_range(0.95, 1.05), 20.0)
		2: sound_at("fox", at, -6.0, 1.0, 16.0)
		3: sound_at("coyotes_0", at, -5.0, 1.0, 20.0)
		4: sound_at("coyotes_1", at, -5.0, 1.0, 20.0)
