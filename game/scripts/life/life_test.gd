class_name LifeTest
extends RefCounted
## `-- --world=town --life-selftest`: the people and the cars of the town.
##
## Every place and path is clear of the town's collision; the route is wide
## enough for a car all the way round, on tarmac; ten minutes of traffic without
## a touch or a jam; a car stops for the player and goes on; a walker waits; heads
## turn; a shot sends them down; at night most of them are at home.

const TICK := 1.0 / 30.0

static var ok := true


static func say(good: bool, what: String) -> void:
	ok = ok and good
	print("TEST life %s: %s" % ["PASS" if good else "FAIL", what])


static func run(world: Node3D) -> void:
	await world.get_tree().create_timer(2.0).timeout
	var main := world.get_tree().current_scene
	var folk := world.get_node("Townsfolk") as Townsfolk
	var traffic := world.get_node("StreetTraffic") as StreetTraffic
	var player := main.get("player") as CharacterBody3D
	player.global_position = Vector3(3.0, 0.5, -3.0)      # at home, out of the way
	main.get_node("LightingPresets").call("set_time", 13.0, false)
	folk._hours(true)
	traffic._clock(true)
	_places(folk)
	_route(traffic)
	_ten_minutes(folk, traffic)
	_player_in_the_road(traffic, player)
	_player_on_the_pavement(folk, player)
	await _faces(folk, player)
	await _shot(folk, player)
	await _night(folk, traffic, main)
	print("TEST life-selftest passed: ", ok)
	world.get_tree().quit(0 if ok else 1)


static func _hits(world: World3D, shape: Shape3D, at: Transform3D, mask: int, skip: Array[RID]) -> PackedStringArray:
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = shape
	q.transform = at
	q.collision_mask = mask
	q.exclude = skip
	var out := PackedStringArray()
	for h in world.direct_space_state.intersect_shape(q, 4):
		out.append(String(h["collider"].name))
	return out


static func _places(folk: Townsfolk) -> void:
	var shape := CapsuleShape3D.new()
	shape.radius = 0.30
	shape.height = 1.5
	for p in folk.people:
		var bad := {}
		var low := INF
		var high := -INF
		var spots := PackedVector3Array([p.position])
		for i in range(1, p._path.size()):
			var a := p._path[i - 1]
			var n := int(a.distance_to(p._path[i]) / 0.25)
			for k in n + 1:
				spots.append(a.lerp(p._path[i], float(k) / n))
		for s in spots:
			var y := folk.ground(s.x, s.z)
			low = minf(low, y)
			high = maxf(high, y)
			for n in _hits(folk.get_world_3d(), shape, Transform3D(Basis.IDENTITY, Vector3(s.x, y + 0.98, s.z)), 1 | 4, []):
				bad[n] = "%.1f, %.1f" % [s.x, s.z]
		say(bad.is_empty() and high - low < 0.25 and high < 0.1, "%s has room at %d places, ground %.2f to %.2f %s" % [p.name, spots.size(), low, high, bad if bad else ""])


static func _route(traffic: StreetTraffic) -> void:
	var cars: Array[RID] = []
	for c: StreetCar in traffic.get_tree().get_nodes_in_group("street_cars"):
		cars.append(c.get_rid())
	var space := traffic.get_world_3d().direct_space_state
	for data in [["sedan", 0], ["pickup", 2]]:
		var car: StreetCar = traffic.drives[data[1]].car
		var shape := BoxShape3D.new()
		shape.size = Vector3(car.half * 2.0 + 0.3, 1.1, car.front + car.back + 0.2)
		var bad := {}
		var off := {}
		for r in traffic.routes:
			for i in range(0, r.at.size(), 2):
				var turn := Basis(Vector3.UP, r.heading[i])
				var middle := r.at[i] + turn * Vector3(0, 0.95, (car.front - car.back) / 2.0)
				for n in _hits(traffic.get_world_3d(), shape, Transform3D(turn, middle), 1, cars):
					if not bad.has(n):
						bad[n] = "%.1f, %.1f" % [r.at[i].x, r.at[i].z]
				for w in [Vector3(0.8, 0, 0), Vector3(-0.8, 0, 0), Vector3(0.8, 0, car.wheelbase), Vector3(-0.8, 0, car.wheelbase)]:
					var at: Vector3 = r.at[i] + turn * w
					var q := PhysicsRayQueryParameters3D.create(at + Vector3(0, 1.2, 0), at - Vector3(0, 1.0, 0), 1)
					q.exclude = cars
					var h := space.intersect_ray(q)
					if h.is_empty() or absf(h["position"].y - r.at[i].y) > 0.07:
						off["%.0f, %.0f" % [at.x, at.z]] = "%.2f" % (h["position"].y if h else -99.0)
		say(bad.is_empty(), "the %s gets round %s" % [data[0], bad if bad else ""])
		say(off.is_empty(), "the %s keeps its wheels on the road %s" % [data[0], off if off else ""])
	var tight := 0.0
	for r in traffic.routes:
		for k in r.lock:
			tight = maxf(tight, absf(k))
	say(tight < 0.26, "the tightest bend has a radius of %.1f m" % (1.0 / tight))


