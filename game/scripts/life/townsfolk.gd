class_name Townsfolk
extends Node3D
## Who is out in Chernobyl (town.gd adds this once the town is built).
##
## Twenty-three people, each with a day of their own (town_cast.gd): by night a
## policeman, a man waiting for a bus, a woman at a pay phone, two at a fire; by
## day the market, a rake, a jogger. This node keeps their clock, answers what
## they ask of the town (where is the ground, is there a car coming, is it
## raining on me), and tells them about shots and about guns pointed at them.
## Someone whose hours end goes home, and is gone when nobody is looking.

const HORN_AT := 22.1667             # ten past ten: the hour the time clock stopped
const MILL := Vector3(4.0, 14.0, 150.0)
const VOICES := "res://assets/life/audio/"

var world: Node3D
var people: Array[Townsperson] = []
var map: WalkMap
var talk: Talk
var eye := Vector3.ZERO              # the camera
var guest := Vector3.INF             # the player, INF when there is none to notice
var ear := Vector3.INF               # where the player hears from: they may sit in their car
var fire: DrumFire

var _by_name := {}
var _camera: Camera3D
var _shots := 0
var _tick := 0.0
var _aim_tick := 0.0
var _hour := -1.0
var _steps := {}                     # kind of ground -> streams
var _voices := {}


static func wanted() -> bool:
	# Other self-tests walk fixed lines through the streets and photograph them:
	# nobody may stand in the way of a measurement.
	for arg in OS.get_cmdline_user_args():
		if arg == "--no-life":
			return false
		if arg.ends_with("-selftest") and not arg in ["--life-selftest", "--wildlife-selftest", "--cars-selftest"]:
			return false
	return true


## Everyone and everything that moves about the town: the cars, then the people.
static func come_out(world_root: Node3D) -> void:
	for i in 3:
		await world_root.get_tree().physics_frame        # the ground they stand on has to be there
	StreetTraffic.attach(world_root)
	await LoadingScreen.step("Cars on the road")
	await attach(world_root)
	if Wildlife.wanted():
		Wildlife.attach(world_root)                      # deer, a dog, cats, birds (scripts/nature/)
		await LoadingScreen.step("Animals")
	if "--wildlife-selftest" in OS.get_cmdline_user_args():
		WildlifeTest.run(world_root)
	if "--life-selftest" in OS.get_cmdline_user_args():
		LifeTest.run(world_root)
	if "--cars-selftest" in OS.get_cmdline_user_args():
		CarsTest.run(world_root)


static func attach(world_root: Node3D) -> Townsfolk:
	var t := Townsfolk.new()
	t.name = "Townsfolk"
	t.world = world_root
	t.map = WalkMap.walk_map()
	world_root.add_child(t)
	await t._gather()
	return t


func _gather() -> void:
	talk = Talk.new()
	add_child(talk)
	_put_out()
	var n := 0
	for data: Dictionary in TownCast.PEOPLE:
		var p := Townsperson.new()
		p.setup(data, self)
		add_child(p)
		p.visible = false
		people.append(p)
		_by_name[data["who"]] = p
		n += 1
		if n % 6 == 0:
			await LoadingScreen.step("The neighbours")
	map.path(Vector3(-10, 0, 14), Vector3(-12, 0, 14))        # build the way-finding grid now, not at the first step
	_look_round()
	_hours(true)


func person(who: String) -> Townsperson:
	return _by_name.get(who)


