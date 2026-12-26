class_name LifeTest
extends RefCounted
## `-- --world=town --life-selftest`: the people and the cars of the town.
##
## Every place in everybody's day has room, every way between them can be
## walked, every seat is a seat; the route is wide enough for a car all the way
## round, on tarmac; ten minutes of traffic without a touch or a jam; a car
## stops for the player and goes on; two minutes in the life of twenty-three
## people; a walker steps round the player; heads turn; somebody sits down and
## gets up; they talk, and what the player finds out changes what they say and
## do; a shot sends them down or off, a gun held up to them puts their hands up;
## in the rain they have umbrellas or a roof; in the cold they have caps,
## scarves and gloves on; the hours change who is out.

const TICK := 1.0 / 30.0
const HOME := Vector3(3.0, 0.5, -3.0)     # inside number 14, out of the way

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
	player.global_position = HOME
	if Climate.current:
		Climate.current.set_auto(false, false)
		Climate.current.choose("normal", true, false)
		Climate.current.settle()
	main.get_node("LightingPresets").call("set_time", 13.0, false)
	folk._hours(true)
	traffic._clock(true)
	if not "--trace" in OS.get_cmdline_user_args():
		_places(folk)
		_off_the_road(folk, traffic)
		_ways(folk)
		_route(traffic)
		_ten_minutes(traffic)
		_one_at_a_time(traffic)
		for d in traffic.drives:
			d.v = 0.0                             # (they stand still while people are watched: nobody waits for them)
		_two_minutes(folk)
		_player_in_the_road(traffic, player)
		_round_a_car(folk, traffic)
	_player_on_the_pavement(folk, player)
	await _faces(folk, player)
	_seat(folk)
	await _words(folk, player)
	await _shot(folk, player)
	await _hours(folk, traffic, main)
	await _rain(folk)
	_cold(folk)
	await _horn(folk)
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


## Every stop of every day.
static func _all_stops(p: Townsperson) -> Array:
	var out := []
	for day: String in ["day", "toby"]:
		for part: Array in p.spec.get(day, []):
			for i in (part[1] as Array).size():
				out.append([part[1][i], part[1][(i + 1) % (part[1] as Array).size()], part[0]])
	return out


static func _places(folk: Townsfolk) -> void:
	var shape := CapsuleShape3D.new()
	shape.radius = 0.28
	shape.height = 1.5
	var space := folk.get_world_3d()
	var cars: Array[RID] = []
	for c: StreetCar in folk.get_tree().get_nodes_in_group("street_cars"):
		cars.append(c.get_rid())
	var spots := 0
	var seats := 0
	for p in folk.people:
		var bad := {}
		for s in _all_stops(p):
			var stop: Dictionary = s[0]
			var front := folk_front(p, stop)
			var y := folk.ground(front.x, front.z)
			shape.radius = 0.12 if stop.has("sit") else 0.28          # calves touch a bench before one sits down
			for n in _hits(space, shape, Transform3D(Basis.IDENTITY, Vector3(front.x, y + 1.0, front.z)), 1 | 4, []):
				bad[n] = "%.1f, %.1f" % [front.x, front.z]
			if y > 0.12 or y < -0.60:
				bad["ground"] = "%.2f at %.1f, %.1f" % [y, front.x, front.z]
			spots += 1
			if stop.has("sit") and stop.get("hold", "") != "fire":         # (that one is a crate, without collision)
				var at: Vector2 = stop["at"]
				var q := PhysicsRayQueryParameters3D.create(Vector3(at.x, y + 0.9, at.y), Vector3(at.x, y, at.y), 1 | 4)
				var hit := space.direct_space_state.intersect_ray(q)
				var high: float = (hit["position"].y - y) if hit else 0.0
				if absf(high - float(stop["sit"])) > 0.05:
					bad["seat"] = "%.2f m high at %.1f, %.1f" % [high, at.x, at.y]
				seats += 1
		say(bad.is_empty(), "%s has room everywhere %s" % [p.who, bad if bad else ""])
	print("TEST life: %d places, %d seats" % [spots, seats])


