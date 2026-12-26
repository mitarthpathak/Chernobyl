class_name StreetTraffic
extends Node3D
## The few cars still moving in Chernobyl, and those that stand about
## (town.gd adds this once the town is built).
##
## East of number 14 a fallen tree closes Ashgrove, and Mill Road is coned off,
## so there is one way round: down School Street, along Ashgrove, nose into Mill
## Road, back out, then west past the market square, up Orchard Road and home by
## Garden Lane. Everybody drives that round, on the right.
##
## The line below is where the rear axle goes; its corners are rounded so that
## a car can really follow it. Speed comes from the bends. In two places the
## street is too narrow for two: those stretches are taken one at a time.
## Drivers brake for the player, for people and for each other, honk at whoever
## stays in the road, signal before a corner, and go slower in rain and snow.
##
## Two cars keep to no route: the player's own (my_car.gd) and the last mill
## bus (line_four.gd). They are in `everyone` with the rest, so that people wait
## at the kerb for them and the others stop behind them.

# x, z, and the radius the corner is rounded to
const FORWARD := [
	[12.0, 13.9, 0], [1.5, 13.9, 14], [-6.5, 12.5, 14], [-15.0, 12.4, 14], [-22.0, 14.7, 14], [-32.5, 14.7, 14], [-39.5, 12.8, 14],
	[-75.4, 12.8, 5.5], [-75.4, -25.4, 5.5], [-41.1, -25.4, 5.2], [-41.1, 16.5, 7.0],
	[-13.0, 16.5, 20], [-6.0, 15.5, 20], [3.2, 15.5, 5.5], [3.2, 27.0, 0]]
const BACKWARD := [[3.2, 27.0, 0], [3.2, 13.9, 6.2], [12.0, 13.9, 0]]
const STEP := 0.25                   # metres between the points of a route
const CRUISE := 8.0                  # m/s, about 18 mph
const REVERSE := 1.7
const SIDEWAYS := 1.9                # m/s2 a relaxed driver takes in a bend
const PULL := 1.5
const BRAKE := 2.2
const HARD := 7.5
const CORNER := 0.1                  # 1 / metres: a bend tighter than this is a corner, and signalled

const CARS := [
	{"kind": "sedan", "paint": Color(0.085, 0.13, 0.20), "plate": 0, "who": "glen", "sex": "m", "from": 0.10, "night": true},
	{"kind": "wagon", "paint": Color(0.20, 0.035, 0.035), "plate": 1, "who": "joan", "sex": "f", "from": 0.45},
	{"kind": "pickup", "paint": Color(0.36, 0.35, 0.31), "plate": 2, "who": "paul", "sex": "m", "from": 0.72, "night": true},
]
# The player's own, at the kerb before number 14.
const MINE := {"kind": "hatch", "paint": Color(0.17, 0.035, 0.028), "plate": 1, "at": Vector3(6.0, 11.45, 270.0), "dirt": 0.75, "rust": 0.12}
# x, z, heading in degrees (0 = +z, south). `keeper`: in the dark its beacons turn while that person is on duty near by.
const PARKED := [
	{"kind": "pickup", "paint": Color(0.05, 0.115, 0.08), "plate": 3, "at": Vector3(-3.4, -27.2, -90.0), "dirt": 1.0},     # Hank's
	{"kind": "sedan", "paint": Color(0.42, 0.40, 0.35), "plate": 1, "at": Vector3(10.1, 53.6, 180.0), "dirt": 0.8, "hazard": true},        # Tony's, at the pumps, and it will not go
	{"kind": "wagon", "paint": Color(0.10, 0.16, 0.19), "plate": 0, "at": Vector3(-42.55, 30.0, 0.0), "dirt": 0.9},         # by the school
	{"kind": "cruiser", "paint": Color(0.016, 0.020, 0.032), "plate": 2, "at": Vector3(22.2, 11.45, 270.0), "dirt": 0.45, "keeper": "dale"},
	{"kind": "van", "option": "electric", "paint": Color(0.62, 0.62, 0.60), "plate": 3, "at": Vector3(2.0, 38.4, 0.0), "dirt": 0.7, "keeper": "lou"},
	{"kind": "tow", "paint": Color(0.026, 0.070, 0.23), "plate": 0, "at": Vector3(-67.5, 46.9, 90.0), "dirt": 1.0, "rust": 0.22},             # Orchard Motor's
	{"kind": "van", "option": "bakery", "paint": Color(0.58, 0.51, 0.37), "plate": 1, "at": Vector3(-72.7, -7.0, 180.0), "dirt": 0.6},
	{"kind": "hatch", "paint": Color(0.07, 0.20, 0.31), "plate": 3, "at": Vector3(10.5, -24.1, 90.0), "dirt": 0.9, "rust": 0.18},
	{"kind": "bus", "option": "school", "paint": Color(0.60, 0.29, 0.012), "plate": 2, "at": Vector3(-57.5, 15.95, 90.0), "dirt": 1.0, "rust": 0.55},
]

