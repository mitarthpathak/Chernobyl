class_name CarsTest
extends RefCounted
## `-- --world=town --cars-selftest`: the cars that stand about the town, the one
## the player drives, and the two buses.
##
## Everything parked stands on its wheels with room round it; E at the door gets
## the player in, the engine dies once and then runs; the car pulls, brakes and
## turns as a small car does, longer in the wet and much longer in snow; it
## climbs a kerb, stops at a wall and before people, who jump aside; the traffic
## waits behind it; one gets out on the side where there is room. The school bus
## is heard, once. The last bus finds its way through the whole town without
## touching anything, stops for the player, and takes them along.

const TICK := 1.0 / 60.0

static var ok := true


static func say(good: bool, what: String) -> void:
	ok = ok and good
	print("TEST cars %s: %s" % ["PASS" if good else "FAIL", what])


static func run(world: Node3D) -> void:
	await world.get_tree().create_timer(2.0).timeout
	var main := world.get_tree().current_scene
	var folk := world.get_node("Townsfolk") as Townsfolk
	var traffic := world.get_node("StreetTraffic") as StreetTraffic
	var player := main.get("player") as CharacterBody3D
	player.global_position = LifeTest.HOME
	_weather("normal")
	main.get_node("LightingPresets").call("set_time", 13.0, false)
	folk._hours(true)
	traffic._clock(true)
	traffic.set_physics_process(false)
	_sounds()
	_standing(traffic)
	await _key(traffic, player)
	_road(traffic)
	_weathers(traffic)
	_tracks(traffic)
	_walls(traffic)
	_people(traffic, folk)
	_queue(traffic)
	await _out(traffic, player)
	await _school(traffic, player, main)
	await _line_four(traffic, player, main)
	print("TEST cars-selftest passed: ", ok)
	world.get_tree().quit(0 if ok else 1)


static func _weather(kind: String) -> void:
	if Climate.current:
		Climate.current.set_auto(false, false)
		Climate.current.choose(kind, true, false)
		Climate.current.settle()


static func _sounds() -> void:
	var missing := []
	var used := 0
	for script: String in ["street_car", "my_car", "school_bus", "line_four"]:
		var text := FileAccess.get_file_as_string("res://scripts/life/%s.gd" % script)
		var find := RegEx.create_from_string("(?:hear|_sound|_loop)\\(\"([a-z_0-9]+)\"")
		for m in find.search_all(text):
			used += 1
			if m.get_string(1) != "tyres" and not ResourceLoader.exists(StreetCar.AUDIO + m.get_string(1) + ".ogg"):
				missing.append(m.get_string(1))
	say(missing.is_empty() and used > 15, "%d sounds asked for, all of them there %s" % [used, missing if missing else ""])


static func _rids(cars: Array) -> Array[RID]:
	var out: Array[RID] = []
	for c: StreetCar in cars:
		out.append(c.get_rid())
	return out


# --- At the kerb ------------------------------------------------------------------------------

static func _standing(traffic: StreetTraffic) -> void:
	var all: Array = traffic.parked + [traffic.mine]
	var skip := _rids(traffic.get_tree().get_nodes_in_group("street_cars"))
	var space := traffic.get_world_3d().direct_space_state
	var kinds := {}
	for car: StreetCar in all:
		kinds[car.kind] = true
		var bad := {}
		var shape := BoxShape3D.new()
		shape.size = Vector3(car.half * 2.0, 1.0, car.front + car.back)
		for n in LifeTest._hits(traffic.get_world_3d(), shape, car.global_transform * Transform3D(Basis(), Vector3(0, 0.80, (car.front - car.back) / 2.0)), 1, skip):
			bad[n] = "in it"
		for w: Vector2 in [Vector2(car.half - 0.14, 0), Vector2(0.14 - car.half, 0), Vector2(car.half - 0.14, car.wheelbase), Vector2(0.14 - car.half, car.wheelbase)]:
			var at := car.global_transform * Vector3(w.x, 0, w.y)
			var q := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 0.9, at + Vector3.DOWN * 0.9, 1)
			q.exclude = skip
			var hit := space.intersect_ray(q)
			var gap: float = at.y - hit["position"].y if hit else 9.0
			if absf(gap) > 0.05:
				bad["wheel at %.1f, %.1f" % [at.x, at.z]] = "%.2f m off the ground" % gap
		for other: StreetCar in all:
			if other != car and other.global_position.distance_to(car.global_position) < 13.0 and Geometry2D.intersect_polygons(LifeTest._outline(car), LifeTest._outline(other)):
				bad[other.name] = "touches"
		say(bad.is_empty(), "the %s at %.0f, %.0f stands on its wheels with room round it %s" % [car.kind, car.position.x, car.position.z, bad if bad else ""])
	say(kinds.size() == 8, "%d kinds of car: %s" % [kinds.size(), " ".join(kinds.keys())])


