class_name WildlifeTest
extends RefCounted
## `-- --world=town --wildlife-selftest`: the animals of the town.
##
## The walk map still agrees with the town's collision; nobody stands in a wall
## or walks through one in some minutes of their day; deer run and are gone;
## the dog comes along when it has been patted; a cat purrs; pigeons go up and
## come down; a squirrel climbs; owls are out by night and pigeons on the roofs;
## the horn gets a rabbit out of the road, and the traffic comes round with all of
## them about.

const TICK := 1.0 / 30.0

static var ok := true
static var _shrunk := 0.0


static func say(good: bool, what: String) -> void:
	ok = ok and good
	print("TEST wildlife %s: %s" % ["PASS" if good else "FAIL", what])


static func run(world: Node3D) -> void:
	await world.get_tree().create_timer(2.0).timeout
	var main := world.get_tree().current_scene
	var w := world.get_node("Wildlife") as Wildlife
	var player := main.get("player") as CharacterBody3D
	player.set_physics_process(false)
	w.process_mode = Node.PROCESS_MODE_DISABLED             # _live() moves them
	player.global_position = Vector3(3.0, 0.5, -3.0)
	_same_ground(w)
	_everyone_here(w)
	_a_while(w, 13.0, 45.0)
	_pigeons(w, player)
	_squirrel(w, player)
	_cat(w, player)
	_dog(w, player)
	_deer(w, player)
	_night(w, main)
	_rabbit_in_the_road(w)
	_traffic(w, player)
	say(_shrunk < 0.01, "their bones keep their size (off by %.4f at most)" % _shrunk)
	print("TEST wildlife-selftest passed: ", ok)
	world.get_tree().quit(0 if ok else 1)


## The map was baked from this very town: a few thousand places, looked at again.
static func _same_ground(w: Wildlife) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var space := w.get_world_3d().direct_space_state
	var ray := PhysicsRayQueryParameters3D.new()
	ray.collision_mask = 1
	var seen := 0
	var off := 0
	var worst := ""
	while seen < 4000:
		var i := rng.randi() % WalkMap.WIDE
		var j := rng.randi() % WalkMap.DEEP
		var x := WalkMap.X0 + (i + 0.5) * WalkMap.STEP
		var z := WalkMap.Z0 + (j + 0.5) * WalkMap.STEP
		if not w.map.open(x, z):
			continue
		seen += 1
		var y := w.map.height(x, z)
		ray.from = Vector3(x, y + 0.7, z)
		ray.to = Vector3(x, y - 1.0, z)
		var hit := space.intersect_ray(ray)
		if hit.is_empty() or absf((hit["position"] as Vector3).y - y) > 0.12:
			off += 1
			worst = "%.1f, %.1f (%.2f for %.2f)" % [x, z, (hit["position"] as Vector3).y if hit else NAN, y]
	say(off < seen * 0.012, "the walk map lies on the ground at %d of %d places%s" % [seen - off, seen, ", last not at " + worst if off else ""])
	var way := w.map.path(Vector3(1.8, 0, 4.0), Vector3(-60.0, 0, -35.0))
	var long := 0.0
	for k in range(1, way.size()):
		long += way[k].distance_to(way[k - 1])
	say(way.size() > 2 and long > 70.0 and long < 160.0, "a way from number 14 to the allotments: %.0f m in %d pieces" % [long, way.size()])


static func _everyone_here(w: Wildlife) -> void:
	var count := {}
	for a in w.animals:
		count[a.kind] = int(count.get(a.kind, 0)) + 1
	say(count.get("deer", 0) == 4 and count.get("rabbit", 0) >= 6 and count.get("squirrel", 0) >= 4 and count.get("cat", 0) == 3 and count.get("dog", 0) == 1
		and count.get("screech_owl", 0) == 1 and count.get("barn_owl", 0) == 1, "out there: %s" % count)
	var kinds := {}
	for f in w.birds.flocks:
		kinds[f.kind] = int(kinds.get(f.kind, 0)) + f.birds.size()
	say(kinds.get("pigeon", 0) == 23 and kinds.get("sparrow", 0) >= 20 and kinds.get("crow", 0) >= 20, "birds: %s" % kinds)


static func _set_time(w: Wildlife, hours: float) -> void:
	var presets := w.main.get_node("LightingPresets")
	presets.call("set_time", hours, false)