## The car's outline on the ground.
static func _outline(car: StreetCar) -> PackedVector2Array:
	var out := PackedVector2Array()
	for c in [[-1, -1], [1, -1], [1, 1], [-1, 1]]:
		var p := car.global_transform * Vector3(c[0] * car.half, 0, car.front if c[1] > 0 else -car.back)
		out.append(Vector2(p.x, p.z))
	return out


static func _ten_minutes(folk: Townsfolk, traffic: StreetTraffic) -> void:
	var touching := {}
	var still := {}
	var longest := {}
	var least := INF
	var walked := {}
	for p in folk.people:
		walked[p] = 0.0
	var solids: Array = traffic.drives.map(func(d): return d.car) + traffic.parked
	for i in int(600.0 / TICK):
		for d in traffic.drives:
			if not d.resting:
				traffic.drive(d, TICK)
				still[d] = 0.0 if d.v > 0.05 else still.get(d, 0.0) + TICK
				longest[d] = maxf(longest.get(d, 0.0), still[d])
		if i % 5 == 0:
			for a in traffic.drives.size():
				for b in range(a + 1, solids.size()):
					var gap: float = solids[a].global_position.distance_to(solids[b].global_position)
					if gap < 9.0 and Geometry2D.intersect_polygons(_outline(solids[a]), _outline(solids[b])):
						touching["%s and %s at %.0f, %.0f" % [solids[a].name, solids[b].name, solids[a].position.x, solids[a].position.z]] = i * TICK
		if i < int(120.0 / TICK):
			for p in folk.people:
				var was := p.position
				p._physics_process(TICK)
				walked[p] += was.distance_to(p.position)
	say(touching.is_empty(), "ten minutes without a touch %s" % [touching if touching else ""])
	say(traffic.laps >= 9, "%d times round between %d cars" % [traffic.laps, traffic.drives.size()])
	var worst: float = longest.values().max()
	say(worst < 45.0, "nobody stood longer than %.0f s" % worst)
	for p in folk.people:
		if p._path.size() > 1:
			var off := INF
			for k in range(1, p._path.size()):
				off = minf(off, Geometry3D.get_closest_point_to_segment(p.position, p._path[k - 1], p._path[k]).distance_to(p.position))
			say(walked[p] > 60.0 and off < 0.8, "%s walked %.0f m in two minutes, %.2f m off the line" % [p.name, walked[p], off])
		else:
			say(walked[p] < 0.5, "%s kept their place (%.2f m)" % [p.name, walked[p]])


static func _player_in_the_road(traffic: StreetTraffic, player: CharacterBody3D) -> void:
	var d := traffic.drives[0]
	d.leg = 0
	d.v = StreetTraffic.CRUISE
	d.s = traffic._where(traffic.routes[0], Vector2(-75.4, 0.0), 180.0) + 6.0
	for o in traffic.drives:
		if o != d:
			o.leg = 0
			o.s = 20.0 + 12.0 * traffic.drives.find(o)
			traffic._set_down(o)
	traffic._set_down(d)
	var ahead := traffic.routes[0].point(d.s + 22.0)
	player.global_position = ahead + Vector3(0, 0.9, 0)
	for i in int(12.0 / TICK):
		traffic.drive(d, TICK)
	var nose := d.car.global_transform * Vector3(0, 0, d.car.front)
	var gap := Vector2(nose.x - ahead.x, nose.z - ahead.z).length()
	say(d.v == 0.0 and gap > 0.4 and gap < 3.0, "a car stops %.1f m short of the player" % gap)
	say(d.next_honk > 3.0, "and honks after a while")
	player.global_position = Vector3(3.0, 0.5, -3.0)
	for i in int(4.0 / TICK):
		traffic.drive(d, TICK)
	say(d.v > 3.0, "and drives on when the way is clear (%.1f m/s at %.0f, %.0f; %s)" % [d.v, d.car.position.x, d.car.position.z, d.blocker])
	# someone who steps out right in front of it
	player.global_position = traffic.routes[0].point(d.s + d.car.front + 5.5) + Vector3(0, 0.9, 0)
	var least := INF
	for i in int(4.0 / TICK):
		traffic.drive(d, TICK)
		nose = d.car.global_transform * Vector3(0, 0, d.car.front)
		least = minf(least, Vector2(nose.x - player.global_position.x, nose.z - player.global_position.z).length())
	say(least > 0.35, "even when they step out 5.5 m ahead (%.1f m left)" % least)
	player.global_position = Vector3(3.0, 0.5, -3.0)


