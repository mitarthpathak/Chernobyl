class_name Rabbit
extends Animal
## A cottontail on a lawn: sits, sits up, hops half a metre and sits again.
## Come close and it is across the garden in two seconds, in zigzags.

var home := Vector3.ZERO
var _t := 0.0
var _running := false


func ready_to_go(manager: Wildlife, at: Vector2) -> void:
	drawn = 38.0
	long = 0.16
	setup("rabbit", manager)
	home = map.on_ground(at.x, at.y)
	nimble = 7.0
	quick = 14.0
	rest = "sit"
	put(home, rng.randf() * TAU)
	_t = rng.randf_range(1.0, 7.0)


func think(dt: float) -> void:
	_t -= dt
	if _running:
		if not on_way():
			_running = false
			_t = rng.randf_range(3.0, 8.0)
		return
	if gap < 4.2 + wild.guest_speed * 0.9:
		_bolt(wild.guest)
		return
	if wild.dog and wild.dog.visible and wild.dog.position.distance_to(position) < 5.0:
		_bolt(wild.dog.position)
		return
	for d in wild.traffic_near(position, 13.0 if map.kind(position.x, position.z) == WalkMap.ROAD else 5.5):
		if absf(d.v) > 1.0:
			_bolt(d.car.global_position)
			return
	var minds := gap < 12.0
	rest = "alert" if minds else "sit"
	watch = wild.guest + Vector3.UP if minds else Vector3.INF
	if minds or on_way() or _t > 0.0:
		return
	if wild.rain > 0.3 and map.covered(position.x, position.z):
		_t = 10.0
		return
	if position.distance_to(home) > 18.0 and wild.eye.distance_to(position) > 45.0 and wild.eye.distance_to(home) > 45.0:
		put(home, rng.randf() * TAU)                 # back where it lives, with nobody there to see
	var to := map.near(position if rng.randf() < 0.7 else home, rng.randf_range(0.6, 3.0), [WalkMap.SOFT], rng, 0.5)
	if to != Vector3.INF and map.clear(position, to):
		go(to, "hop")
	_t = rng.randf_range(2.0, 9.0)


func _bolt(from: Vector3) -> void:
	var to := away_from(from, 9.0, 17.0)
	if to == Vector3.INF:
		return
	var way := map.path(position, to, false, false)
	if way.size() < 2:
		return
	var zigzag := PackedVector3Array([way[0]])
	var side := 1.0 if rng.randf() < 0.5 else -1.0
	for i in range(1, way.size()):
		var d := way[i] - way[i - 1]
		var n := floori(d.length() / 2.3)
		for k in range(1, n):
			var p := way[i - 1] + d * (float(k) / n) + Vector3(d.z, 0, -d.x).normalized() * side * rng.randf_range(0.35, 0.8)
			side = -side
			if map.open(p.x, p.z) and map.clear(zigzag[-1], p):
				zigzag.append(p)
		zigzag.append(way[i])
	follow(zigzag, "run", rng.randf_range(5.6, 6.8))
	watch = Vector3.INF
	rest = "alert"
	_running = true


func startle(at: Vector3) -> void:
	if at.distance_to(position) < 60.0 and not (_running and on_way()):
		_bolt(at)
