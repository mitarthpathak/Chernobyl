class_name StreetTraffic
extends Node3D
## The few cars still moving in Chernobyl (town.gd adds this once the town is built).
##
## East of number 14 a fallen tree closes Ashgrove, and Mill Road is coned off,
## so there is one way round: down School Street, along Ashgrove, nose into Mill
## Road, back out, then west past the market square, up Orchard Road and home by
## Garden Lane. Everybody drives that round, on the right.
##
## The line below is where the rear axle goes; its corners are rounded so that
## a car can really follow it. Speed comes from the bends. In two places the
## street is too narrow for two: those stretches are taken one at a time.
## Drivers brake for the player, for people and for each other, and honk at
## whoever stays in the road.

# x, z, and the radius the corner is rounded to
const FORWARD := [
	[12.0, 12.5, 0], [-15.0, 12.4, 14], [-22.0, 14.7, 14], [-32.5, 14.7, 14], [-39.5, 12.8, 14],
	[-75.4, 12.8, 5.5], [-75.4, -25.4, 5.5], [-41.1, -25.4, 5.2], [-41.1, 16.5, 7.0],
	[-13.0, 16.5, 20], [-6.0, 15.5, 20], [3.2, 15.5, 5.5], [3.2, 27.0, 0]]
const BACKWARD := [[3.2, 27.0, 0], [3.2, 12.5, 6.2], [12.0, 12.5, 0]]
const STEP := 0.25                   # metres between the points of a route
const CRUISE := 8.0                  # m/s, about 18 mph
const REVERSE := 1.7
const SIDEWAYS := 1.9                # m/s2 a relaxed driver takes in a bend
const PULL := 1.5
const BRAKE := 2.2
const HARD := 7.5

const CARS := [
	{"kind": "sedan", "paint": Color(0.085, 0.13, 0.20), "plate": 0, "who": "glen", "sex": "m", "from": 0.10, "night": true},
	{"kind": "wagon", "paint": Color(0.20, 0.035, 0.035), "plate": 1, "who": "joan", "sex": "f", "from": 0.45},
	{"kind": "pickup", "paint": Color(0.36, 0.35, 0.31), "plate": 2, "who": "paul", "sex": "m", "from": 0.72, "night": true},
]
# x, z, heading in degrees (0 = +z, south)
const PARKED := [
	{"kind": "pickup", "paint": Color(0.05, 0.115, 0.08), "plate": 3, "at": Vector3(-3.4, -27.2, -90.0), "dirt": 1.0},     # Hank's
	{"kind": "sedan", "paint": Color(0.42, 0.40, 0.35), "plate": 1, "at": Vector3(10.1, 53.6, 180.0), "dirt": 0.8},        # at the pumps
	{"kind": "wagon", "paint": Color(0.10, 0.16, 0.19), "plate": 0, "at": Vector3(-42.55, 30.0, 0.0), "dirt": 0.9},         # by the school
]

class Route:
	var at := PackedVector3Array()
	var heading := PackedFloat32Array()      # of the car, not of the travel
	var lock := PackedFloat32Array()         # 1 / radius, + to the left
	var pace := PackedFloat32Array()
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

var world: Node3D
var routes: Array[Route] = []
var drives: Array[Drive] = []
var parked: Array[StreetCar] = []
var stop_sign := 0.0                 # on leg 0: School Street meets Ashgrove
var zones := {}                      # name -> [leg, from, to]
var laps := 0
var _tick := 0.0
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
	# nobody brakes later than they must
	for i in range(n - 2, -1, -1):
		out.pace[i] = minf(out.pace[i], sqrt(out.pace[i + 1] ** 2 + 2.0 * BRAKE * 0.7 * STEP))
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
		_set_down(d)
		car.reset_physics_interpolation()
	for data: Dictionary in PARKED:
		var car := StreetCar.new()
		car.name = "ParkedCar_%s_%d" % [data["kind"], parked.size()]
		car.setup(data["kind"], data["paint"], data["plate"], "", "m", data["dirt"])
		add_child(car)
		car.add_to_group("street_cars")
		var at: Vector3 = data["at"]
		var turn := Basis(Vector3.UP, deg_to_rad(at.z))
		# the place given is the middle of the car, not its axle
		var middle := Vector3(at.x, 0.0, at.y) - turn * Vector3(0, 0, (car.front - car.back) / 2.0)
		middle.y = _ground(at.x, at.y)
		car.transform = Transform3D(turn, middle)
		car.reset_physics_interpolation()
		parked.append(car)
	_clock(true)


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