## Nobody stands, and nothing lives, where a car has to pass.
static func _off_the_road(folk: Townsfolk, traffic: StreetTraffic) -> void:
	var bad := {}
	for p in folk.people:
		for s in _all_stops(p):
			var stop: Dictionary = s[0]
			if not stop.has("pass") and _from_the_way(traffic, stop["at"]) < 1.45:
				bad[p.who] = stop["at"]
	for at: Vector2 in Wildlife.RABBITS:
		if _from_the_way(traffic, at) < 1.45:
			bad["a rabbit"] = at
	say(bad.is_empty(), "no place of anybody's is on the way of the cars %s" % [bad if bad else ""])


static func _from_the_way(traffic: StreetTraffic, at: Vector2) -> float:
	var least := INF
	for r in traffic.routes:
		for p in r.at:
			least = minf(least, at.distance_to(Vector2(p.x, p.z)))
	return least


static func folk_front(p: Townsperson, stop: Dictionary) -> Vector3:
	return p._front(stop)


static func _ways(folk: Townsfolk) -> void:
	var shape := CapsuleShape3D.new()
	shape.radius = 0.20
	shape.height = 1.3
	var space := folk.get_world_3d()
	var skip: Array[RID] = []
	for c: StreetCar in folk.get_tree().get_nodes_in_group("street_cars"):
		skip.append(c.get_rid())
	var metres := 0.0
	var ways := 0
	var spent := 0
	var worst := 0
	for p in folk.people:
		var bad := {}
		var legs := []
		for s in _all_stops(p):
			legs.append([folk_front(p, s[0]), folk_front(p, s[1])])
		var door: Vector2 = p.spec.get("home", TownCast.OUT_WEST)
		legs.append([Vector3(door.x, 0, door.y), folk_front(p, _all_stops(p)[0][0])])
		for leg: Array in legs:
			if leg[0].distance_to(leg[1]) < 0.3:
				continue
			var t0 := Time.get_ticks_usec()
			var way := folk.map.path(leg[0], leg[1])
			spent += Time.get_ticks_usec() - t0
			worst = maxi(worst, Time.get_ticks_usec() - t0)
			ways += 1
			if way.size() < 2 or Vector2(way[-1].x - leg[1].x, way[-1].z - leg[1].z).length() > 0.3:
				bad["no way"] = "%.0f, %.0f to %.0f, %.0f" % [leg[0].x, leg[0].z, leg[1].x, leg[1].z]
				continue
			for i in range(1, way.size()):
				var n := ceili(way[i - 1].distance_to(way[i]) / 0.5)
				metres += way[i - 1].distance_to(way[i])
				for k in n:
					var at := way[i - 1].lerp(way[i], float(k) / n)
					var y := folk.level(at.x, at.z)
					for hit in _hits(space, shape, Transform3D(Basis.IDENTITY, Vector3(at.x, y + 1.05, at.z)), 1 | 4, skip):
						bad[hit] = "%.1f, %.1f" % [at.x, at.z]
		say(bad.is_empty(), "%s can walk it all %s" % [p.who, bad if bad else ""])
	print("TEST life: %d ways, %.0f m, found in %.1f ms each (%.1f at most)" % [ways, metres, spent / 1000.0 / ways, worst / 1000.0])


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


static func _ten_minutes(traffic: StreetTraffic) -> void:
	var touching := {}
	var still := {}
	var longest := {}
	var where := {}
	var solids: Array = traffic.drives.map(func(d): return d.car) + traffic.parked + [traffic.mine]
	for i in int(600.0 / TICK):
		for d in traffic.drives:
			if not d.resting:
				traffic.drive(d, TICK)
				still[d] = 0.0 if d.v > 0.05 else still.get(d, 0.0) + TICK
				if still[d] > longest.get(d, 0.0):
					longest[d] = still[d]
					where[d] = "%s at %.0f, %.0f, for a %s" % [d.car.name, d.car.position.x, d.car.position.z, d.blocker]
		if i % 5 == 0:
			for a in traffic.drives.size():
				for b in range(a + 1, solids.size()):
					var gap: float = solids[a].global_position.distance_to(solids[b].global_position)
					if gap < 9.0 and Geometry2D.intersect_polygons(_outline(solids[a]), _outline(solids[b])):
						touching["%s and %s at %.0f, %.0f" % [solids[a].name, solids[b].name, solids[a].position.x, solids[a].position.z]] = i * TICK
	say(touching.is_empty(), "ten minutes without a touch %s" % [touching if touching else ""])
	say(traffic.laps >= 9, "%d times round between %d cars" % [traffic.laps, traffic.drives.size()])
	var worst: float = longest.values().max()
	say(worst < 45.0, "nobody stood longer than %.0f s (%s)" % [worst, "; ".join(where.values())])


