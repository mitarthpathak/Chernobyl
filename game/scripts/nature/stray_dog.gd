class_name StrayDog
extends Animal
## The dog nobody owns. It does its round of the bins, posts and doorsteps,
## smells at each, sits a while, barks at a car or a cat. It keeps an eye on
## people; someone who walks up to it slowly may pat it (E), and then it comes
## along for a few minutes, sits when they stop and runs when they run. Shots
## send it off with its tail down. In the rain it finds a roof, shakes itself
## and lies down.

## Where it goes: x, z.
const HAUNTS := [
	Vector2(6.9, 9.9), Vector2(2.9, 9.6), Vector2(-4.4, 10.2), Vector2(-12.4, 9.8), Vector2(12.9, 10.1), Vector2(21.6, 9.9), Vector2(-3.0, 18.4),
	Vector2(-9.0, 18.9), Vector2(-17.9, 18.8), Vector2(-24.3, 9.9), Vector2(-33.4, 18.9), Vector2(-36.6, 9.5), Vector2(-34.0, 26.0),
	Vector2(-44.6, 9.2), Vector2(-52.0, 0.0), Vector2(-61.5, 3.4), Vector2(-66.6, -2.2), Vector2(-57.0, -8.6), Vector2(-49.4, 6.0),
	Vector2(-34.0, -22.6), Vector2(-26.0, -28.9), Vector2(-9.8, -28.9), Vector2(8.6, -28.9), Vector2(-12.6, -21.0), Vector2(1.8, -20.9),
	Vector2(-1.0, 27.4), Vector2(-0.9, 43.4), Vector2(7.4, 33.0), Vector2(-45.0, 26.0), Vector2(-44.6, 45.8), Vector2(-76.0, -21.0), Vector2(-79.4, 9.0)]

var _mood := "roam"                  # roam, smell, idle, lie, minds, along, flee, shelter
var _t := 0.0
var _friend := 0.0                   # seconds it will still come along
var _still := 0.0                    # how long whoever it follows has stood
var _last := -1
var _barked := 6.0
var _barks: Array = []               # seconds until the next ones are heard
var _wet := 0.0
var _way_age := 0.0
var _sniffs := 0


func ready_to_go(manager: Wildlife, at: Vector2) -> void:
	drawn = 65.0
	long = 0.46
	setup("dog", manager)
	name = "StrayDog"
	nimble = 4.2
	quick = 5.0
	rest = "stand"
	add_to_group(Usable.GROUP)
	put(map.on_ground(at.x, at.y), -1.9)
	_mood = "idle"
	_t = 5.0


func think(dt: float) -> void:
	_t -= dt
	_barked -= dt
	_way_age += dt
	_friend = maxf(_friend - dt, 0.0)
	_wet = move_toward(_wet, 1.0 if wild.rain > 0.1 and not map.covered(position.x, position.z) else 0.0, dt / (12.0 if wild.rain > 0.1 else 60.0))
	if acting():
		return
	_notice_things()
	watch = Vector3.INF
	head_free = 1.0
	if wild.guest != Vector3.INF and gap < 11.0 and _mood in ["roam", "idle", "lie", "minds", "along"]:
		watch = wild.guest + Vector3(0, 1.35, 0)
	if _friend > 0.0 and _mood != "flee" and wild.guest != Vector3.INF:
		_come_along(dt)
		return
	wag(0.0)
	if _mood == "along":
		_mood = "idle"
		_t = 3.0
	if wild.rain > 0.14 and _mood not in ["shelter", "flee"]:
		_to_shelter()
		return
	match _mood:
		"roam":
			if gap < 3.4 and wild.guest_speed < 3.0:
				stop()
				_mood = "minds"
				_t = rng.randf_range(4.0, 9.0)
			elif not on_way():
				_smell_about()
		"smell":
			head_free = 0.0
			if not on_way():
				_sniffs -= 1
				if _sniffs > 0:
					var p := map.near(position, 0.9, [WalkMap.SOFT, WalkMap.PAVED, WalkMap.ROAD], rng, 0.35)
					if p != Vector3.INF:
						go(p, "sniff", 0.33)
				else:
					_mood = "idle"
					rest = "sit" if rng.randf() < 0.35 else "stand"
					_t = rng.randf_range(2.0, 7.0)
		"idle":
			if gap < 3.4:
				_mood = "minds"
				_t = 6.0
			elif _t <= 0.0:
				if rng.randf() < (0.12 if wild.day else 0.2):
					_mood = "lie"
					rest = "lie"
					_t = rng.randf_range(20.0, 50.0)
				else:
					_next_haunt()
		"lie":
			if _t <= 0.0 or gap < 2.0:
				rest = "stand"
				_mood = "idle"
				_t = 2.0
		"minds":
			_mind_person()
		"flee":
			if not on_way():
				rest = "stand"
				_mood = "idle"
				_t = rng.randf_range(8.0, 16.0)
				if rng.randf() < 0.5:
					cry("dog_whine", -6.0, 1.0, 5.0)
		"shelter":
			if not on_way():
				if _wet > 0.35:
					_shake()
				elif rest != "lie" and _t <= 0.0:
					rest = "lie" if rng.randf() < 0.6 else "sit"
					_t = 30.0
				if wild.rain < 0.05 and rng.randf() < 0.03:
					_mood = "idle"
					rest = "stand"
					_t = 2.0