## Let them live and look after every frame where they are.
static func _a_while(w: Wildlife, hours: float, seconds: float) -> void:
	_set_time(w, hours)
	var bad := {}
	var moved := {}
	var from := {}
	for a in w.animals:
		from[a] = a.position
	var t := 0.0
	while t < seconds:
		_live(w, TICK * 0.5)
		t += TICK
		for a in w.animals:
			if not a.visible or a.held or (a is Deer and (a as Deer).herd.mood == "running"):
				continue
			moved[a] = maxf(float(moved.get(a, 0.0)), a.position.distance_to(from[a]))
			var p := a.position
			if w.map.kind(p.x, p.z) == WalkMap.BLOCKED and w.map.kind(p.x + 0.15, p.z) == WalkMap.BLOCKED and w.map.kind(p.x - 0.15, p.z) == WalkMap.BLOCKED \
					and w.map.kind(p.x, p.z + 0.15) == WalkMap.BLOCKED and w.map.kind(p.x, p.z - 0.15) == WalkMap.BLOCKED:
				bad[a.name] = "%.1f, %.1f" % [p.x, p.z]
			if absf(p.y - w.map.height(p.x, p.z)) > 0.35:
				bad[a.name + " off the ground"] = "%.2f for %.2f" % [p.y, w.map.height(p.x, p.z)]
	say(bad.is_empty(), "%.0f seconds of their day, nobody in a wall or in the air %s" % [seconds, bad if bad else ""])
	var walked := moved.values().filter(func(m: float) -> bool: return m > 0.4).size()
	say(walked >= 5, "%d of them went somewhere" % walked)


## One that dreams in front of a car: the horn wakes it.
static func _rabbit_in_the_road(w: Wildlife) -> void:
	var rabbit := w.animals.filter(func(a: Animal) -> bool: return a is Rabbit)[0] as Rabbit
	var d := w.traffic.drives[0]
	for o in w.traffic.drives:
		o.leg = 0
		o.v = 0.0
		o.s = 20.0 + 14.0 * w.traffic.drives.find(o)
		w.traffic._set_down(o)
	d.s = w.traffic._where(w.traffic.routes[0], Vector2(-75.4, 0.0), 180.0) + 6.0
	d.v = StreetTraffic.CRUISE
	d.resting = false
	w.traffic._set_down(d)
	var home := rabbit.position
	var ahead := w.traffic.routes[0].point(d.s + 22.0)
	rabbit.stop()
	rabbit.put(w.map.on_ground(ahead.x, ahead.z), 0.0)
	rabbit.visible = true
	var t := 0.0
	while t < 12.0 and not rabbit.on_way():
		w.traffic.drive(d, TICK)
		t += TICK
	say(d.v == 0.0 and rabbit.on_way(), "a car stops for a rabbit, and after %.0f s its horn gets it going" % t)
	for i in int(5.0 / TICK):
		rabbit._process(TICK)
		w.traffic.drive(d, TICK)
	say(d.v > 3.0, "then drives on (%.1f m/s, the rabbit %.0f m away)" % [d.v, rabbit.position.distance_to(ahead)])
	rabbit.stop()
	rabbit.put(home)


## Three minutes of cars with the animals about, seen from the front door of number 14.
static func _traffic(w: Wildlife, player: CharacterBody3D) -> void:
	_set_time(w, 11.0)
	player.global_position = Vector3(1.8, 0.05, -0.95)
	w.traffic._clock(true)
	var laps := w.traffic.laps
	var still := {}
	var worst := 0.0
	var why := ""
	for i in int(180.0 / TICK):
		w._process(TICK)
		for a in w.animals:
			a._process(TICK)
		for d in w.traffic.drives:
			if not d.resting:
				w.traffic.drive(d, TICK)
				still[d] = 0.0 if d.v > 0.05 else float(still.get(d, 0.0)) + TICK
				if still[d] > worst:
					worst = still[d]
					why = "%s at %.0f, %.0f, for a %s" % [d.car.kind, d.car.position.x, d.car.position.z, d.blocker]
	say(w.traffic.laps - laps >= 5 and worst < 45.0, "in three minutes the cars came round %d times; the longest stop took %.0f s (%s)" % [w.traffic.laps - laps, worst, why])


## Let the animals live for so long, or until `done`; returns how long it took. The
## test moves them itself, so this takes a small part of the time it stands for.
static func _live(w: Wildlife, seconds: float, done := Callable()) -> float:
	var t := 0.0
	while t < seconds and not (done.is_valid() and done.call()):
		w._process(TICK)
		for a in w.animals:
			a._process(TICK)
		w.birds._process(TICK)
		t += TICK
		for a in w.animals:
			for i in a.skeleton.get_bone_count():
				var by := a.skeleton.get_bone_pose_scale(i)
				_shrunk = maxf(_shrunk, (by - Vector3.ONE).length())
	return t


static func _pigeons(w: Wildlife, player: CharacterBody3D) -> void:
	var f: Birds.Flock = w.birds.flocks[0]
	player.global_position = f.home + Vector3(9.0, 0.1, 0)
	_live(w, 1.5)
	var still := not f.up
	player.global_position = f.home + Vector3(0.4, 0.1, 0.4)
	var t: float = _live(w, 3.0, func() -> bool: return f.up)
	say(still and f.up, "pigeons leave a man nine metres off alone and go up %.1f s after he walks in" % t)
	_live(w, 3.0)
	var high := 0.0
	for b in f.birds:
		high = maxf(high, b.at.y)
	player.global_position = Vector3(3.0, 0.5, -3.0)
	t = _live(w, 60.0, func() -> bool: return not f.up)
	var low := f.birds.all(func(b: Birds.Bird) -> bool: return absf(b.at.y - w.map.height(b.at.x, b.at.z)) < 0.1)
	say(high > 4.0 and not f.up and low, "%.0f m up in three seconds, all %d down again after %.0f more" % [high, f.birds.size(), t])