## One comes from the sign, one from Mill Road: only one of them drives into the narrow stretch, however close it is.
static func _one_at_a_time(traffic: StreetTraffic) -> void:
	var r := traffic.routes[0]
	var a := traffic.drives[0]
	var b := traffic.drives[1]
	var met := PackedStringArray()
	var late := PackedStringArray()
	for n in 16:
		var ahead := n * 0.25
		for o in traffic.drives:
			o.leg = 0
			o.v = 0.0
			o.s = float(traffic.zones["west"][2]) + 60.0
			o.halted = false
		a.s = traffic.stop_sign - 0.2
		a.looked = 0.8
		b.s = 22.0
		while ahead > 0.0 and b.s > 1.0:               # back to where it was that many seconds before
			ahead -= StreetTraffic.STEP / maxf(r.pace[int(b.s / StreetTraffic.STEP)], 1.0)
			b.s -= StreetTraffic.STEP
		b.v = r.pace[int(b.s / StreetTraffic.STEP)]
		for o in traffic.drives:
			traffic._set_down(o)
		var both := false
		var a_through := false
		var b_through := false
		var t := 0.0
		while t < 45.0 and not (a_through and b_through):
			traffic.drive(a, TICK)
			traffic.drive(b, TICK)
			t += TICK
			both = both or (traffic._in_zone(a, "east") and traffic._in_zone(b, "west"))
			a_through = a_through or a.s >= float(traffic.zones["east"][2])
			b_through = b_through or b.s >= float(traffic.zones["west"][2])
		if both:
			met.append("%.2f s" % (n * 0.25))
		if t >= 45.0:
			late.append("%.2f s" % (n * 0.25))
	say(met.is_empty() and late.is_empty(), "past the car left on Ashgrove one at a time %s%s" % [
			"(together, from %s)" % ", ".join(met) if met else "", " (stuck, from %s)" % ", ".join(late) if late else ""])


## One tick in somebody's life, body and all.
static func live(p: Townsperson, dt := TICK) -> void:
	p.step(dt)
	p.body.advance(dt, 60.0)


static func _two_minutes(folk: Townsfolk) -> void:
	var walked := {}
	var bump := {}
	var jump := {}
	var visits := {}
	for i in int(150.0 / TICK):
		for p in folk.people:
			if not p.visible:
				continue
			var was := p.position
			live(p)
			var d := was.distance_to(p.position)
			walked[p] = walked.get(p, 0.0) + d
			if d > 0.16:
				jump[p.who] = "%.2f m at %.1f, %.1f (%s)" % [d, p.position.x, p.position.z, p.state]
			if not visits.has(p):
				visits[p] = {}
			visits[p][p._which] = true
		if i % 6 == 0:
			for a in folk.people.size():
				for b in range(a + 1, folk.people.size()):
					var x := folk.people[a]
					var y := folk.people[b]
					if x.visible and y.visible and x.position.distance_to(y.position) < 0.42:
						bump["%s and %s" % [x.who, y.who]] = "%.2f m" % x.position.distance_to(y.position)
	say(jump.is_empty(), "nobody jumps %s" % [jump if jump else ""])
	say(bump.is_empty(), "nobody walks through anybody %s" % [bump if bump else ""])
	var idle := []
	var about := 0
	for p in folk.people:
		if not p.visible:
			continue
		about += 1
		if p.stops.size() > 1 and visits[p].size() < 2 and walked[p] < 3.0:
			idle.append(p.who)
	say(about >= 15, "%d people about at one o'clock" % about)
	say(idle.size() <= 4, "in two and a half minutes they get on with their day; still at the same thing: %s" % [idle])
	var most: float = walked.values().max()
	say(most > 60.0, "the farthest walk was %.0f m, by %s" % [most, walked.find_key(most).who])
	for p in folk.people:
		if p.visible and p.stops.size() == 1 and walked[p] > 0.6:
			say(false, "%s should have kept their place, not walked %.1f m" % [p.who, walked[p]])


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
	player.global_position = HOME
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
	player.global_position = HOME


