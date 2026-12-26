class_name Deer
extends Animal
## White-tailed deer, a buck and his does. They graze on the lawns at the edge
## of the town and in the wood, one always looking up. Whoever comes close is
## stared at, then snorted at, and then they are gone: tails up, over the
## fences and into the trees. Some minutes later they are somewhere else.
##
## The herd decides (Herd.step, called by Wildlife); a deer only grazes.

class Herd extends RefCounted:
	var wild: Wildlife
	var members: Array[Deer] = []
	var places: Array = []           # [where, how wide, [the way out: x, z ...]]
	var place := 0
	var mood := "easy"               # easy, alert, running, gone
	var timer := 0.0
	var _calm := 0.0
	var _snorts := 0

	func settle(which: int) -> void:
		place = which % places.size()
		mood = "easy"
		timer = 0.0
		var at: Vector2 = places[place][0]
		var middle := wild.map.on_ground(at.x, at.y)
		var first := true
		for d in members:
			var p := middle if first else wild.map.near(middle, places[place][1], [WalkMap.SOFT], d.rng, 1.2)
			d.home = middle
			d.reach = places[place][1]
			d.gone = false
			d.visible = true
			d.put(p if p != Vector3.INF else middle, d.rng.randf() * TAU)
			first = false

	func nearest() -> float:
		var best := INF
		for d in members:
			if not d.gone:
				best = minf(best, d.gap)
		return best

	func step(dt: float) -> void:
		if members.is_empty():
			return
		var near := nearest()
		var notice := wild.sees_far(20.0) + wild.guest_speed * 1.2
		match mood:
			"easy":
				if near < notice:
					mood = "alert"
					timer = 0.0
					_calm = 0.0
					_snorts = 0
			"alert":
				timer += dt
				if timer > 1.3 and _snorts == 0:
					_snorts = 1
					members[0].cry("deer_snort", 0.0, 1.0, 9.0)
				if near < 8.0 + wild.guest_speed or (timer > 3.2 and near < notice - 3.5):
					flee(wild.guest)
				elif near > notice + 4.0 or timer > 14.0:
					_calm += dt
					if _calm > 4.0:
						mood = "easy"
			"running":
				if members.all(func(d: Deer) -> bool: return d.gone):
					mood = "gone"
					timer = members[0].rng.randf_range(60.0, 150.0)
			"gone":
				timer -= dt
				if timer <= 0.0:
					timer = 8.0
					var pick := members[0].rng.randi() % places.size()
					var at: Vector2 = places[pick][0]
					if Vector2(wild.eye.x, wild.eye.z).distance_to(at) > 46.0:
						settle(pick)

	func flee(_from: Vector3) -> void:
		if mood == "running" or mood == "gone":
			return
		mood = "running"
		var out: Array = places[place][2]
		for i in members.size():
			members[i].bolt(out, 0.06 + i * members[i].rng.randf_range(0.10, 0.24))


var herd: Herd
var home := Vector3.ZERO
var reach := 6.0
var gone := false
var _t := 0.0
var _start := -1.0
var _out: Array = []


func ready_to_go(manager: Wildlife, h: Herd, buck: bool, size: float) -> void:
	drawn = 85.0
	long = 0.9 * size
	hooves = true
	setup("deer", manager)
	model.scale = Vector3.ONE * size
	herd = h
	h.members.append(self)
	nimble = 3.2
	if not buck:
		(model.find_child("antlers", true, false) as Node3D).visible = false
	_t = rng.randf_range(0.5, 6.0)
	rest = "graze" if rng.randf() < 0.7 else "stand"


func bolt(out: Array, after: float) -> void:
	_out = out
	_start = after


func think(dt: float) -> void:
	if gone:
		return
	if _start >= 0.0:
		_start -= dt
		watch = Vector3.INF
		if _start < 0.0:
			_run()
		return
	if herd.mood == "running":
		return
	if herd.mood == "alert":
		if on_way():
			stop()
		rest = "stand"
		head_free = 1.0
		watch = wild.guest + Vector3(0, 1.5, 0)
		var off := absf(angle_difference(yaw, way_to(wild.guest)))
		if off > 1.1 and facing == INF:
			facing = yaw + angle_difference(yaw, way_to(wild.guest)) * 0.6
		return
	_t -= dt
	watch = Vector3.INF
	head_free = 0.0 if rest == "graze" else 1.0
	if on_way() or _t > 0.0:
		return
	var roll := rng.randf()
	if roll < 0.50:
		rest = "graze"
		_t = rng.randf_range(6.0, 16.0)
	elif roll < 0.74:
		rest = "stand"
		_t = rng.randf_range(2.0, 5.0)
	else:
		var to := map.near(home, reach, [WalkMap.SOFT], rng)
		if to != Vector3.INF and map.clear(position, to):
			go(to, "walk")
		rest = "graze"
		_t = rng.randf_range(3.0, 9.0)


func _run() -> void:
	var first: Vector2 = _out[0]
	var way := map.path(position, Vector3(first.x, 0, first.y), true, false)
	if way.is_empty():
		way = PackedVector3Array([position])
	for i in range(1, _out.size()):
		var p: Vector2 = _out[i]
		var q := p + Vector2(rng.randf_range(-5, 5), rng.randf_range(-5, 5))
		way.append(Vector3(q.x, ground(q.x, q.y), q.y))
	follow(way, "bound", rng.randf_range(7.2, 8.4))
	quick = 9.0
	nimble = 3.4


func arrived() -> void:
	if herd.mood == "running":
		gone = true
		visible = false


func startle(at: Vector3) -> void:
	if at.distance_to(position) < 90.0:
		herd.flee(at)