class Route:
	var at := PackedVector3Array()
	var heading := PackedFloat32Array()      # of the car, not of the travel
	var lock := PackedFloat32Array()         # 1 / radius, + to the left
	var pace := PackedFloat32Array()
	var turn := PackedInt32Array()           # what to signal here: 1 left, -1 right
	var back := false
	func length() -> float:
		return (at.size() - 1) * STEP
	func point(s: float) -> Vector3:
		var f := clampf(s / STEP, 0.0, at.size() - 1.001)
		return at[int(f)].lerp(at[int(f) + 1], f - int(f))
	func angle(s: float) -> float:
		var f := clampf(s / STEP, 0.0, at.size() - 1.001)
		return lerp_angle(heading[int(f)], heading[int(f) + 1], f - int(f))

class Drive:
	var car: StreetCar
	var leg := 0
	var s := 0.0
	var v := 0.0
	var wait := 0.0                  # at the end of a leg
	var looked := 0.0                # at the sign
	var halted := false              # has stopped at the sign it is standing at
	var stuck := 0.0
	var next_honk := 2.5
	var night := false
	var resting := false
	var blocker := ""
	var claim := ""                  # the narrow stretch it has set out for: nobody else drives in from the other end

var world: Node3D
var routes: Array[Route] = []
var drives: Array[Drive] = []        # on the round
var everyone: Array[Drive] = []      # and those that go their own way
var parked: Array[StreetCar] = []
var mine: MyCar
var line_four: LineFour
var stop_sign := 0.0                 # on leg 0: School Street meets Ashgrove
var zones := {}                      # name -> [leg, from, to]
var laps := 0
var turn_taken := false              # the mill bus is coming up Mill Road
var care := 1.0                      # how fast they go, for the weather
var grip := 1.0                      # how well they brake
var _tick := 0.0
var _keepers := {}                   # car -> who works beside it
var _rng := RandomNumberGenerator.new()


static func attach(world_root: Node3D) -> StreetTraffic:
	var t := StreetTraffic.new()
	t.name = "StreetTraffic"
	t.world = world_root
	world_root.add_child(t)
	t._rng.seed = 14
	t._survey()
	t._line_up()
	return t


# --- The way round -------------------------------------------------------------------

func _survey() -> void:
	routes = [_route(FORWARD, false), _route(BACKWARD, true)]
	var f := routes[0]
	stop_sign = _where(f, Vector2(-41.1, 5.6), 90.0)
	zones = {
		# past the car left standing on Ashgrove there is room for one: whoever is first
		# (it waits for that past the junction, out of the way of the next one backing out)
		"west": [0, 22.0, _where(f, Vector2(-51.0, 12.8), 0.0)],
		"east": [0, stop_sign, _where(f, Vector2(-17.0, 16.5), 90.0)],
		# one car at a time turns round at Mill Road
		"turn": [0, _where(f, Vector2(-11.5, 16.4), 90.0), f.length()],
	}