# --- The player's own ---------------------------------------------------------------------------

static func _key(traffic: StreetTraffic, player: CharacterBody3D) -> void:
	var car := traffic.mine
	# as the player does it: to the driver's door, look at it, E
	player.global_position = car.global_transform * Vector3(car.half + 0.55, 0.05, 1.0)
	player.call("face", atan2(-(car.global_position.x - player.global_position.x), -(car.global_position.z - player.global_position.z)))
	for i in 3:
		await car.get_tree().physics_frame
	var near := Usable.nearest(player)
	say(near == car and car.use_hint() == "get in the car", "E at the driver's door would %s" % (near.use_hint() if near else "do nothing"))
	car.use(player)
	var t0 := Time.get_ticks_msec()
	while MyCar.at_wheel == null and Time.get_ticks_msec() < t0 + 4000:
		await car.get_tree().process_frame
	await car.get_tree().physics_frame
	say(MyCar.at_wheel == car and not player.visible and not player.is_physics_processing() and car.get_viewport().get_camera_3d() == car._camera, "in the seat, with the car's camera")
	t0 = Time.get_ticks_msec()
	while not car.running and Time.get_ticks_msec() < t0 + 12000:
		await car.get_tree().process_frame
	var took := (Time.get_ticks_msec() - t0) / 1000.0
	say(car.running and took > 3.5 and took < 7.0, "the cold engine catches at the second try, after %.1f s" % took)
	# the keys themselves
	var from := car.global_position
	Input.action_press("move_forward")
	for i in 90:
		await car.get_tree().physics_frame
	Input.action_release("move_forward")
	say(car.global_position.distance_to(from) > 0.8 and car.speed > 1.0, "W drives it off (%.1f m, %.1f m/s)" % [car.global_position.distance_to(from), car.speed])
	var press := InputEventAction.new()
	press.action = "toggle_view"
	press.pressed = true
	var was := car.inside
	say(car.key(press, 0.002, false) and car.inside != was, "V changes the view")
	car.key(press, 0.002, false)


## Put it on the road, still, and drive it by hand from here on.
static func _put(car: MyCar, x: float, z: float, degrees: float) -> void:
	car.set_physics_process(false)
	car.global_position = Vector3(x, -0.50, z)
	car._yaw = deg_to_rad(degrees)
	car._tilt = Vector2.ZERO
	car.velocity = Vector3.ZERO
	car.steer = 0.0
	car.speed = 0.0
	car.knocks = 0
	for i in 30:
		car.step(0.0, 0.0, false, TICK)


static func _drive(car: MyCar, seconds: float, gas: float, turn := 0.0, hand := false) -> void:
	for i in int(seconds / TICK):
		car.step(gas, turn, hand, TICK)


## Metres from 9 m/s to standing.
static func _stopping(car: MyCar) -> float:
	_put(car, 14.0, 13.6, 270.0)
	car.velocity = Vector3(-9.0, 0, 0)
	var from := car.global_position
	for i in 900:
		car.step(-1.0, 0.0, false, TICK)
		if car.velocity.length() < 0.05:
			break
	return from.distance_to(car.global_position)


