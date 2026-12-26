class_name Townsfolk
extends Node3D
## Who is out in Chernobyl, and where (town.gd adds this once the town is built).
##
## By day nine people are about: neighbours talking at the corner of Mill Road, a
## man walking past number 14, a couple in the market square. At night only those
## with `night` are left. Someone whose hours end does
## not blink out in front of the player: they go when nobody is looking.
##
## Places are Godot x, z. A `path` is walked to its end and back.
## life_test.gd walks every one of them against the town's collision.

const CAST := [
	# the corner across from number 14
	{"who": "ruth", "sex": "f", "at": Vector2(-6.2, 18.85), "with": "carol"},
	{"who": "carol", "sex": "f", "at": Vector2(-7.35, 18.7), "with": "ruth"},
	{"who": "danny", "sex": "m", "at": Vector2(-1.55, 19.0), "facing": 50.0, "night": true},
	# Ashgrove, both pavements
	# (round the pole, the mailbox and the bins in front of number 14)
	{"who": "walter", "sex": "m", "start": 0.35, "clip": "walk", "night": true,
		"path": [Vector2(-11.0, 9.55), Vector2(-5.6, 9.5), Vector2(-4.4, 8.92), Vector2(-3.6, 8.92), Vector2(-2.4, 9.5),
			Vector2(5.6, 9.6), Vector2(6.6, 9.95), Vector2(7.6, 9.95), Vector2(8.6, 9.55), Vector2(10.6, 9.5)]},
	{"who": "marcus", "sex": "m", "path": [Vector2(-36.5, 18.5), Vector2(-8.8, 18.5)], "start": 0.6, "clip": "walk_b", "night": true},
	# the market square
	{"who": "diane", "sex": "f", "at": Vector2(-57.4, 3.6), "with": "ray"},
	{"who": "ray", "sex": "m", "at": Vector2(-56.2, 3.2), "with": "diane"},
	{"who": "frank", "sex": "m", "path": [Vector2(-62.3, 9.4), Vector2(-48.0, 9.4)], "start": 0.2, "clip": "stroll", "night": true},
	# beside his pickup on Garden Lane
	{"who": "hank", "sex": "m", "at": Vector2(-7.2, -28.95), "facing": 20.0, "night": true},
]

var world: Node3D
var people: Array[Townsperson] = []
var _shots := 0
var _tick := 0.0


static func wanted() -> bool:
	# Other self-tests walk fixed lines through the streets and photograph them:
	# nobody may stand in the way of a measurement.
	for arg in OS.get_cmdline_user_args():
		if arg == "--no-life":
			return false
		if arg.ends_with("-selftest") and not arg in ["--life-selftest", "--wildlife-selftest"]:
			return false
	return true


## Everyone and everything that moves about the town: the cars, then the people.
static func come_out(world_root: Node3D) -> void:
	for i in 3:
		await world_root.get_tree().physics_frame        # the ground they stand on has to be there
	StreetTraffic.attach(world_root)
	await LoadingScreen.step("Cars on the road")
	attach(world_root)
	await LoadingScreen.step("The neighbours")
	if Wildlife.wanted():
		Wildlife.attach(world_root)                      # deer, a dog, cats, birds (scripts/nature/)
		await LoadingScreen.step("Animals")
	if "--wildlife-selftest" in OS.get_cmdline_user_args():
		WildlifeTest.run(world_root)
	if "--life-selftest" in OS.get_cmdline_user_args():
		LifeTest.run(world_root)


static func attach(world_root: Node3D) -> Townsfolk:
	var t := Townsfolk.new()
	t.name = "Townsfolk"
	t.world = world_root
	world_root.add_child(t)
	t._gather()
	return t


## The pavement's height at x, z: the lowest surface that is open to the sky within reach.
func ground(x: float, z: float) -> float:
	var q := PhysicsRayQueryParameters3D.create(Vector3(x, 1.4, z), Vector3(x, -6.0, z), 1)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	return (hit["position"] as Vector3).y if hit else -0.4


func _gather() -> void:
	var by_name := {}
	for data: Dictionary in CAST:
		var p := Townsperson.new()
		p.setup(data, data["sex"])
		add_child(p)
		p.place(ground)
		people.append(p)
		by_name[data["who"]] = p
	for p in people:
		if p.spec.has("with"):
			p.partner = by_name[p.spec["with"]]
			p._yaw = p._heading(p.partner.position - p.position)
			if not p.partner.speaking:
				p.speaking = true
	_hours(true)


## Day is when the sun is up, whatever the weather.
func is_day() -> bool:
	var main := get_tree().current_scene
	var presets := main.get_node_or_null("LightingPresets") if main else null
	if presets == null:
		return true
	var hours: float = presets.get("time_hours")
	return hours >= 6.0 and hours < 19.0


func _hours(at_once := false) -> void:
	var day := is_day()
	var cam := get_viewport().get_camera_3d()
	for p in people:
		var out: bool = day or p.at_night
		if out == p.visible:
			continue
		if not at_once and cam and cam.global_position.distance_to(p.global_position) < 30.0 \
				and cam.is_position_in_frustum(p.global_position + Vector3.UP):
			continue
		p.visible = out
		p._shape.set_deferred("disabled", not out)


func _process(delta: float) -> void:
	_tick -= delta
	var main := get_tree().current_scene
	if _tick <= 0.0:
		_tick = 1.0
		_hours()
		var body: CharacterBody3D = main.get("player") if main and "player" in main else null
		if body and not body.collision_mask & Townsperson.LAYER:
			body.collision_mask |= Townsperson.LAYER          # nobody walks through anybody
	var feel := main.get_node_or_null("GameFeel") if main else null
	var weapon: Object = feel.get("weapon") if feel else null
	if weapon:
		var n: int = weapon.call("flash_count")
		if n > _shots:
			var player: Node3D = main.get("player")
			for p in people:
				if p.visible and p.global_position.distance_to(player.global_position) < 45.0:
					p.scare(player.global_position)
		_shots = n