## Lloyd's suitcase, Lou's cones, the drum with the fire.
func _put_out() -> void:
	fire = DrumFire.new()
	fire.position = Vector3(TownCast.FIRE.x, ground(TownCast.FIRE.x, TownCast.FIRE.y), TownCast.FIRE.y)
	add_child(fire)
	map.block(fire.transform, Vector2(0.34, 0.34))
	for t: Array in TownCast.THINGS:
		var node := Things.make(t[0])
		var turn := Basis(Vector3.UP, deg_to_rad(t[3]))
		var at := Vector3(t[1], ground(t[1], t[2]) + float(t[4]), t[2])
		if t[0] == "crate":                                   # on its end, to sit on
			turn = turn * Basis(Vector3.BACK, PI / 2.0)
			at += Vector3(0, 0.23, 0) + turn * Vector3(0, -0.168, 0)
		node.transform = Transform3D(turn, at)
		add_child(node)
		if t[0] == "work_lamp":
			_lamp(node)


func _lamp(node: Node3D) -> void:
	var l := SpotLight3D.new()
	l.light_color = Color(1.0, 0.95, 0.85)
	l.light_energy = 3.2
	l.spot_range = 9.0
	l.spot_angle = 48.0
	l.spot_angle_attenuation = 0.8
	l.light_volumetric_fog_energy = 1.2
	l.distance_fade_enabled = true
	l.distance_fade_begin = 48.0
	l.distance_fade_length = 10.0
	l.position = Vector3(0, 1.42, 0.12)
	l.rotation_degrees = Vector3(-14.0, 180.0, 0.0)
	node.add_child(l)
	node.set_meta("light", l)


# --- What they ask of the town ------------------------------------------------------------

## The pavement's height at x, z: the lowest surface that is open to the sky within reach.
func ground(x: float, z: float) -> float:
	var h := map.height(x, z) if map else NAN
	var from := (h if not is_nan(h) else 0.0) + 0.7
	var q := PhysicsRayQueryParameters3D.create(Vector3(x, from, z), Vector3(x, from - 6.0, z), 1)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	return (hit["position"] as Vector3).y if hit else (h if not is_nan(h) else -0.4)


func level(x: float, z: float) -> float:
	var h := map.height(x, z)
	return h if not is_nan(h) else -0.4


## The ground under somebody who walks: exact near the eye, off the map elsewhere.
func ground_near(at: Vector3, old: float) -> float:
	if eye.distance_squared_to(at) > 1600.0:
		return level(at.x, at.z)
	var q := PhysicsRayQueryParameters3D.create(at + Vector3(0, 0.7, 0), at - Vector3(0, 1.2, 0), 1)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	return (hit["position"] as Vector3).y if hit else old


func way(from: Vector3, to: Vector3) -> PackedVector3Array:
	var p := map.path(from, to)
	if p.size() < 2:
		p = PackedVector3Array([from, to])
	return p


func seen(at: Vector3) -> bool:
	if _camera == null or eye.distance_to(at) > 48.0:
		return false
	return eye.distance_to(at) < 5.0 or _camera.is_position_in_frustum(at + Vector3.UP)


## The car that is in the way of the next steps, if any.
func car_across(at: Vector3, ahead: Vector3, reach: float) -> StreetTraffic.Drive:
	var traffic := _traffic()
	return traffic.across(at, at + ahead * reach) if traffic else null


## Where the others stand, or are about to stand out of the rain.
func places_taken(but: Townsperson) -> PackedVector3Array:
	var out := PackedVector3Array()
	for p in people:
		if p != but and p.visible:
			out.append(p.position if p._roof == Vector3.INF else p._roof)
	return out


## Is this bit of a way round one car free of all the others?
func free_of_cars(from: Vector3, to: Vector3, but: StreetCar) -> bool:
	var traffic := _traffic()
	return traffic == null or traffic.across(from, to, 0.15, but) == null


## Nobody is ever inside a car that drives.
func beside_cars(at: Vector3) -> Vector3:
	var traffic := _traffic()
	return traffic.beside(at) if traffic else at


func _traffic() -> StreetTraffic:
	if not is_instance_valid(_cars):
		_cars = world.get_node_or_null("StreetTraffic") as StreetTraffic
	return _cars

var _cars: StreetTraffic