## Corner points to a smooth line of samples, on the ground.
func _route(corners: Array, back: bool) -> Route:
	var line := PackedVector2Array()
	for i in corners.size():
		var p := Vector2(corners[i][0], corners[i][1])
		var r: float = corners[i][2]
		if i == 0 or i == corners.size() - 1 or r <= 0.0:
			line.append(p)
			continue
		var a := (Vector2(corners[i - 1][0], corners[i - 1][1]) - p).normalized()
		var b := (Vector2(corners[i + 1][0], corners[i + 1][1]) - p).normalized()
		var open := absf(a.angle_to(b))
		var cut := r / tan(open / 2.0)
		var middle := p + (a + b).normalized() * (r / sin(open / 2.0))
		var from := p + a * cut - middle
		var sweep := from.angle_to(p + b * cut - middle)
		var n := maxi(2, int(absf(sweep) * r / 0.1))
		for k in n + 1:
			line.append(middle + from.rotated(sweep * k / n))
	# even steps
	var even := PackedVector2Array([line[0]])
	var left := STEP
	for i in range(1, line.size()):
		var a := line[i - 1]
		var gone := 0.0
		var span := a.distance_to(line[i])
		while span - gone >= left:
			gone += left
			even.append(a.lerp(line[i], gone / span))
			left = STEP
		left -= span - gone
	# soften where a straight meets a bend: a driver winds the wheel on, it does not jump
	var soft := even.duplicate()
	for pass_number in 3:
		var before := soft.duplicate()
		for i in range(1, soft.size() - 1):
			var reach := mini(4, mini(i, soft.size() - 1 - i))
			var sum := Vector2.ZERO
			for k in range(-reach, reach + 1):
				sum += before[i + k]
			soft[i] = sum / (2 * reach + 1)
	var out := Route.new()
	out.back = back
	var space := get_world_3d().direct_space_state
	for i in soft.size():
		var d := soft[mini(i + 1, soft.size() - 1)] - soft[maxi(i - 1, 0)]
		out.heading.append(atan2(d.x, d.y) + (PI if back else 0.0))
		var q := PhysicsRayQueryParameters3D.create(Vector3(soft[i].x, 1.0, soft[i].y), Vector3(soft[i].x, -3.0, soft[i].y), 1)
		var hit := space.intersect_ray(q)
		var y: float = (hit["position"] as Vector3).y if hit and hit["position"].y < -0.4 else -0.53
		out.at.append(Vector3(soft[i].x, y, soft[i].y))
	var n := out.at.size()
	for i in n:
		var a := maxi(i - 2, 0)
		var b := mini(i + 2, n - 1)
		var bend := angle_difference(out.heading[a], out.heading[b]) / ((b - a) * STEP) * (-1.0 if back else 1.0)
		out.lock.append(bend)
		out.pace.append(minf(REVERSE if back else CRUISE, sqrt(SIDEWAYS / maxf(absf(bend), 0.001))))
		out.turn.append(0)
	# nobody brakes later than they must
	for i in range(n - 2, -1, -1):
		out.pace[i] = minf(out.pace[i], sqrt(out.pace[i + 1] ** 2 + 2.0 * BRAKE * 0.7 * STEP))
	# a signal goes on some way before the corner and off behind it
	if not back:
		var still := 0
		var side := 0
		for i in range(n - 1, -1, -1):
			if absf(out.lock[i]) > CORNER:
				side = 1 if out.lock[i] > 0.0 else -1
				still = int(16.0 / STEP)
			out.turn[i] = side if still > 0 else 0
			still -= 1
	return out


## How far along a route it comes nearest to `p`, counting only the way that heads
## about `degrees` (90 = east; 0 = any): Ashgrove is driven in both directions.
func _where(r: Route, p: Vector2, degrees: float) -> float:
	var best := 0
	var least := INF
	for i in r.at.size():
		var d := p.distance_to(Vector2(r.at[i].x, r.at[i].z))
		if d < least and (degrees == 0.0 or cos(r.heading[i] - deg_to_rad(degrees)) > -0.2):
			least = d
			best = i
	return best * STEP


# --- Cars -----------------------------------------------------------------------------