func _others_near(d: Drive, metres: float) -> bool:
	for o in drives:
		if o != d and not o.resting and o.car.global_position.distance_to(d.car.global_position) < metres:
			return true
	return false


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
	for o in drives:
		if o != d and _in_zone(o, zone):
			return true
	return false


## Metres the car may still go before it must stand, 1000 when nothing is in its way.
func _room(d: Drive, delta: float) -> float:
	var r := routes[d.leg]
	var room := r.length() - d.s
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
			d.halted = false
			d.looked = 0.0
		for pair: Array in [["west", "east"], ["turn", "turn"]]:
			var gap: float = zones[pair[0]][1] - d.s
			if gap >= -0.05 and gap < 40.0 and _taken(d, pair[1]):
				room = minf(room, gap)
				d.blocker = "one at a time"
	var free := _clear_ahead(d)
	return minf(room, free)


## Something in the strip the car is about to cover?
func _clear_ahead(d: Drive) -> float:
	var r := routes[d.leg]
	var reach := d.v * d.v / (2.0 * BRAKE) + d.v * 0.5 + 3.5
	var things: Array[Vector4] = []            # x, z, radius, 1 = a car
	var here := d.car.global_position
	var main := get_tree().current_scene
	var player: Node3D = main.get("player") if main and "player" in main else null
	if player and player.is_inside_tree() and player.global_position.y < 1.6:
		things.append(Vector4(player.global_position.x, player.global_position.z, 0.45, 0.0))
	for p: Node3D in get_tree().get_nodes_in_group("townsfolk"):
		if p.visible:
			things.append(Vector4(p.global_position.x, p.global_position.z, 0.3, 0.0))
	for a: Node3D in get_tree().get_nodes_in_group("animals"):
		if a.visible and a.global_position.y < 0.0:
			things.append(Vector4(a.global_position.x, a.global_position.z, 0.3, 0.0))
	for o in drives:
		if o == d or o.resting:
			continue
		var along := o.car.global_basis.z
		for part: float in [0.1, 0.5, 0.9]:
			var q := o.car.global_position + along * lerpf(-o.car.back + 0.7, o.car.front - 0.7, part)
			things.append(Vector4(q.x, q.z, 0.85, 1.0))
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
					d.blocker = "car" if t.w > 0.5 else "person"
				break
			s += 0.4
	return best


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
	var want := minf(r.pace[i], sqrt(2.0 * BRAKE * 0.85 * maxf(room - 0.05, 0.0)))
	var hard := d.v * d.v / (2.0 * maxf(room, 0.05)) > BRAKE * 1.3
	var before := d.v
	d.v = move_toward(d.v, want, (PULL if want > d.v else (HARD if hard else BRAKE * 1.15)) * delta)
	if room < 0.06 and d.v < 0.4:
		d.v = 0.0
	d.car.braking = d.v < before - 0.004 or d.v < 0.05
	var step := minf(d.v * delta, maxf(r.length() - d.s, 0.0))
	d.s += step
	d.car.moved(-step if r.back else step, atan(d.car.wheelbase * r.lock[i]), delta)
	if step > 0.0:
		_set_down(d)
	if d.v < 0.05 and d.blocker == "person":
		d.stuck += delta
		if d.stuck > d.next_honk:
			d.car.honk()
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