static func _road(traffic: StreetTraffic) -> void:
	var car := traffic.mine
	_away(traffic)
	_put(car, 14.0, 12.6, 270.0)
	_drive(car, 3.0, 1.0)
	var y := car.global_position.y
	say(car.speed > 5.0 and car.speed < 9.0 and absf(car.global_position.z - 12.6) < 0.05, "three seconds of gas: %.1f m/s, straight on" % car.speed)
	say(absf(y + 0.53) < 0.03 and absf(car._tilt.x) < 0.02, "wheels on the road (%.2f)" % y)
	_drive(car, 9.0, 1.0)
	say(car.knocks >= 1 and car.speed < 1.0, "the wreck before number 6 stops it (%d knock, at %.1f)" % [car.knocks, car.global_position.x])
	var dry := _stopping(car)
	say(dry > 4.0 and dry < 9.0, "from 20 mph it stands after %.1f m" % dry)
	# a quarter of a turn, at a walk, where School Street meets Ashgrove
	_put(car, -43.0, 14.6, 90.0)
	car.steer = MyCar.LOCK
	car.velocity = Vector3(2.0, 0, 0)
	var turned := 0.0
	var way := 0.0
	var last := car._yaw
	for i in 150:
		var was := car.position
		car.step(0.25 if car.speed < 2.2 else 0.0, 1.0, false, TICK)
		way += was.distance_to(car.position)
		turned += angle_difference(last, car._yaw)
		last = car._yaw
	var round_ := 2.0 * (way / maxf(absf(turned), 0.001)) + car.half * 2.0
	say(car.knocks == 0 and turned > 0.8 and round_ > 7.5 and round_ < 11.0, "on full lock it goes round in %.1f m" % round_)
	say(car.signals == 1, "with the left indicator going (%d)" % car.signals)
	# up a kerb
	_put(car, -4.0, 16.0, 0.0)
	_drive(car, 1.6, 1.0)
	say(car.global_position.z > 17.0 and car._tilt.x > 0.01 or car.global_position.y > -0.47, "it climbs the kerb (%.2f, nose %.2f up)" % [car.global_position.y, car._tilt.x])
	# back
	_put(car, 0.0, 13.0, 270.0)
	_drive(car, 3.0, -1.0)
	say(car.speed < -2.5 and car.speed > -4.6, "and goes backwards (%.1f m/s)" % car.speed)


static func _weathers(traffic: StreetTraffic) -> void:
	if Climate.current == null:
		return
	var car := traffic.mine
	var far := {}
	var wide := {}
	for kind: String in ["normal", "storm", "snow"]:
		_weather(kind)
		far[kind] = _stopping(car)
		_put(car, 14.0, 14.4, 270.0)
		car.velocity = Vector3(-9.0, 0, 0)
		var most := 0.0
		for i in 50:
			car.step(0.3, 0.6, false, TICK)
			most = maxf(most, absf(car.slip))
		wide[kind] = most
	say(far["storm"] > far["normal"] * 1.1 and far["snow"] > far["normal"] * 2.0, "brakes: %.1f m dry, %.1f in a storm, %.1f in snow" % [far["normal"], far["storm"], far["snow"]])
	say(wide["snow"] > 0.02, "in snow it slides (%.2f m/s sideways; dry %.2f)" % [wide["snow"], wide["normal"]])
	_weather("normal")


## The others are at the far end of the town.
## In snow a car leaves two tracks, four where the front wheels are turned.
static func _tracks(traffic: StreetTraffic) -> void:
	if Climate.current == null:
		return
	_weather("snow")
	var t := Climate.current.tracks
	t.wipe()
	var car := traffic.mine
	_put(car, -34.0, 14.0, 90.0)
	t._roll(car)
	for i in 30:
		car.global_position.x += 0.2
		t._roll(car)
	var pressed := 0.0
	for i in 20:
		pressed += (t.depth(Vector2(-33.0 + 0.2 * i, 14.0 + car.track)) + t.depth(Vector2(-33.0 + 0.2 * i, 14.0 - car.track))) / 40.0
	say(pressed > 0.7 and t.depth(Vector2(-31.0, 14.0)) == 0.0, "a car leaves two tracks in the snow, %.2f deep" % pressed)
	_weather("normal")
	t.wipe()


static func _away(traffic: StreetTraffic) -> void:
	for d in traffic.drives:
		d.leg = 0
		d.v = 0.0
		d.s = float(traffic.zones["west"][2]) + 40.0 + 12.0 * traffic.drives.find(d)
		traffic._set_down(d)