func _line_up() -> void:
	for data: Dictionary in CARS:
		var car := StreetCar.new()
		car.name = "TrafficCar_" + String(data["kind"])
		car.setup(data["kind"], data["paint"], data["plate"], data["who"], data["sex"])
		add_child(car)
		car.start(false)
		car.add_to_group("street_cars")
		var d := Drive.new()
		d.car = car
		d.night = data.get("night", false)
		d.s = routes[0].length() * float(data["from"])
		drives.append(d)
		everyone.append(d)
		_set_down(d)
		car.reset_physics_interpolation()
	for data: Dictionary in PARKED:
		var car := SchoolBus.new() if data["kind"] == "bus" else StreetCar.new()
		car.name = "ParkedCar_%s_%d" % [data["kind"], parked.size()]
		car.stays = true
		car.locked = data["kind"] != "bus"
		_put_down(car, data)
		parked.append(car)
		block(car)
		if data.has("keeper"):
			_keepers[car] = data["keeper"]
		if data.get("hazard", false):
			car.signal_to(2)
	mine = MyCar.new()
	mine.name = "MyCar"
	mine.traffic = self
	_put_down(mine, MINE)
	mine.stand()
	line_four = LineFour.attach(self)
	_clock(true)


func _put_down(car: StreetCar, data: Dictionary) -> void:
	car.setup(data["kind"], data["paint"], data["plate"], "", "m", data["dirt"], data.get("option", ""), data.get("rust", 0.0))
	add_child(car)
	car.add_to_group("street_cars")
	if car.locked:
		car.add_to_group(Usable.GROUP)
	var at: Vector3 = data["at"]
	var turn := Basis(Vector3.UP, deg_to_rad(at.z))
	# the place given is the middle of the car, not its axle
	var middle := Vector3(at.x, 0.0, at.y) - turn * Vector3(0, 0, (car.front - car.back) / 2.0)
	middle.y = _ground(at.x, at.y)
	car.transform = Transform3D(turn, middle)
	car.reset_physics_interpolation()


## Nobody plans a way through a car that stands. Returns what WalkMap.unblock wants when it leaves.
func block(car: StreetCar) -> Dictionary:
	var map := WalkMap.walk_map()
	if map == null:
		return {}
	var middle := (car.front - car.back) / 2.0
	return map.block(Transform3D(car.global_basis, car.global_position + car.global_basis.z * middle), Vector2(car.half, (car.front + car.back) / 2.0))


func _ground(x: float, z: float) -> float:
	var q := PhysicsRayQueryParameters3D.create(Vector3(x, 1.0, z), Vector3(x, -4.0, z), 1)
	var cars: Array[RID] = []
	for car: StreetCar in get_tree().get_nodes_in_group("street_cars"):
		cars.append(car.get_rid())
	q.exclude = cars
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	return (hit["position"] as Vector3).y if hit else -0.53


func _set_down(d: Drive) -> void:
	var r := routes[d.leg]
	var here := r.point(d.s)
	var turn := Basis(Vector3.UP, r.angle(d.s))
	# the front axle may stand on other ground than the rear
	d.car.transform = Transform3D(turn, here)


## Lamps with the dark, the fog and the rain; at night one stays at home.
func _clock(at_once := false) -> void:
	var main := get_tree().current_scene
	var presets := main.get_node_or_null("LightingPresets") if main else null
	var hours: float = presets.get("time_hours") if presets else 12.0
	var clear: bool = presets == null or String(presets.get("weather")) in ["clear", "normal", "windy"]
	var dark := hours < 7.0 or hours > 17.5
	var day := hours >= 6.0 and hours < 21.0
	var cam := get_viewport().get_camera_3d()
	if line_four and not at_once:
		line_four.watch(0.7, hours)
	for d in drives:
		if d.car.lamps_on != (dark or not clear):
			d.car.set_lamps(dark or not clear)
		var rest := not day and not d.night
		if rest == d.resting:
			continue
		var seen := cam and cam.global_position.distance_to(d.car.global_position) < 90.0 \
				and cam.is_position_in_frustum(d.car.global_position + Vector3.UP)
		if at_once or not seen:
			if not rest and _others_near(d, 9.0):
				continue                       # someone is standing where it would come back
			d.resting = rest
			d.car.visible = not rest
			d.car.process_mode = Node.PROCESS_MODE_DISABLED if rest else Node.PROCESS_MODE_INHERIT
	var folk := world.get_node_or_null("Townsfolk") as Townsfolk
	for car: StreetCar in _keepers:
		var keeper := folk.person(_keepers[car]) if folk else null
		car.set_beacons(keeper != null and keeper.visible and (dark or not clear) and keeper.position.distance_to(car.global_position) < 45.0)
	# rain and snow: slower, and more road to stop on
	var c := Climate.current
	care = 1.0 - 0.18 * c.rain - 0.38 * maxf(c.snow, c.snowing * 0.5) if c else 1.0
	grip = 1.0 - 0.2 * c.wet - 0.45 * c.snow if c else 1.0