func is_road_ahead(at: Vector3, ahead: Vector3) -> bool:
	var next := at + ahead * 0.9
	return map.kind(next.x, next.z) == WalkMap.ROAD and map.kind(at.x, at.z) != WalkMap.ROAD


## A car that will be at this point of the road in a moment.
func car_coming(at: Vector3) -> Node3D:
	var traffic := _traffic()
	return traffic.coming(at) if traffic else null


## How far to turn aside for whoever is ahead: everybody keeps to the right.
func dodge(p: Townsperson, ahead: Vector3) -> float:
	var most := 0.0
	for o in people:
		if o == p or not o.visible:
			continue
		var to := o.position - p.position
		to.y = 0.0
		var gap := to.length()
		if gap > 2.4 or gap < 0.01:
			continue
		var front := (to / gap).dot(ahead)
		if front < 0.45:
			continue
		var side := ahead.cross(to / gap).y               # + when they are to the left
		var miss := absf(side) * gap
		if miss < 0.75:
			var turn := (0.75 - miss) * clampf((2.4 - gap) / 1.2, 0.0, 1.0) * 1.2
			turn = -turn if side > -0.12 else turn
			if absf(turn) > absf(most):
				most = turn
	return most


## People walk faster on the road, and in the rain.
func hurry(p: Townsperson) -> float:
	var h := 1.0
	if map.kind(p.position.x, p.position.z) == WalkMap.ROAD:
		h = 1.12
	var climate := Climate.current
	if climate and climate.rain > 0.12 and p.body.holding("umbrella") == null and not map.covered(p.position.x, p.position.z):
		h = 1.28
	return h


# --- The clock ------------------------------------------------------------------------------

func hour() -> float:
	var main := get_tree().current_scene
	var presets := main.get_node_or_null("LightingPresets") if main else null
	return float(presets.get("time_hours")) if presets else 13.0


## Day is when the sun is up, whatever the weather.
func is_day() -> bool:
	var h := hour()
	return h >= 6.0 and h < 19.0


func _hours(at_once := false) -> void:
	var h := hour()
	var gone := absf(h - _hour)
	var jumped := _hour >= 0.0 and minf(gone, 24.0 - gone) > 0.5
	if _hour >= 0.0 and not jumped and _hour < HORN_AT and h >= HORN_AT:
		horn()
	_hour = h
	for p in people:
		p.look_at_clock(h, at_once or (jumped and not is_same(p.plan(h), p.stops)))


## The shift horn of a mill that has had no steam for three years. Twice.
func horn() -> void:
	Talk.learn("tone")
	for p in people:
		if p.visible:
			p.hark(MILL)
	_blow(0.0)
	_blow(9.0)


func _blow(later: float) -> void:
	get_tree().create_timer(0.05 + later, false).timeout.connect(func() -> void:
		var a := AudioStreamPlayer3D.new()
		a.stream = load("res://assets/mill/audio/horn.wav")
		a.unit_size = 90.0
		a.max_distance = 600.0
		a.volume_db = -4.0
		a.attenuation_filter_cutoff_hz = 1400.0
		a.position = MILL
		add_child(a)
		a.play()
		a.finished.connect(a.queue_free))


# --- Every frame ----------------------------------------------------------------------------

func _look_round() -> void:
	_camera = get_viewport().get_camera_3d()
	if _camera:
		eye = _camera.global_position
	var main := get_tree().current_scene
	var p: Node3D = main.get("player") if main and "player" in main else null
	guest = p.global_position if p and p.visible else Vector3.INF
	ear = MyCar.at_wheel.global_position if MyCar.at_wheel else guest


