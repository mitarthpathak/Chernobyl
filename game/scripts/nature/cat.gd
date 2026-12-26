class_name Cat
extends Animal
## A cat of the street. It has its places (a porch, a warm bonnet, a doorstep)
## and goes from one to the next when it likes: sits, washes, lies with its
## paws tucked in. It lets people come close if they walk, says something, and
## purrs when it is stroked (E). It does not wait for people who run, for dogs
## or for shots. In the rain it stays under a roof.

const TALK := ["cat_meow_0", "cat_meow_1", "cat_meow_2"]

const CAROL := Vector2(-55.55, 7.05)     # beside her bench on the market square

var spots: Array = []                # [Vector3, yaw, dry]
var _found := false
var _at := 0
var _next := 0
var _t := 0.0
var _mood := "rest"                  # rest, walk, flee, hide, stroked
var _said := 0.0
var _purr: AudioStreamPlayer3D
var _happy := 0.0


func ready_to_go(manager: Wildlife, coat: String, places: Array, size := 1.0) -> void:
	drawn = 48.0
	long = 0.24
	setup("cat", manager, coat)
	model.scale = Vector3.ONE * size
	name = coat.to_pascal_case()
	nimble = 5.0
	quick = 7.0
	spots = places
	add_to_group(Usable.GROUP)
	_sit_down(0)


func _sit_down(which: int) -> void:
	_at = which
	var s: Array = spots[which]
	held = true
	stop()
	speed = 0.0
	position = s[0]
	yaw = s[1]
	basis = Basis(Vector3.UP, yaw)
	_mood = "rest"
	_pose()


func _pose() -> void:
	var roll := rng.randf()
	rest = "sit" if roll < 0.45 else ("wash" if roll < 0.70 else "loaf")
	_t = rng.randf_range(12.0, 40.0) if rest != "wash" else rng.randf_range(8.0, 16.0)


func think(dt: float) -> void:
	_t -= dt
	_said -= dt
	_happy = maxf(_happy - dt, 0.0)
	if _purr:
		_purr.volume_db = move_toward(_purr.volume_db, -9.0 if _happy > 0.0 else -50.0, dt * (30.0 if _happy > 0.0 else 9.0))
		if _purr.volume_db <= -49.0 and _purr.playing:
			_purr.stop()
	var danger := gap < 5.5 and wild.guest_speed > 3.6 and _happy <= 0.0
	if wild.dog and wild.dog.position.distance_to(position) < 3.2 and position.y - wild.dog.position.y < 0.5:
		danger = true
	if danger and _mood != "flee" and _mood != "hide":
		_flee(wild.guest if gap < 5.5 else wild.dog.position)
		return
	match _mood:
		"rest":
			var minds := gap < 7.0
			watch = wild.guest + Vector3(0, 1.45, 0) if minds else Vector3.INF
			head_free = {"sit": 1.0, "loaf": 0.8, "wash": 0.0}.get(rest, 1.0)
			if minds and rest == "wash" and gap < 4.0:
				rest = "sit"
			if gap < 2.4 and _said <= 0.0 and wild.guest_speed < 2.5:
				_said = rng.randf_range(9.0, 22.0)
				cry(TALK[rng.randi() % TALK.size()], -7.0, 1.0, 3.5)
			if _happy > 0.0:
				rest = "sit"
			elif _t <= 0.0:
				if rng.randf() < 0.5 or gap < 6.0:
					_pose()
				else:
					_wander()
		"walk", "flee":
			watch = Vector3.INF
			if not on_way():
				_sit_down(_next) if _mood == "walk" else _vanish()
		"hide":
			if _t <= 0.0 and wild.eye.distance_to(spots[_next][0]) > 12.0:
				visible = true
				_sit_down(_next)


func _wander() -> void:
	if name == &"CatGrey" and not _found and Talk.has_told("carol", "toby"):
		_found = true                       # she sits there every day now, with something in a paper bag
		spots.append([map.on_ground(CAROL.x, CAROL.y), deg_to_rad(118.0), false])
	for i in 6:
		_next = rng.randi() % spots.size() if not _found or rng.randf() < 0.45 else spots.size() - 1
		if _next != _at and (wild.rain < 0.1 or spots[_next][2]):
			break
	if _next == _at or (wild.rain >= 0.1 and not spots[_next][2]):
		_pose()
		return
	var to: Vector3 = spots[_next][0]
	held = false
	position = map.on_ground(position.x, position.z) if absf(position.y - map.height(position.x, position.z)) > 0.25 else position
	if go(to, "stalk" if rng.randf() < 0.2 else "walk", rng.randf_range(0.5, 0.75)):
		_mood = "walk"
	else:
		_sit_down(_at)


func _flee(from: Vector3) -> void:
	held = false
	watch = Vector3.INF
	position.y = ground(position.x, position.z)
	var to := away_from(from, 10.0, 18.0)
	_next = rng.randi() % spots.size()
	if to == Vector3.INF or not go(to, "run", 6.2):
		return
	_mood = "flee"
	quick = 16.0


func _vanish() -> void:
	quick = 7.0
	if gap < 9.0:
		_flee(wild.guest)
		return
	rest = "sit"
	watch = wild.guest + Vector3.UP
	if _mood == "flee":
		_mood = "wait"
		_t = rng.randf_range(12.0, 25.0)


func startle(at: Vector3) -> void:
	if at.distance_to(position) < 55.0 and _mood in ["rest", "walk", "wait"]:
		_flee(at)


func _process(delta: float) -> void:
	super(delta)
	if _mood == "wait":
		if gap < 6.0:
			_flee(wild.guest)
		elif _t <= 0.0:
			_wander()


# --- E ------------------------------------------------------------------------------

func use_hint() -> String:
	return "stroke the cat" if _mood == "rest" and _happy < 3.0 else ""


func use_reach() -> float:
	return 1.7


func use_at() -> Vector3:
	return position + Vector3(0, 0.25, 0)


func use(_player: Node3D) -> void:
	if name == &"CatGrey":                 # white paws, a tabby: there is a poster of him on every other pole
		Talk.learn("toby")
	_happy = 16.0
	rest = "sit"
	_t = 20.0
	if _purr == null:
		_purr = AudioStreamPlayer3D.new()
		_purr.stream = load(DIR + "audio/cat_purr.ogg")
		(_purr.stream as AudioStreamOggVorbis).loop = true
		_purr.unit_size = 1.6
		_purr.max_distance = 12.0
		_purr.volume_db = -30.0
		add_child(_purr)
	if not _purr.playing:
		_purr.volume_db = -24.0
		_purr.play()