func _others_near(d: Drive, metres: float) -> bool:
	for o in everyone:
		if o != d and not o.resting and o.car.global_position.distance_to(d.car.global_position) < metres:
			return true
	return false


## The horn gets whoever dreams in the road out of it: a rabbit, the dog, a neighbour.
func _shoo(car: StreetCar) -> void:
	var nose := car.global_transform * Vector3(0, 0, car.front)
	for a in get_tree().get_nodes_in_group("animals"):
		if a is Animal and a.visible and a.position.distance_to(nose) < 7.0:
			a.startle(car.global_position)
	for p in get_tree().get_nodes_in_group("townsfolk"):
		if p is Townsperson and p.visible and p.position.distance_to(nose) < 3.5 and absf(car.to_local(p.position).x) < car.half + 0.5:
			p.jump_aside(car)


## Somebody leans on the horn: those near by look up, and have something to say about it.
func honked(car: StreetCar) -> void:
	var folk := world.get_node_or_null("Townsfolk") as Townsfolk
	if folk:
		folk.horn_near(car)


## A car that will be at this point of the road in a moment.
func coming(at: Vector3) -> StreetCar:
	for d in everyone:
		if d.resting or absf(d.v) < 0.6:
			continue
		var to := at - d.car.global_position
		to.y = 0.0
		var gap := to.length()
		if gap < 5.0 + absf(d.v) * 2.4 and (to / maxf(gap, 0.1)).dot(d.car.global_basis.z * signf(d.car.speed)) > 0.45:
			return d.car
	return null


## The car that somebody runs into on the way from one place to the other, `room` metres round it included.
func across(from: Vector3, to: Vector3, room := 0.3, but: StreetCar = null) -> Drive:
	for d in everyone:
		if d.resting or not d.car.visible or d.car == but:
			continue
		var c := d.car
		var near := c.front + c.back + 2.0
		if Geometry3D.get_closest_point_to_segment(c.global_position, from, to).distance_squared_to(c.global_position) > near * near:
			continue
		var back := c.global_transform.affine_inverse()
		var a := back * from
		var b := back * to
		var body := outline(c)
		var here := Vector2(a.x, a.z)
		if body.has_point(here):
			continue                                 # too late: beside() puts them out
		if not span(here, Vector2(b.x, b.z), body.grow(room if not body.grow(room).has_point(here) else 0.05)).is_empty():
			return d
	return null


## What a car covers, in its own axes: x across, y along.
static func outline(c: StreetCar) -> Rect2:
	return Rect2(-c.half, -c.back, c.half * 2.0, c.front + c.back)


## From where to where (0 to 1) the way from a to b lies in the box; empty if it misses it.
static func span(a: Vector2, b: Vector2, box: Rect2) -> PackedFloat32Array:
	var from := 0.0
	var to := 1.0
	var d := b - a
	for i in 2:
		if absf(d[i]) < 0.0001:
			if a[i] < box.position[i] or a[i] > box.end[i]:
				return PackedFloat32Array()
			continue
		var u := (box.position[i] - a[i]) / d[i]
		var w := (box.end[i] - a[i]) / d[i]
		from = maxf(from, minf(u, w))
		to = minf(to, maxf(u, w))
		if from > to:
			return PackedFloat32Array()
	return PackedFloat32Array([from, to])