## A car stands across somebody's way: they go round it. And far off, where nobody is drawn, they go on with their day.
static func _round_a_car(folk: Townsfolk, traffic: StreetTraffic) -> void:
	for o in traffic.drives:
		o.leg = 0
		o.v = 0.0
		o.s = 20.0 + 14.0 * traffic.drives.find(o)
		traffic._set_down(o)
	var d := traffic.drives[0]
	d.s = traffic._where(traffic.routes[0], Vector2(-41.1, -8.0), 0.0)
	traffic._set_down(d)
	var p := folk.person("walter")
	p.look_at_clock(8.0, true)
	var car := d.car
	var middle := car.global_transform * Vector3(0, 0, (car.front - car.back) / 2.0)
	var across := car.global_basis.x
	for way: float in [1.0, -1.0]:
		var from := middle + across * way * 3.4 + car.global_basis.z * 0.7
		var to := middle - across * way * 3.4 - car.global_basis.z * 0.4
		p.position = folk.map.on_ground(from.x, from.z)
		p.state = "stand"
		p._speed = 0.0
		p._set_stop({"at": Vector2(to.x, to.z), "face": 0.0, "do": ["idle"]})
		p._path = PackedVector3Array([p.position, folk.map.on_ground(to.x, to.z)])
		p._next = 1
		p.state = "walk"
		var inside := 0
		var t := 0.0
		while t < 20.0 and p.state != "stand":
			live(p)
			t += TICK
			var off := car.global_transform.affine_inverse() * p.position
			inside += 1 if StreetTraffic.outline(car).grow(0.1).has_point(Vector2(off.x, off.z)) else 0
		say(inside == 0 and p.position.distance_to(folk.map.on_ground(to.x, to.z)) < 0.3, "round a car that stands in the way in %.0f s" % t)
	var far := folk.person("sam")
	far.look_at_clock(8.0, true)
	far.position = folk.map.on_ground(-75.0, 9.4)
	far.state = "stand"
	far._speed = 0.0
	far._turn_to(far._yaw + PI, "walk")
	var turning := far.state
	for i in 4:
		far.step(TICK)
	say(turning == "turn" and far.state != "turn" and folk.eye.distance_to(far.position) > PersonBody.DRAWN, "somebody %.0f m away does not stop in a turn" % folk.eye.distance_to(far.position))
	folk._hours(true)
	p.look_at_clock(13.0, true)
	far.look_at_clock(13.0, true)


static func _player_on_the_pavement(folk: Townsfolk, player: CharacterBody3D) -> void:
	var p := folk.person("walter")
	p.look_at_clock(8.0, true)
	p.be_there(0)
	p.go(1)
	for i in int(5.0 / TICK):
		live(p)
	var way := (p._path[p._next] - p.position)
	way.y = 0.0
	player.global_position = p.position + way.normalized() * 4.0 + Vector3(0, 0.05, 0)
	folk.guest = player.global_position
	var least := INF
	var waited := false
	for i in int(14.0 / TICK):
		live(p)
		if i % 10 == 0 and "--trace" in OS.get_cmdline_user_args():
			print("TRACE %.1f %s %s next %d of %d blocked %.1f path %s" % [i * TICK, p.state, p.position - player.position, p._next, p._path.size(), p._blocked, p._path.slice(maxi(p._next - 1, 0), p._next + 3)])
		waited = waited or p.state == "wait"
		least = minf(least, Vector2(p.position.x - player.position.x, p.position.z - player.position.z).length())
	var past := (p.position - player.global_position).dot(way.normalized())
	say(waited and least > 0.55, "a walker stops for the player (%.2f m)" % least)
	say(past > 1.0, "and then steps round them (%.1f m past now, %s)" % [past, p.state])
	player.global_position = HOME
	folk.guest = HOME


static func _facing(p: Townsperson) -> Vector3:
	var i: int = p.body._bones["Head"]
	return (p.body.skeleton.global_basis * (p.body.skeleton.get_bone_global_pose(i).basis * (p.body._ahead["Head"] as Vector3))).normalized()