static func _squirrel(w: Wildlife, player: CharacterBody3D) -> void:
	var s: Squirrel = null
	for a in w.animals:
		if a is Squirrel and (s == null or a.position.z > 0.0):
			s = a
	s._come_down()
	player.global_position = s.position + Vector3(2.0, 0.1, 2.0)
	var most := [0.0]
	var t: float = _live(w, 14.0, func() -> bool:
		most[0] = maxf(most[0], s.position.y)
		return s._mood == "high")
	say(s._mood == "high" and most[0] > 3.5, "a squirrel is %.1f m up its tree after %.1f s" % [most[0], t])
	player.global_position = Vector3(3.0, 0.5, -3.0)


static func _cat(w: Wildlife, player: CharacterBody3D) -> void:
	var c: Cat = null
	for a in w.animals:
		if a is Cat and c == null:
			c = a
	c._sit_down(0)
	player.global_position = c.position + Vector3(0.2, 0.0, 1.1)
	_live(w, 0.6)
	var hint := c.use_hint()
	c.use(player)
	_live(w, 1.2)
	say(hint == "stroke the cat" and c._purr != null and c._purr.playing and c._mood == "rest", "the black cat lets itself be stroked and purrs")
	player.global_position = Vector3(3.0, 0.5, -3.0)


static func _dog(w: Wildlife, player: CharacterBody3D) -> void:
	var d := w.dog
	d.put(w.map.on_ground(0.0, 11.8), 0.0)
	d._mood = "idle"
	d._t = 9.0
	d.rest = "stand"
	d._barked = 99.0
	player.global_position = Vector3(0.6, -0.3, 10.7)
	_live(w, 1.0)
	var hint := d.use_hint()
	d.use(player)
	# off down the street at a walk, then a run
	var worst := [0.0]
	var step := func(speed: float, seconds: float) -> void:
		var t := 0.0
		while t < seconds:
			t += TICK
			player.global_position.x -= speed * TICK
			_live(w, TICK * 0.5)
			if t > 3.0:
				worst[0] = maxf(worst[0], d.gap)
	step.call(1.6, 9.0)
	step.call(4.6, 5.0)
	_live(w, 6.0, func() -> bool: return d.gap < 2.6 and d.speed < 0.1)
	say(hint == "pat the dog" and worst[0] < 12.0 and d.gap < 3.2, "the dog comes along for 37 m, never more than %.1f m behind, and stops %.1f m away" % [worst[0], d.gap])
	d._friend = 0.0
	player.global_position = Vector3(3.0, 0.5, -3.0)


static func _deer(w: Wildlife, player: CharacterBody3D) -> void:
	w.herd.settle(0)
	var from := w.herd.members[0].position
	player.global_position = from + Vector3(6.0, 0.1, 5.0)
	var over := [0.0]
	var t: float = _live(w, 40.0, func() -> bool:
		for d in w.herd.members:
			if d.visible and d._leap >= 0.0:
				over[0] = maxf(over[0], d.position.y - d.ground(d.position.x, d.position.z))
		return w.herd.mood == "gone")
	var out := w.herd.members.all(func(d: Deer) -> bool: return d.position.distance_to(from) > 60.0 and not d.visible)
	say(w.herd.mood == "gone" and out and over[0] > 0.7, "four deer over the fence (%.1f m) and away in %.0f s" % [over[0], t])
	player.global_position = Vector3(3.0, 0.5, -3.0)


static func _night(w: Wildlife, _main: Node) -> void:
	var owls := w.animals.filter(func(a: Animal) -> bool: return a is Owl)
	var by_day := owls.any(func(a: Animal) -> bool: return a.visible)
	_set_time(w, 23.0)
	_live(w, 3.0)
	var by_night := owls.all(func(a: Animal) -> bool: return a.visible)
	say(not by_day and by_night, "%d owls, out at night only" % owls.size())
	var f: Birds.Flock = w.birds.flocks[0]
	var up := f.birds.all(func(b: Birds.Bird) -> bool: return b.at.y > 2.5)
	say(f.asleep and up, "the pigeons sleep on the roofs, %.1f m up" % f.birds[0].at.y)
	w.frighten(Vector3(0, 0, 10))
	_live(w, 0.5)
	say(w.birds.flocks.any(func(g: Birds.Flock) -> bool: return g.wires and g.up), "a shot puts the crows up off the wires")
	_live(w, 2.0)