func _next_haunt() -> void:
	var best := -1
	for i in 12:
		var k := rng.randi() % HAUNTS.size()
		var d := HAUNTS[k].distance_to(Vector2(position.x, position.z)) as float
		if k != _last and d > 5.0 and d < 42.0:
			best = k
			break
	if best < 0:
		_t = 3.0
		return
	_last = best
	var trotting := rng.randf() < 0.62
	if go(map.on_ground(HAUNTS[best].x, HAUNTS[best].y), "trot" if trotting else "walk", rng.randf_range(1.8, 2.2) if trotting else rng.randf_range(0.75, 0.95)):
		_mood = "roam"
		rest = "stand"
	else:
		_t = 2.0


func _smell_about() -> void:
	_mood = "smell"
	_sniffs = rng.randi_range(2, 4)
	rest = "stand"


## Somebody close by: look, sit down if they are quiet, step away if they press.
func _mind_person() -> void:
	wag(0.35 if gap < 3.0 and wild.guest_speed < 2.0 else 0.0)
	rest = "sit" if gap < 3.0 and wild.guest_speed < 1.0 else "stand"
	if absf(angle_difference(yaw, way_to(wild.guest))) > 0.9 and facing == INF and rest == "stand":
		facing = way_to(wild.guest)
	if gap < 5.0 and wild.guest_speed > 4.2:
		_run_from(wild.guest, 9.0, 16.0)
	elif gap > 6.0 or _t <= 0.0:
		_mood = "idle"
		_t = 0.5 if gap > 6.0 else 4.0


func _come_along(dt: float) -> void:
	_mood = "along"
	_still = _still + dt if wild.guest_speed < 0.4 else 0.0
	wag(0.7 if gap < 3.0 else 0.25)
	if map.kind(wild.guest.x, wild.guest.z) == WalkMap.BLOCKED and gap < 9.0:
		# indoors: it waits outside
		if on_way() and _way_age > 3.0:
			stop()
		rest = "lie" if _still > 6.0 or gap > 4.0 else "sit"
		return
	if gap < 2.3:
		if on_way() and wild.guest_speed < 0.6:
			stop()
		rest = "sit" if _still > 1.2 else "stand"
		if _still > 0.6 and facing == INF and rest == "stand" and absf(angle_difference(yaw, way_to(wild.guest))) > 0.8:
			facing = way_to(wild.guest)
		return
	if _way_age > 0.45 and (gap > 3.0 or wild.guest_speed > 0.5):
		_way_age = 0.0
		var beside := wild.guest + Vector3(wild.guest_way.z, 0, -wild.guest_way.x) * 1.1 + wild.guest_way * 0.4
		var fast := maxf(wild.guest_speed, 0.8) + clampf((gap - 2.5) * 0.7, 0.0, 4.5)
		var clip := "walk" if fast < 1.25 else ("trot" if fast < 3.4 else "run")
		rest = "stand"
		if not go(map.on_ground(beside.x, beside.z), clip, minf(fast, 7.2)):
			go(map.on_ground(wild.guest.x, wild.guest.z), clip, minf(fast, 7.2))


func _notice_things() -> void:
	if _barked > 0.0 or _mood in ["flee", "shelter"] or wild.guest == Vector3.INF or wild.eye.distance_to(position) > 60.0:
		return
	for d in wild.traffic_near(position, 9.0):
		if d.v > 2.0:
			_bark_at(d.car.global_position)
			return
	for a in wild.animals:
		if (a is Cat or a is Deer or a is Squirrel) and a.visible and a.position.distance_to(position) < (8.0 if a is Cat else 14.0):
			_bark_at(a.position)
			return
	if gap < 7.0 and _friend <= 0.0 and wild.guest_speed > 4.5:
		_bark_at(wild.guest)


func _bark_at(at: Vector3) -> void:
	_barked = rng.randf_range(14.0, 34.0)
	if on_way():
		stop()
	speed = 0.0
	yaw = lerp_angle(yaw, way_to(at), 0.7)
	act("bark")
	_barks = [0.14, 0.48, 0.93]           # with the three in the clip


func _shake() -> void:
	_wet = 0.0
	act("shake")
	cry("dog_shake", -5.0, 1.0, 4.0)
	_t = 1.5


func _to_shelter() -> void:
	var dry := map.shelter(position, 34.0)
	_mood = "shelter"
	_t = 2.0
	if dry != Vector3.INF and not map.covered(position.x, position.z):
		go(dry, "trot", 2.6)


func _run_from(from: Vector3, least: float, most: float) -> void:
	var to := away_from(from, least, most)
	if to != Vector3.INF and go(to, "run", 6.4):
		_mood = "flee"
		wag(0.0)


func startle(at: Vector3) -> void:
	if at.distance_to(position) < 70.0:
		_friend = minf(_friend, 0.0) if at.distance_to(position) > 4.0 else _friend * 0.3
		_run_from(at, 18.0, 34.0)


func _process(delta: float) -> void:
	super(delta)
	for i in range(_barks.size() - 1, -1, -1):
		_barks[i] -= delta
		if _barks[i] <= 0.0:
			_barks.remove_at(i)
			cry("dog_bark_%d" % (rng.randi() % 3), -1.0, 1.0, 9.0)


# --- E --------------------------------------------------------------------------------

func use_hint() -> String:
	return "pat the dog" if not acting() and _mood in ["minds", "along", "idle", "lie", "shelter"] and speed < 0.5 else ""


func use_reach() -> float:
	return 1.9


func use_at() -> Vector3:
	return position + Vector3(0, 0.5, 0)


func use(_player: Node3D) -> void:
	Talk.learn("biscuit")
	var first := _friend <= 0.0
	_friend = 210.0
	_still = 0.0
	rest = "sit"
	wag(1.0)
	facing = way_to(wild.guest)
	if first and rng.randf() < 0.6:
		cry("dog_whine", -10.0, 1.15, 4.0)