## The same place, or the nearest one beside the car that is there.
func beside(at: Vector3, room := 0.15) -> Vector3:
	for d in everyone:
		if d.resting or not d.car.visible:
			continue
		var c := d.car
		var near := c.front + c.back
		if at.distance_squared_to(c.global_position) > near * near or absf(at.y - c.global_position.y) > 1.2:
			continue
		var off := c.global_transform.affine_inverse() * at
		var box := outline(c).grow(room)
		if not box.has_point(Vector2(off.x, off.z)):
			continue
		var aside := box.end.x - absf(off.x)
		var fore := box.end.y - off.z
		var aft := off.z - box.position.y
		if aside <= minf(fore, aft):
			off.x = box.end.x * (1.0 if off.x >= 0.0 else -1.0)
		else:
			off.z = box.end.y if fore < aft else box.position.y
		var out := c.global_transform * off
		return Vector3(out.x, at.y, out.z)
	return at


# --- Driving --------------------------------------------------------------------------

func _in_zone(d: Drive, zone: String) -> bool:
	if d.resting:
		return false
	if zone == "turn" and d.leg == 1:
		return true
	if zone == "turn" and d.leg == 0 and d.s < 16.0:
		return true                            # not clear of the junction yet
	var z: Array = zones[zone]
	return d.leg == z[0] and d.s > z[1] and d.s < z[2]


func _taken(d: Drive, zone: String) -> bool:
	if turn_taken and zone != "east":
		return true
	for o in drives:
		if o != d and (_in_zone(o, zone) or _claims(o, zone)):
			return true
	return false


## About to drive into that stretch, and too near to stop before it.
func _claims(d: Drive, zone: String) -> bool:
	var z: Array = zones[zone]
	return d.claim == zone and not d.resting and d.leg == z[0] and d.s > z[1] - 25.0 and d.s < z[2]


## Metres the car may still go before it must stand, 1000 when nothing is in its way.
func _room(d: Drive, delta: float) -> float:
	var r := routes[d.leg]
	var room := r.length() - d.s
	var claim := ""
	d.blocker = ""
	if d.leg == 0:
		# the sign at the foot of School Street: stop, look, go
		var to_sign := stop_sign - d.s
		if to_sign >= -0.05:
			if to_sign < 0.35 and d.v < 0.1:
				d.looked += delta
				if d.looked > 1.1:
					d.halted = true
			if not d.halted or _taken(d, "west"):
				room = minf(room, to_sign)
				d.blocker = "sign"
			else:
				claim = "east"
		else:
			d.halted = false
			d.looked = 0.0
		for pair: Array in [["west", "east"], ["turn", "turn"]]:
			var gap: float = zones[pair[0]][1] - d.s
			if gap < -0.05 or gap > 40.0:
				continue
			if _taken(d, pair[1]):
				room = minf(room, gap)
				d.blocker = "one at a time"
			elif pair[0] == "west" and gap < d.v * d.v / (1.7 * BRAKE * grip) + 1.5:
				claim = "west"
	d.claim = claim
	var free := _clear_ahead(d)
	return minf(room, free)