static func _player_on_the_pavement(folk: Townsfolk, player: CharacterBody3D) -> void:
	var p: Townsperson = folk.get_node("walter")
	p.state = "walk"
	var way := (p._path[p._next] - p.position)
	if way.length() < 6.0:
		p._turn_back()
		way = p._path[p._next] - p.position
	player.global_position = p.position + way.normalized() * 4.0 + Vector3(0, 0.9, 0)
	var least := INF
	var waited := false
	for i in int(6.0 / TICK):
		p._physics_process(TICK)
		waited = waited or p.state == "wait"
		least = minf(least, Vector2(p.position.x - player.position.x, p.position.z - player.position.z).length())
	say(waited and least > 0.75, "a walker stops for the player (%.2f m)" % least)
	var way_was := p._step
	for i in int(5.0 / TICK):
		p._physics_process(TICK)
	say(p._step == -way_was and p.state == "walk", "and turns back when they stay in the way (%.1f m off now)" % p.position.distance_to(player.global_position))
	player.global_position = Vector3(3.0, 0.5, -3.0)


static func _facing(p: Townsperson) -> Vector3:
	var i: int = p._bones["Head"]
	return (p.skeleton.global_basis * (p.skeleton.get_bone_global_pose(i).basis * (p._ahead["Head"] as Vector3))).normalized()


static func _faces(folk: Townsfolk, player: CharacterBody3D) -> void:
	var p: Townsperson = folk.get_node("danny")
	var side := p.global_basis * Vector3(0.9, 0, 0.9).normalized()
	player.set_physics_process(false)
	var worst := 0.0
	for turn: float in [1.0, -1.0]:
		player.global_position = p.global_position + (side if turn > 0 else p.global_basis * Vector3(-0.64, 0, 0.64)) * 1.9 + Vector3(0, 0.05, 0)
		var until := Time.get_ticks_msec() + 2500
		while Time.get_ticks_msec() < until:
			await p.get_tree().process_frame
			p._timer = 5.0
		var to := (player.global_position - p.global_position)
		var f := _facing(p)
		var gap := absf(rad_to_deg(angle_difference(atan2(f.x, f.z), atan2(to.x, to.z))))
		worst = maxf(worst, gap)
		say(gap < 24.0, "%s looks at the player (%.0f degrees off; %s, clip %s, weight %.2f, yaw %.2f)" % [p.name, gap, p.state, p._clip, p._look, p._look_yaw])
	# solid to the player, not to the camera arm or a bullet
	var from := Transform3D(player.global_basis, p.global_position + p.global_basis * Vector3(0, 0.1, 1.5))
	say(player.test_move(from, p.global_position - from.origin + Vector3(0, 0.1, 0)), "the player cannot walk through %s" % p.name)
	var ray := PhysicsRayQueryParameters3D.create(from.origin + Vector3(0, 1.2, 0), p.global_position + Vector3(0, 1.3, 0), 1 | 4)
	say(p.get_world_3d().direct_space_state.intersect_ray(ray).is_empty(), "the camera and shots pass")
	player.set_physics_process(true)
	player.global_position = Vector3(3.0, 0.5, -3.0)


static func _shot(folk: Townsfolk, player: CharacterBody3D) -> void:
	var at := Vector3(-3.0, 0.0, 14.0)
	for p in folk.people:
		if p.visible:
			p.scare(at)
	await folk.get_tree().create_timer(2.5).timeout
	var down := 0
	var off := 0
	for p in folk.people:
		if p.visible and p.state == "duck" and p.player.current_animation == "duck":
			down += 1
		elif p.visible and p.state == "run" and p._speed > 2.0:
			off += 1
	say(down >= 4 and off >= 2, "at a shot %d get down and %d run" % [down, off])
	await folk.get_tree().create_timer(14.0).timeout
	var calm := folk.people.filter(func(p): return p.state in ["duck", "run"]).size()
	say(calm == 0, "and it passes")


static func _night(folk: Townsfolk, traffic: StreetTraffic, main: Node) -> void:
	main.get_node("LightingPresets").call("set_time", 2.0, false)
	folk._hours(true)
	traffic._clock(true)
	await folk.get_tree().process_frame
	var out := folk.people.filter(func(p): return p.visible).size()
	var cars := traffic.drives.filter(func(d): return not d.resting).size()
	say(out >= 2 and out < folk.people.size() and cars == 2 and traffic.drives[0].car.lamps_on, "at two in the morning %d people and %d cars with their lamps on" % [out, cars])