## Into every kind of thing that stands there, at a good pace. It may end up against it, never in it.
static func _walls(traffic: StreetTraffic) -> void:
	var car := traffic.mine
	var skip := _rids([car])
	var shape := BoxShape3D.new()
	shape.size = Vector3(car.half * 2.0 - 0.10, 0.5, car.front + car.back - 0.20)
	var bad := {}
	var knocks := 0
	var ends := []
	for run_: Array in [[2.0, 13.0, 0.0, "a house"], [-60.0, 5.0, 40.0, "the square"], [4.0, 30.0, 0.0, "the checkpoint"], [10.0, 13.0, 100.0, "a hedge"], [-40.2, 22.0, 200.0, "the school"], [-74.5, 20.0, 330.0, "the shops"]]:
		_put(car, run_[0], run_[1], run_[2])
		for i in 420:
			car.step(1.0, 0.25 * sin(i * 0.02), false, TICK)
			if i % 6 == 0:
				for n in LifeTest._hits(car.get_world_3d(), shape, car.global_transform * Transform3D(Basis(), Vector3(0, 0.62, (car.front - car.back) / 2.0)), 1, skip):
					bad["%s (%s)" % [n, run_[3]]] = "%.1f, %.1f" % [car.position.x, car.position.z]
		knocks += mini(car.knocks, 1)
		ends.append("%.0f, %.0f" % [car.position.x, car.position.z])
		if car.position.y < -4.0 or car.position.y > 1.5:
			bad["height at " + run_[3]] = car.position.y
	say(bad.is_empty(), "driven into things from six places it is never inside one %s" % [bad if bad else ""])
	say(knocks >= 4, "it hit something %d times and ended at %s" % [knocks, "; ".join(ends)])


static func _people(traffic: StreetTraffic, folk: Townsfolk) -> void:
	var car := traffic.mine
	var p := folk.person("walter")
	for weather: String in ["normal", "snow"]:
		_weather(weather)
		p.look_at_clock(13.0, true)
		p.be_there(0)
		p.state = "stand"
		p._timer = 100.0
		p._scare = 0.0
		_put(car, 16.0, 13.6, 270.0)
		car.velocity = Vector3(-8.0, 0, 0)
		p.global_position = Vector3(-3.0, -0.53, 13.7)
		var was := p.global_position
		var least := INF
		for i in 420:
			car.step(1.0, 0.0, false, TICK)
			if i % 2 == 0:
				LifeTest.live(p)
			var q := car.to_local(p.global_position)
			var gap := Vector2(maxf(absf(q.x) - car.half, 0.0), maxf(maxf(q.z - car.front, -car.back - q.z), 0.0)).length()
			least = minf(least, gap)
		say(least > 0.12, "%s: it stops for somebody in the road (%.2f m)" % [weather, least])
		say(p.global_position.distance_to(was) > 1.2, "who gets out of the way (%.1f m, %s)" % [p.global_position.distance_to(was), p.state])
	_weather("normal")
	p.look_at_clock(13.0, true)
	p.be_there(0)


## It stands across the lane: the others wait, sound their horns, and go on when it has gone.
static func _queue(traffic: StreetTraffic) -> void:
	var car := traffic.mine
	var d := traffic.drives[0]
	for o in traffic.drives:
		o.s = 20.0 + 12.0 * traffic.drives.find(o)
		traffic._set_down(o)
	d.leg = 0
	d.v = StreetTraffic.CRUISE
	d.s = traffic._where(traffic.routes[0], Vector2(-75.4, 0.0), 180.0) + 6.0
	traffic._set_down(d)
	var ahead := traffic.routes[0].point(d.s + 24.0)
	_put(car, ahead.x, ahead.z, rad_to_deg(traffic.routes[0].angle(d.s + 24.0)) + 60.0)
	var touch := false
	var blew := d.next_honk
	for i in int(14.0 / TICK):
		traffic.drive(d, TICK)
		if i % 10 == 0:
			touch = touch or not Geometry2D.intersect_polygons(LifeTest._outline(d.car), LifeTest._outline(car)).is_empty()
	var gap := d.car.global_position.distance_to(car.global_position)
	say(not touch and d.v < 0.05 and gap < 14.0, "a car stops behind the player's (%.1f m from axle to axle, %s)" % [gap, d.blocker])
	say(d.next_honk != blew, "and honks")
	_put(car, 14.0, 13.9, 270.0)
	for i in int(5.0 / TICK):
		traffic.drive(d, TICK)
	say(d.v > 3.0, "and drives on when it has gone (%.1f m/s)" % d.v)