static func _faces(folk: Townsfolk, player: CharacterBody3D) -> void:
	var p := folk.person("danny")
	p.look_at_clock(13.0, true)
	p.be_there(0)
	p._timer = INF
	folk.talk._greeted["danny"] = 1e9                     # no greeting now, only looks
	var side := p.global_basis * Vector3(0.9, 0, 0.9).normalized()
	player.set_physics_process(false)
	var worst := 0.0
	for turn: float in [1.0, -1.0]:
		player.global_position = p.global_position + (side if turn > 0 else p.global_basis * Vector3(-0.64, 0, 0.64)) * 1.9 + Vector3(0, 0.05, 0)
		var until := Time.get_ticks_msec() + 2500
		while Time.get_ticks_msec() < until:
			await p.get_tree().process_frame
			p._stare = 0.0
		var to := (player.global_position - p.global_position)
		var f := _facing(p)
		var gap := absf(rad_to_deg(angle_difference(atan2(f.x, f.z), atan2(to.x, to.z))))
		worst = maxf(worst, gap)
		say(gap < 24.0, "%s looks at the player (%.0f degrees off; %s, clip %s, weight %.2f, yaw %.2f)" % [p.who, gap, p.state, p.body.clip, p.body._look, p.body._look_yaw])
	# solid to the player, not to the camera arm or a bullet
	var from := Transform3D(player.global_basis, p.global_position + p.global_basis * Vector3(0, 0.1, 1.5))
	say(player.test_move(from, p.global_position - from.origin + Vector3(0, 0.1, 0)), "the player cannot walk through %s" % p.name)
	var ray := PhysicsRayQueryParameters3D.create(from.origin + Vector3(0, 1.2, 0), p.global_position + Vector3(0, 1.3, 0), 1 | 4)
	say(p.get_world_3d().direct_space_state.intersect_ray(ray).is_empty(), "the camera and shots pass")
	player.set_physics_process(true)
	player.global_position = HOME


## Down on the bench, a while there, and up again.
static func _seat(folk: Townsfolk) -> void:
	var p := folk.person("lloyd")
	p.look_at_clock(20.0, true)
	var hips := p.body.skeleton.find_bone(PersonBody.PELVIS)
	var toe := p.body.skeleton.find_bone("Bip01 R Toe0")
	p.body.advance(0.05, 0.0)
	var seat := float(p.stop["sit"])
	var y := p._ground
	var high := (p.body.skeleton.global_transform * p.body.skeleton.get_bone_global_pose(hips).origin).y - y
	var sole := (p.body.skeleton.global_transform * p.body.skeleton.get_bone_global_pose(toe).origin).y - y
	say(p.state == "sit" and absf(high - seat - 0.11) < 0.05 and absf(sole) < 0.10, "lloyd sits on the bench (hips %.2f above a seat of %.2f, toes %.2f above the ground)" % [high, seat, sole])
	p._leave_seat(func() -> void: pass)
	var head := p.body.skeleton.find_bone("Bip01 Head")
	var was := Vector3.INF
	var most := 0.0
	var top := 0.0
	for i in int(5.0 / TICK):
		p.step(TICK)
		p.body.advance(TICK, 0.0)
		var now := p.global_transform * (p.body.skeleton.get_bone_global_pose(head).origin)
		if was != Vector3.INF:
			most = maxf(most, was.distance_to(now))
		was = now
		top = maxf(top, now.y - y)
	say(p.state == "stand" and most < 0.07 and top > 1.45, "gets up without a jerk (%.0f mm a tick at most, head at %.2f m, %s)" % [most * 1000.0, top, p.state])
	p._turn_to(p._facing(), "sit_down")
	most = 0.0
	for i in int(9.0 / TICK):
		p.step(TICK)
		p.body.advance(TICK, 0.0)
		var now := p.global_transform * (p.body.skeleton.get_bone_global_pose(head).origin)
		most = maxf(most, was.distance_to(now))
		was = now
	var at: Vector2 = p.stop["at"]
	say(p.state == "sit" and most < 0.07 and Vector2(p.position.x, p.position.z).distance_to(at) < 0.03, "and sits down again (%.0f mm a tick, %.2f m off the place, %s)" % [most * 1000.0, Vector2(p.position.x, p.position.z).distance_to(at), p.state])


