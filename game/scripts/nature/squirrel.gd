class_name Squirrel
extends Animal
## A grey squirrel under its tree: eats something held in both hands, runs a
## few metres, eats again. When someone comes it is up the trunk and round to
## the far side of it, scolding from there. Out by day, and not in the rain.

var tree: Transform3D
var trunk: Array = []                # NatureKit.trunk: [height, middle x, middle z, radius]
var _mood := "down"                  # down, in, up, high
var _t := 0.0
var _climb := 0.0
var _round := 0.0


func ready_to_go(manager: Wildlife, standing: Transform3D, stem: Array) -> void:
	drawn = 34.0
	long = 0.12
	tree = standing
	trunk = stem
	setup("squirrel", manager)
	nimble = 9.0
	quick = 16.0
	rest = "eat"
	_come_down()


func _foot(a: float) -> Vector3:
	var p := tree.origin + Vector3(sin(a), 0, cos(a)) * (_width(0.3) + 0.12)
	return Vector3(p.x, ground(p.x, p.z), p.z)


func _width(high: float) -> float:
	return _slice(high)[3] * tree.basis.get_scale().x


## The trunk at a height in metres above its foot.
func _slice(high: float) -> Array:
	var size := tree.basis.get_scale().x
	var last: Array = trunk[0]
	for s: Array in trunk:
		if float(s[0]) * size > high:
			var t := inverse_lerp(float(last[0]) * size, float(s[0]) * size, high) if s != last else 0.0
			return [high, lerpf(last[1], s[1], t), lerpf(last[2], s[2], t), lerpf(last[3], s[3], t)]
		last = s
	return last


func _come_down() -> void:
	held = false
	visible = true
	_mood = "down"
	var at := map.near(tree.origin, 3.2, [WalkMap.SOFT, WalkMap.PAVED], rng, 0.8)
	put(at if at != Vector3.INF else _foot(rng.randf() * TAU), rng.randf() * TAU)
	_t = rng.randf_range(2.0, 7.0)


func think(dt: float) -> void:
	_t -= dt
	var awake := wild.day and wild.rain < 0.25
	match _mood:
		"in":                                            # in the crown, or asleep
			if awake and _t <= 0.0 and Vector2(wild.eye.x - tree.origin.x, wild.eye.z - tree.origin.z).length() > 13.0:
				_come_down()
		"down":
			if not awake and wild.eye.distance_to(position) > 25.0:
				_hide(30.0)
			elif gap < 5.5 + wild.guest_speed * 0.8 or (wild.dog and wild.dog.position.distance_to(position) < 4.5):
				_flee()
			elif _t <= 0.0 and not on_way():
				var to := map.near(tree.origin, 4.5, [WalkMap.SOFT, WalkMap.PAVED], rng, 0.7)
				if to != Vector3.INF and map.clear(position, to):
					go(to, "run", 2.4)
				_t = rng.randf_range(3.0, 9.0)
		"high":
			if _t <= 0.0:
				_hide(rng.randf_range(20.0, 45.0))


func _flee() -> void:
	_mood = "up"
	_climb = -1.0
	_round = atan2(position.x - tree.origin.x, position.z - tree.origin.z)
	var foot := _foot(_round)
	follow(PackedVector3Array([position, foot]), "run", 4.2)
	if rng.randf() < 0.8:
		cry("squirrel_%d" % (rng.randi() % 2), -4.0, 1.12, 6.0)


func arrived() -> void:
	if _mood == "up" and _climb < 0.0:
		_climb = 0.05
		held = true
		_clip = ""


func _hide(seconds: float) -> void:
	_mood = "in"
	_t = seconds
	visible = false


func startle(at: Vector3) -> void:
	if _mood == "down" and at.distance_to(position) < 60.0:
		_flee()


func _process(delta: float) -> void:
	super(delta)
	if held and visible:
		_up_the_trunk(delta)


## Along the bark, spiralling to the side away from whoever is looking.
func _up_the_trunk(delta: float) -> void:
	var top := 5.2
	if _climb < top:
		_climb = minf(_climb + 3.0 * delta, top)
		if _climb >= top:
			_mood = "high"
			_t = rng.randf_range(4.0, 9.0)
	var hidden := atan2(tree.origin.x - wild.eye.x, tree.origin.z - wild.eye.z)
	var turn := clampf(angle_difference(_round, hidden + (0.55 if _climb >= top else 0.0)), -1.0, 1.0) * 2.4 * delta
	_round += turn
	var s := _slice(_climb)
	var middle := tree * Vector3(s[1], 0, s[2])
	var out := Vector3(sin(_round), 0, cos(_round))
	position = Vector3(middle.x, tree.origin.y + _climb, middle.z) + out * (float(s[3]) * tree.basis.get_scale().x + 0.005)
	var up := Vector3.UP.rotated(out, -turn / maxf(3.0 * delta, 0.001) * 0.4 if _climb < top else 0.0)
	basis = Basis(out.cross(up), out, up).orthonormalized()
	speed = 2.6 if _climb < top else 0.0
	legs = "run"
	rest = "run"
	if _climb >= top:
		clips.speed_scale = 0.0


func _animate(delta: float) -> void:
	if held and _mood == "high":
		return                                           # flat against the bark, not moving
	super(delta)