func _process(delta: float) -> void:
	_look_round()
	_tick -= delta
	var main := get_tree().current_scene
	var player := main.get("player") as CharacterBody3D if main and "player" in main else null
	if _tick <= 0.0:
		_tick = 1.0
		_hours()
		if player and not player.collision_mask & Townsperson.LAYER:
			player.collision_mask |= Townsperson.LAYER          # nobody walks through anybody
		var climate := Climate.current
		for p in people:
			p.feel_weather(climate)
			if p.visible and guest != Vector3.INF and p.state in ["stand", "walk", "sit"] and guest.distance_to(p.position) < 3.1 and _faces(p):
				talk.greet(p)
	if player:
		_aim_tick -= delta
		if _aim_tick <= 0.0:
			_aim_tick = 0.2
			_aim(player)
	var feel := main.get_node_or_null("GameFeel") if main else null
	var weapon: Object = feel.get("weapon") if feel else null
	if weapon:
		var n: int = weapon.call("flash_count")
		if n > _shots and player:
			alarm(player.global_position)
		_shots = n


## The player at the horn of a car.
func horn_near(car: Node3D) -> void:
	var nearest: Townsperson = null
	var at := car.global_position + car.global_basis.z * 1.4
	for p in people:
		var gap := p.position.distance_to(at)
		if p.visible and gap < 24.0:
			p.glance(at + Vector3(0, 1.0, 0))
			if gap < 13.0 and (nearest == null or gap < nearest.position.distance_to(at)):
				nearest = p
	if nearest:
		Talk.remark(nearest, "horn")


func alarm(at: Vector3) -> void:
	for p in people:
		if p.visible and p.position.distance_to(at) < 45.0:
			p.scare(at)


## Do they have the player before them?
func _faces(p: Townsperson) -> bool:
	var to := guest - p.position
	to.y = 0.0
	return to.normalized().dot(Vector3(sin(p.rotation.y), 0, cos(p.rotation.y))) > 0.1


## A gun held up to somebody.
func _aim(player: Node3D) -> void:
	var rig: Object = player.get("rig")
	if rig == null or not rig.get("aiming") or not rig.get("equipped") or _camera == null:
		return
	var line := -_camera.global_basis.z
	for p in people:
		if not p.visible or p.position.distance_to(player.global_position) > 13.0:
			continue
		var to := p.position + Vector3(0, 1.2, 0) - eye
		var along := to.dot(line)
		if along > 0.5 and (to - line * along).length() < 0.42:
			p.aimed_at()


# --- Sounds -----------------------------------------------------------------------------------

func footstep(speaker: AudioStreamPlayer3D, at: Vector3, rng: RandomNumberGenerator) -> void:
	var kind := map.kind(at.x, at.z)
	var on := "grass" if kind == WalkMap.SOFT else ("wood" if kind == WalkMap.BOARDS else "concrete")
	var weather := Climate.current.underfoot(at) if Climate.current else ""
	on = weather if weather != "" else on
	if not _steps.has(on):
		_steps[on] = []
		for i in 4:
			_steps[on].append(load("res://assets/feel/audio/step_%s_%d.wav" % [on, i] if weather == "" else "res://assets/climate/step_%s_%d.ogg" % [on, i]))
	speaker.stream = _steps[on][rng.randi() % 4]
	speaker.pitch_scale = rng.randf_range(0.9, 1.08)
	speaker.play()


## A sound from somebody's mouth or hands, if there is one of that name.
func sound(speaker: AudioStreamPlayer3D, what: String, later := 0.0) -> void:
	if not _voices.has(what):
		var found: Array[AudioStream] = []
		for i in 4:
			var path := "%s%s_%d.ogg" % [VOICES, what, i]
			if ResourceLoader.exists(path):
				found.append(load(path))
		_voices[what] = found
	var from: Array = _voices[what]
	if from.is_empty() or eye.distance_to(speaker.global_position if speaker.is_inside_tree() else Vector3.INF) > 32.0:
		return
	get_tree().create_timer(maxf(later, 0.01), false).timeout.connect(func() -> void:
		if is_instance_valid(speaker):
			speaker.stream = from[randi() % from.size()]
			speaker.pitch_scale = randf_range(0.95, 1.04)
			speaker.play())