static func _words(folk: Townsfolk, player: CharacterBody3D) -> void:
	var talk := folk.talk
	Talk.known.clear()
	Talk.told.clear()
	# every line of the file belongs to somebody, and fits the picture
	var bad := []
	var parts := 0
	for who: String in talk.lines["people"]:
		if folk.person(who) == null:
			bad.append(who)
		for key: String in talk.lines["people"][who]:
			if key != "name":
				for line: String in talk.lines["people"][who][key]:
					for part in line.split("|"):
						parts += 1
						if part.length() > 150:
							bad.append(part)
	for p in folk.people:
		if not talk.lines["people"].has(p.who):
			bad.append(p.who)
	say(bad.is_empty(), "%d lines, all of them somebody's %s" % [parts, bad if bad else ""])
	var p := folk.person("danny")
	p.look_at_clock(13.0, true)
	p.be_there(0)
	player.set_physics_process(false)
	player.global_position = p.position + Vector3(sin(p.rotation.y), 0.05, cos(p.rotation.y)) * 1.5
	folk.guest = player.global_position
	var first := talk.hint(p)
	p.use(player)
	await folk.get_tree().process_frame
	var heard := talk._line.text
	say(first == "talk" and heard.begins_with("Hey. You're from fourteen") and p.chatting, "E: \"%s\"" % heard)
	var mouth := 0.0
	var until := Time.get_ticks_msec() + 1500
	while Time.get_ticks_msec() < until:
		await folk.get_tree().process_frame
		mouth = maxf(mouth, p.body._jaw)
	say(mouth > 0.2 and talk._shown > 0.9, "the mouth moves with it (%.2f), and it can be read (%.2f)" % [mouth, talk._shown])
	p.use(player)
	p.use(player)
	await folk.get_tree().process_frame
	var again := talk.hint(p)
	player.global_position = HOME
	folk.guest = HOME
	for i in 3:
		await folk.get_tree().process_frame
	say(talk.talker == null and not p.chatting, "walking off ends it")
	# all of a story, bit by bit
	var story: Array = talk.lines["people"]["danny"]["story"]
	var told := {}
	for i in 12:
		for line in talk.compose("danny"):
			if line in story:
				told[line] = true
	say(told.size() == story.size(), "%d bits of a story in twelve talks (%s)" % [told.size(), again])
	# what the player finds out changes something
	var carol := folk.person("carol")
	carol.look_at_clock(13.0, true)
	Talk.told["carol"] = {"first": true}
	var before := talk.hint(carol)
	Talk.learn("toby")
	var now := talk.hint(carol)
	var plan := carol.plan(13.0)
	var says := talk.compose("carol")
	say(before == "talk to Carol" and now == "tell Carol about the grey cat" and says[0].begins_with("Where? By the market?") \
		and not is_same(plan, carol.plan(13.0)) and talk.hint(carol) == "talk to Carol", "news: \"%s\", and Carol goes to see him" % now)
	player.set_physics_process(true)


static func _shot(folk: Townsfolk, player: CharacterBody3D) -> void:
	folk._hours(true)
	# a gun held up to somebody
	var who := folk.person("danny")
	who.be_there(0)
	for i in 5:
		who.aimed_at()
		await folk.get_tree().create_timer(0.3).timeout
	say(who.state == "up" and who.body.holding("up") != null, "a gun held up to %s puts the hands up (%s)" % [who.who, who.state])
	await folk.get_tree().create_timer(2.2).timeout
	say(who.state != "up" and (who.body.holding("up") == null or not who.body.holding("up").wanted), "and down again")
	var at := Vector3(-3.0, 0.0, 14.0)
	for p in folk.people:
		if p.visible:
			p.scare(at)
	await folk.get_tree().create_timer(3.0).timeout
	var down := 0
	var off := 0
	for p in folk.people:
		if p.visible and p.state == "duck" and p.body.clip == "duck":
			down += 1
		elif p.visible and p.state == "run" and p._speed > 1.8:
			off += 1
	say(down >= 4 and off >= 2, "at a shot %d get down and %d run" % [down, off])
	await folk.get_tree().create_timer(14.0).timeout
	var calm := folk.people.filter(func(p): return p.visible and p.state in ["duck", "run"]).size()
	say(calm == 0, "and it passes")


static func _hours(folk: Townsfolk, traffic: StreetTraffic, main: Node) -> void:
	var presets := main.get_node("LightingPresets")
	var out := {}
	for hour: float in [3.0, 8.0, 13.0, 18.6, 23.0]:
		presets.call("set_time", hour, false)
		folk._hours(true)
		traffic._clock(true)
		await folk.get_tree().process_frame
		out[hour] = folk.people.filter(func(p): return p.visible).map(func(p): return p.who)
		var crowd := {}
		for a in folk.people:
			for b in folk.people:
				if a.who < b.who and a.visible and b.visible and a.position.distance_to(b.position) < 0.6:
					crowd[a.who + " " + b.who] = true
		say(crowd.is_empty(), "at %04.1f %d are out: %s %s" % [hour, out[hour].size(), " ".join(out[hour]), crowd if crowd else ""])
	say(out[3.0].size() >= 10 and out[13.0].size() >= 15 and not "ruth" in out[3.0] and "dale" in out[3.0] and "lloyd" in out[3.0], "the hours decide who is out")
	presets.call("set_time", 2.0, false)
	folk._hours(true)
	traffic._clock(true)
	await folk.get_tree().process_frame
	var cars := traffic.drives.filter(func(d): return not d.resting).size()
	say(cars == 2 and traffic.drives[0].car.lamps_on, "at two in the morning %d cars with their lamps on" % cars)