## Something in the strip the car is about to cover?
func _clear_ahead(d: Drive) -> float:
	var r := routes[d.leg]
	var reach := d.v * d.v / (2.0 * BRAKE * grip) + d.v * 0.5 + 3.5
	var things: Array[Vector4] = []            # x, z, radius, 1 = a car, 2 = one that keeps to no route
	var here := d.car.global_position
	var main := get_tree().current_scene
	var player: Node3D = main.get("player") if main and "player" in main else null
	if player and player.is_inside_tree() and player.visible and player.global_position.y < 1.6:
		things.append(Vector4(player.global_position.x, player.global_position.z, 0.45, 0.0))
	for p: Node3D in get_tree().get_nodes_in_group("townsfolk"):
		if p.visible:
			things.append(Vector4(p.global_position.x, p.global_position.z, 0.3, 0.0))
	for a: Node3D in get_tree().get_nodes_in_group("animals"):
		if a.visible and a.global_position.y < 0.0:
			things.append(Vector4(a.global_position.x, a.global_position.z, 0.3, 0.0))
	for o in everyone:
		if o == d or o.resting:
			continue
		var stray := not o in drives
		if stray and d.stuck > 40.0 and _nobody_sees(d.car):
			continue                               # left standing across the road: they do not wait there for ever
		var along := o.car.global_basis.z
		var long := o.car.front + o.car.back - 1.4
		var parts := maxi(3, ceili(long / 1.5) + 1)
		for k in parts:
			var share := k / float(parts - 1)
			var q := o.car.global_position + along * (0.7 - o.car.back + long * (share if parts > 3 else lerpf(0.1, 0.9, share)))
			things.append(Vector4(q.x, q.z, 0.85 if o.car.half < 1.0 else 1.1, 2.0 if stray else 1.0))
	var nose := -d.car.back if r.back else d.car.front
	var behind := 0.6 if not r.back else -0.6
	var best := 1000.0
	for t in things:
		var spot := Vector2(t.x, t.y)
		if Vector2(here.x, here.z).distance_to(spot) > reach + 6.0:
			continue
		var s := d.s
		while s < minf(d.s + reach, r.length()):
			var a := r.angle(s)
			var ahead := Vector2(sin(a), cos(a))
			var at := r.point(s)
			# the last bit of the car behind its bumper, as a box
			var off := spot - (Vector2(at.x, at.z) + ahead * (nose - behind))
			var side := absf(off.dot(Vector2(ahead.y, -ahead.x)))
			if side < d.car.half + t.z + 0.12 and absf(off.dot(ahead)) < 0.6 + t.z:
				if s - d.s < best:
					best = maxf(s - d.s - (1.3 if t.w > 0.5 else 0.7), 0.0)
					d.blocker = "stray" if t.w > 1.5 else ("car" if t.w > 0.5 else "person")
				break
			s += 0.4
	return best


func _nobody_sees(car: StreetCar) -> bool:
	var cam := get_viewport().get_camera_3d()
	return cam == null or cam.global_position.distance_to(car.global_position) > 60.0


func _physics_process(delta: float) -> void:
	_tick -= delta
	if _tick <= 0.0:
		_tick = 0.7
		_clock()
	for d in drives:
		if not d.resting:
			drive(d, delta)


func drive(d: Drive, delta: float) -> void:
	var r := routes[d.leg]
	var room := _room(d, delta)
	var i := clampi(int(d.s / STEP), 0, r.pace.size() - 1)
	var brake := BRAKE * grip
	var want := minf(r.pace[i] * care, sqrt(2.0 * brake * 0.85 * maxf(room - 0.05, 0.0)))
	var hard := d.v * d.v / (2.0 * maxf(room, 0.05)) > brake * 1.3
	var before := d.v
	d.v = move_toward(d.v, want, (PULL * grip if want > d.v else (HARD * grip if hard else brake * 1.15)) * delta)
	if room < 0.06 and d.v < 0.4:
		d.v = 0.0
	d.car.braking = d.v < before - 0.004 or d.v < 0.05
	var step := minf(d.v * delta, maxf(r.length() - d.s, 0.0))
	d.s += step
	d.car.signal_to(r.turn[i])
	d.car.moved(-step if r.back else step, atan(d.car.wheelbase * r.lock[i]), delta)
	if step > 0.0:
		_set_down(d)
	if d.v < 0.05 and d.blocker in ["person", "stray"]:
		d.stuck += delta
		if d.stuck > d.next_honk:
			d.car.honk()
			_shoo(d.car)
			d.next_honk = d.stuck + _rng.randf_range(4.0, 8.0)
	elif d.v > 0.5:
		d.stuck = 0.0
		d.next_honk = 2.5
	# the end of a leg: stand, change gear, go the other way
	if d.s >= r.length() - 0.08 and d.v < 0.15:
		d.wait += delta
		d.car.braking = true
		if d.wait > (1.3 if d.leg == 0 else 0.9):
			d.wait = 0.0
			d.v = 0.0
			d.s = 0.0
			d.leg = 1 - d.leg
			if d.leg == 0:
				laps += 1