static func _out(traffic: StreetTraffic, player: CharacterBody3D) -> void:
	var car := traffic.mine
	for place: Array in [[14.0, 12.0, 270.0, "in the street"], [14.0, 11.2, 90.0, "close to the kerb"], [-35.0, 11.4, 90.0, "beside a wall or a hedge"]]:
		_put(car, place[0], place[1], place[2])
		if MyCar.at_wheel != car:
			car.get_in(player)
			await car.get_tree().physics_frame
		var spot := car._way_out()
		if spot == Vector3.INF:
			say(false, "no way out " + place[3])
			continue
		car.get_out(spot)
		var q := car.to_local(player.global_position)
		var clear := absf(q.x) > car.half + 0.25 or q.z > car.front + 0.25 or q.z < -car.back - 0.25
		for i in 20:
			await car.get_tree().physics_frame
		say(clear and player.visible and player.is_physics_processing() and player.is_on_floor() and car.get_viewport().get_camera_3d() == player.get("camera"),
			"%s: out on one's feet, %.1f m beside it" % [place[3], absf(q.x)])
	var map := WalkMap.walk_map()
	say(MyCar.at_wheel == null and map.path(car.global_position + Vector3(-6, 0, 0), car.global_position + Vector3(6, 0, 0)).size() > 2, "people walk round where it stands now")
	# F8's teleport from the seat, and away again
	car.get_in(player)
	await car.get_tree().physics_frame
	car.leave()
	var until := Time.get_ticks_msec() + 4000
	while MyCar.at_wheel and Time.get_ticks_msec() < until:
		await car.get_tree().process_frame
	say(MyCar.at_wheel == null and not car.running and not car.lamps_on, "E gets out; engine and lamps are off")


# --- The two buses --------------------------------------------------------------------------------

static func _school(traffic: StreetTraffic, player: CharacterBody3D, main: Node) -> void:
	var bus: SchoolBus = null
	for c in traffic.parked:
		if c is SchoolBus:
			bus = c
	main.get_node("LightingPresets").call("set_time", 2.0, false)
	# on foot, up the steps and to the back
	await _walk(player, bus, Vector3(-1.75, 0.14, 4.20), [Vector3(-0.05, 0.86, 4.16), Vector3(0.0, 0.86, 2.4), Vector3(0.0, 0.86, -0.3)])
	var there := bus.to_local(player.global_position)
	say(absf(there.y - 0.86) < 0.06 and there.z < 0.2, "one walks up the steps of the school bus and to the back (%.2f, %.2f, %.2f)" % [there.x, there.y, there.z])
	player.set_physics_process(false)
	player.global_position = bus.global_transform * Vector3(0, 0.90, -0.4)
	var before := bus.heard
	var until := Time.get_ticks_msec() + 9000
	while bus.heard == before and Time.get_ticks_msec() < until:
		await bus.get_tree().process_frame
	say(bus.heard == before + 1 and Talk.known.has("children"), "at two in the morning, at the back, they are heard")
	player.global_position = LifeTest.HOME
	player.set_physics_process(true)


## The player's own legs, from one place to the next, all in the axes of a car.
static func _walk(player: CharacterBody3D, car: StreetCar, from: Vector3, way: Array) -> void:
	player.global_position = car.global_transform * from + Vector3(0, 0.05, 0)
	player.velocity = Vector3.ZERO
	for to: Vector3 in way:
		Input.action_press("move_forward")
		for i in 240:
			var gap := car.global_transform * to - player.global_position
			gap.y = 0.0
			if gap.length() < 0.12:
				break
			player.call("face", atan2(-gap.x, -gap.z))
			await player.get_tree().physics_frame
		Input.action_release("move_forward")
	for i in 20:
		await player.get_tree().physics_frame