static func _rain(folk: Townsfolk) -> void:
	var climate := Climate.current
	if climate == null:
		return
	climate.choose("rain", true, false)
	climate.settle()
	for i in 4:
		for p in folk.people:
			p.feel_weather(climate)
		await folk.get_tree().process_frame
	for i in int(45.0 / TICK):
		for p in folk.people:
			if p.visible:
				live(p)
				if i % 30 == 0:
					p.feel_weather(climate)
	var up := []
	var wet := []
	var roof := 0
	for p in folk.people:
		if not p.visible:
			continue
		var h := p.body.holding("umbrella")
		if folk.map.covered(p.position.x, p.position.z):
			roof += 1
		elif h and h.wanted:
			up.append(p.who)
		elif not p.spec.get("wet", false):
			wet.append("%s (%s)" % [p.who, p.state])
	say(up.size() >= 3 and roof >= 3 and wet.size() <= 1, "in the rain %d have an umbrella up (%s), %d a roof; caught out: %s" % [up.size(), " ".join(up), roof, wet])
	var close := PackedStringArray()
	for p in folk.people:
		for o in folk.people:
			if p.visible and o.visible and p.who < o.who and p.position.distance_to(o.position) < 0.55 and p.state == "stand" and o.state == "stand":
				close.append("%s and %s" % [p.who, o.who])
	say(close.is_empty(), "and nobody shares a dry spot with somebody else %s" % ", ".join(close))
	var tilt := 0.0
	for p in folk.people:
		var h := p.body.holding("umbrella")
		if p.visible and h and h.wanted:
			p.body.advance(0.05, 0.0)
			var hand := p.body.skeleton.get_bone_global_pose(p.body.skeleton.find_bone("Bip01 L Hand"))
			tilt = maxf(tilt, rad_to_deg((p.body.skeleton.global_basis * hand.basis * h.node.transform.basis).y.angle_to(Vector3.UP)))
	say(tilt < 40.0, "and hold them up (%.0f degrees from upright at most)" % tilt)
	climate.choose("normal", true, false)
	climate.settle()


static func _cold(folk: Townsfolk) -> void:
	var climate := Climate.current
	if climate == null:
		return
	var bare := []
	var off := []
	for kind in ["snow", "clear"]:
		climate.choose(kind, true, false)
		climate.settle()
		climate.temperature = -1.0 if kind == "snow" else 12.0          # whatever the hour
		for p in folk.people:
			p._dress(climate)
			var mine := p.body.skeleton.get_node_or_null("Winter") as MeshInstance3D
			if (mine != null and mine.visible) != (kind == "snow"):
				bare.append("%s in %s" % [p.who, kind])
			if mine == null or kind != "snow":
				continue
			for i in mine.skin.get_bind_count():
				if p.body.skeleton.find_bone(mine.skin.get_bind_name(i)) < 0:
					off.append("%s: %s" % [p.who, mine.skin.get_bind_name(i)])
			var room := mine.mesh.get_aabb()          # from the gloves to the crown of the cap
			if room.position.y < 0.8 or room.end.y > 1.90 or room.size.x > 1.5:
				off.append("%s: %s" % [p.who, mine.mesh.get_aabb()])
	say(bare.is_empty() and off.is_empty(), "%d people have something warm on in the snow, and nobody on a mild afternoon %s %s" % [folk.people.size(), bare, off])
	climate.choose("normal", true, false)
	climate.settle()


static func _horn(folk: Townsfolk) -> void:
	Talk.known.clear()
	folk.horn()
	await folk.get_tree().create_timer(1.0).timeout
	var listening := folk.people.filter(func(p): return p.visible and p._harking > 0.0).size()
	say(Talk.known.has("tone") and listening >= 5, "at the horn %d stop and look at the mill" % listening)