static func _line_four(traffic: StreetTraffic, player: CharacterBody3D, main: Node) -> void:
	var four := traffic.line_four
	var home: Vector3 = StreetTraffic.MINE["at"]
	_put(traffic.mine, home.x + (traffic.mine.front - traffic.mine.back) / 2.0, home.y, home.z)
	_away(traffic)
	player.global_position = Vector3(9.0, -0.3, 9.4)
	player.set_physics_process(false)
	four.set_physics_process(false)
	var skip := _rids(traffic.get_tree().get_nodes_in_group("street_cars"))
	four._wait = 0.5
	four.watch(0.7, 13.0)
	say(four.state == "away", "not by day")
	four.watch(0.7, 3.0)
	say(four.state == "coming" and four.bus != null and four._riders.size() == LineFour.SEATS.size() and four.bus.driver == null, "at three it comes: %d ride it, nobody drives" % four._riders.size())
	if four.bus == null:
		return
	skip.append(four.bus.get_rid())
	var bus := four.bus
	var shape := BoxShape3D.new()
	shape.size = Vector3(bus.half * 2.0 + 0.1, 1.5, bus.front + bus.back + 0.1)
	var space := traffic.get_world_3d().direct_space_state
	var bad := {}
	var off := {}
	var touched := {}
	var signalled := false
	var t := 0.0
	var solid: Array = traffic.parked + [traffic.mine]
	var looked := 0.0
	while four.bus != null and t < 60.0:
		four.run(TICK)
		t += TICK
		if four.bus == null:
			break
		signalled = signalled or bus.signals == 1
		if int(t / TICK) % 6 == 0:
			for n in LifeTest._hits(traffic.get_world_3d(), shape, bus.global_transform * Transform3D(Basis(), Vector3(0, 1.25, (bus.front - bus.back) / 2.0)), 1, skip):
				bad[n] = "%.1f, %.1f" % [bus.position.x, bus.position.z]
			for w: Vector2 in [Vector2(0.95, 0), Vector2(-0.95, 0), Vector2(0.95, bus.wheelbase), Vector2(-0.95, bus.wheelbase)]:
				var at := bus.global_transform * Vector3(w.x, 0, w.y)
				var q := PhysicsRayQueryParameters3D.create(at + Vector3.UP, at + Vector3.DOWN, 1)
				q.exclude = skip
				var hit := space.intersect_ray(q)
				if hit.is_empty() or absf(hit["position"].y - at.y) > 0.10:
					off["%.0f, %.0f" % [at.x, at.z]] = "%.2f" % (at.y - hit["position"].y if hit else 99.0)
			for c: StreetCar in solid:
				if c.global_position.distance_to(bus.global_position) < 14.0 and Geometry2D.intersect_polygons(LifeTest._outline(bus), LifeTest._outline(c)):
					touched[c.name] = "%.1f, %.1f" % [bus.position.x, bus.position.z]
		four._process(TICK)
		for r: Array in four._riders:
			looked = maxf(looked, r[3])
	say(bad.is_empty(), "it touches no wall, post or kerb %s" % [bad if bad else ""])
	say(off.is_empty(), "its wheels are on the road %s" % [off if off else ""])
	say(touched.is_empty(), "nor any car %s" % [touched if touched else ""])
	say(signalled and looked > 0.9, "it signals before the corner (%s), and as it passes they look (%.1f)" % [signalled, looked])
	say(four.bus == null and t > 12.0 and t < 40.0 and not traffic.turn_taken and Talk.known.has("bus"), "after %.0f s it is gone, and there is something to tell" % t)
	# in its way
	four.come()
	bus = four.bus
	player.global_position = Vector3(4.6, -0.45, 32.0)
	t = 0.0
	while four.state == "coming" and t < 30.0:
		four.run(TICK)
		t += TICK
	var gap := (bus.global_transform.affine_inverse() * player.global_position).z - bus.front
	say(four.state == "standing" and gap > 0.4 and gap < 3.0, "it stops %.1f m before the player" % gap)
	for i in int(4.0 / TICK):
		four.run(TICK)
	say(four._door == 1.0, "and opens its door")
	# up the steps
	var in_ := bus.global_transform * Vector3(-0.3, 0.88, 4.2)
	player.global_position = in_
	four.run(TICK)
	say(four.state == "taking", "whoever gets in")
	var until := Time.get_ticks_msec() + 12000
	while four.bus != null and Time.get_ticks_msec() < until:
		await four.get_tree().process_frame
	say(four.bus == null and player.global_position.distance_to(Vector3(12.9, -0.36, 9.85)) < 0.5, "stands at the stop on Ashgrove, and there is no bus")
	player.set_physics_process(true)
	player.global_position = LifeTest.HOME
	main.get_node("LightingPresets").call("set_time", 13.0, false)
