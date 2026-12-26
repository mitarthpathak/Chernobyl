class_name Townsperson
extends AnimatableBody3D
## One of the people of Chernobyl: where they go and what they do there.
##
## Everybody has a day (town_cast.gd): from which hour on they are where, and
## what they do. They find their way by the town's walk map, wait at the kerb
## for a car, step round each other and round a player who stands in the way,
## sit down on benches, carry what they need. In the rain they put up an
## umbrella or look for a roof. They stop for a word (talk.gd). At a shot they
## get down or run for it. Their looks are PersonBody's business.

const LAYER := 16                    # stops the player; rays for the ground, the camera and shots pass
const TURN := 3.4                    # radians a second, while walking
const NOTICE := 5.5
const SIT_BACK := 0.05               # how far the hips may miss the middle of a seat
const PAUSE := ["look", "breathe", "idle_b"]
const TALKS := ["talk", "talk_b", "talk_c", "talk_d"]

var spec := {}
var who := ""
var folk: Townsfolk
var body: PersonBody
var state := "stand"                 # stand, turn, walk, run, wait, sit_down, sit, sit_up, duck, up, chat, home
var stops: Array = []                # of this part of the day
var stop := {}
var partner: Townsperson
var speaking := false                # to the partner
var chatting := false                # with the player
var out := true                      # they should be about at this hour

var _rng := RandomNumberGenerator.new()
var _which := 0                      # stop
var _path := PackedVector3Array()
var _next := 1
var _pace := 1.1
var _speed := 0.0
var _yaw := 0.0
var _ground := 0.0
var _timer := 0.0                    # until they leave the stop
var _clip_time := 0.0                # until they do something else there
var _blocked := 0.0
var _dodge := 0.0
var _look := 0.0                      # until they look for a car in the way again
var _car: Node3D                     # they wait for
var _scare := 0.0
var _fled := false                   # running to a place that is none of their stops
var _aside := false                  # and only out of a car's way
var _aimed := 0.0                    # somebody points a gun at them
var _after := ""                     # what follows a turn
var _turn_from := 0.0
var _turn_by := 0.0
var _stood := Vector3.ZERO           # before sitting down
var _roof := Vector3.INF             # where they wait for the rain to stop
var _stare := 0.0                    # nobody looks at a stranger for ever
var _stride := 0.0
var _leg := 0
var _late := 0.0
var _feet: AudioStreamPlayer3D
var _voice: AudioStreamPlayer3D
var _stroke := -1
var _page := 6.0
var _shape: CollisionShape3D
var _beam: SpotLight3D


func setup(data: Dictionary, townsfolk: Townsfolk) -> void:
	spec = data
	folk = townsfolk
	who = String(data["who"])
	name = who
	_rng.seed = hash(who)
	collision_layer = LAYER
	collision_mask = 0
	sync_to_physics = false
	add_to_group("townsfolk")
	add_to_group(Usable.GROUP)
	_shape = CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.27
	capsule.height = 1.78
	_shape.shape = capsule
	_shape.position.y = 0.89
	add_child(_shape)
	body = PersonBody.make(who, data["sex"])
	add_child(body)
	_feet = _speaker(2.2, 22.0, -9.0, 0.05)
	_voice = _speaker(2.6, 30.0, -4.0, 1.5)


func _speaker(size: float, far: float, db: float, height: float) -> AudioStreamPlayer3D:
	var a := AudioStreamPlayer3D.new()
	a.unit_size = size
	a.max_distance = far
	a.volume_db = db
	a.position.y = height
	add_child(a)
	return a


# --- The day --------------------------------------------------------------------

## The stops for an hour of the day.
func plan(hour: float) -> Array:
	var day: Array = spec["day"]
	if spec.has("toby") and Talk.has_told(who, "toby"):
		day = spec["toby"]
	var now: Array = day[-1]
	for part: Array in day:
		if hour >= float(part[0]):
			now = part
	return now[1]


## See what the hour asks for. `at_once`: do not walk there, be there.
func look_at_clock(hour: float, at_once: bool) -> void:
	var now := plan(hour)
	if is_same(now, stops) and not at_once:
		if out and not visible and not folk.seen(_door()):
			_appear()
		return
	var fresh := not is_same(now, stops)
	stops = now
	out = not now.is_empty()
	if at_once:
		_roof = Vector3.INF
		_scare = 0.0
		if out:
			be_there(_rng.randi() % mini(now.size(), 2) if fresh else _which % now.size())
		else:
			_vanish()
	elif not out:
		if visible:
			_leave_seat(_go_home)
	elif visible and state != "home":
		_leave_seat(go.bind(0))
	elif not folk.seen(_door()):
		_appear()


func _door() -> Vector3:
	var d: Vector2 = spec.get("home", TownCast.OUT_WEST)
	if d == TownCast.OUT_WEST:
		d += TownCast.ABREAST[get_index() % TownCast.ABREAST.size()]
	return Vector3(d.x, folk.level(d.x, d.y), d.y)


func _appear() -> void:
	if folk.people.any(func(p: Townsperson) -> bool: return p != self and p.visible and p.position.distance_to(_door()) < 0.8):
		return                                       # one after the other
	position = _door()
	_ground = position.y
	_show_up(true)
	state = "stand"
	go(0)


func _show_up(on: bool) -> void:
	if on and not visible:
		_dress(Climate.current)
	visible = on
	_shape.set_deferred("disabled", not on)
	if not on:
		if partner:
			partner = null
		chatting = false
		speaking = false


func _vanish() -> void:
	state = "home"
	body.drop()
	_show_up(false)


func _go_home() -> void:
	partner = null
	_set_stop({"at": spec.get("home", TownCast.OUT_WEST), "do": ["idle", "look"], "home": true})
	_set_off(_door())


## Stand (or sit) at a stop right away, as if they had been there all the time.
func be_there(which: int) -> void:
	_which = which
	_set_stop(stops[which])
	var p: Vector2 = stop["at"]
	_yaw = _facing()
	_speed = 0.0
	_show_up(true)
	if stop.has("sit"):
		var front := _front(stop)
		_ground = folk.ground(front.x, front.z)
		_stood = Vector3(front.x, _ground, front.z)
		position = Vector3(p.x, _ground - _sink(), p.y)
		state = "sit"
		_pick_clip(0.0)
	else:
		_ground = folk.ground(p.x, p.y)
		position = Vector3(p.x, _ground, p.y)
		state = "stand"
		if stop.has("pass"):
			go((which + 1) % stops.size())
		else:
			_pick_clip(0.0)
	body.player.seek(_rng.randf() * body.length() * 0.8)
	body.player.advance(0.0)
	_stay()
	rotation.y = _yaw
	_take(stop.get("hold", ""), true)
	reset_physics_interpolation()


func _stay() -> void:
	var span: Array = stop.get("stay", [INF, INF])
	_timer = _rng.randf_range(span[0], span[1]) if span[0] != INF else INF


func _set_stop(s: Dictionary) -> void:
	stop = s
	partner = null
	speaking = false
	if s.has("with"):
		partner = folk.person(s["with"])


## How high the ground is where they stand, or where their feet are when they sit.
func ground_level() -> float:
	return _ground


## What the hands hold from now on, "" for nothing.
func _take(thing: String, at_once := false) -> void:
	var climate := Climate.current
	for h in body.holds:
		if h.thing != thing and h.thing != "umbrella":
			h.wanted = false
	if thing and not _no_hand_for(thing):
		body.hold(thing, Color.WHITE, at_once)
	elif thing.is_empty() and not _under_umbrella() and spec.get("cold", false) and climate and climate.temperature < 8.0 and not stop.has("sit"):
		body.hold("pockets", Color.WHITE, at_once)
	_light_torch(thing.is_empty() and spec.get("torch", false) and not folk.is_day())


func _under_umbrella() -> bool:
	var h := body.holding("umbrella")
	return h != null and h.wanted


## The left hand has the umbrella: no broom, no clipboard.
func _no_hand_for(thing: String) -> bool:
	return _under_umbrella() and PersonBody.HOLDS.has(thing) and "L" in String(PersonBody.HOLDS[thing]["arms"])


func _light_torch(on: bool) -> void:
	if on:
		body.drop("pockets")
		var t := body.hold("torch")
		if _beam == null:
			_beam = SpotLight3D.new()
			_beam.light_color = Color(1.0, 0.93, 0.80)
			_beam.light_energy = 2.6
			_beam.spot_range = 15.0
			_beam.spot_angle = 21.0
			_beam.spot_angle_attenuation = 1.4
			_beam.light_volumetric_fog_energy = 1.6
			_beam.distance_fade_enabled = true
			_beam.distance_fade_begin = 45.0
			_beam.distance_fade_length = 12.0
		if _beam.get_parent() != t:
			if _beam.get_parent():
				_beam.get_parent().remove_child(_beam)
			t.add_child(_beam)
			_beam.position = Vector3(0, 0.15, 0)              # the head of the torch, looking along it
			_beam.basis = Basis(Vector3.RIGHT, PI / 2.0)
	elif _beam and body.holding("torch"):
		body.drop("torch")


# --- Getting about --------------------------------------------------------------

func _heading(d: Vector3) -> float:
	return atan2(d.x, d.z)


func _facing() -> float:
	if partner:
		var p: Vector2 = stop["at"]
		var q: Vector2 = partner.stop.get("at", p + Vector2(0, 1)) if partner.stop else p + Vector2(0, 1)
		return atan2(q.x - p.x, q.y - p.y) if not q.is_equal_approx(p) else deg_to_rad(stop.get("face", 0.0))
	return deg_to_rad(stop.get("face", rad_to_deg(_yaw)))


## Where to stand before sitting down at a stop, or just the stop.
func _front(s: Dictionary) -> Vector3:
	var p: Vector2 = s["at"]
	if not s.has("sit"):
		return Vector3(p.x, 0.0, p.y)
	var back := float((PersonBody.table(spec["sex"])["sit_down"] as Array)[-1])
	var yaw := deg_to_rad(float(s["face"]))
	return Vector3(p.x + sin(yaw) * back, 0.0, p.y + cos(yaw) * back)


## The clips sit on a chair of 0.48 m; feet stay near the ground on anything a little lower.
func _sink() -> float:
	return clampf((0.48 - float(stop.get("sit", 0.48))) * 0.7, -0.03, 0.04)


## Off to one of the stops of this part of the day.
func go(which: int) -> void:
	if stops.is_empty():
		return
	_which = which % stops.size()
	_set_stop(stops[_which])
	_set_off(_front(stop))


func _set_off(goal: Vector3, running := false) -> void:
	_fled = running
	_aside = false
	_take(stop.get("hold", ""))
	var here := position
	if Vector2(goal.x - here.x, goal.z - here.z).length() < 0.2:
		_arrive()
		return
	_path = folk.way(here, goal)
	_next = 1
	_blocked = 0.0
	var gait := "run" if running else String(spec.get("walk", "walk"))
	_pace = float(PersonBody.table(spec["sex"]).get(gait, 1.2))
	var first := _path[1] - here
	_turn_to(_heading(first), "run" if running else "walk", running)


## Turn on the spot, with the feet, then go on with `then`.
func _turn_to(yaw: float, then: String, quick := false) -> void:
	var by := angle_difference(_yaw, yaw)
	_after = then
	if absf(by) < deg_to_rad(48.0) or quick or _speed > 0.4:
		_set_state(then)
		return
	var clip := ("about_" if absf(by) > deg_to_rad(135.0) else "turn_") + ("left" if by > 0.0 else "right")
	_turn_from = _yaw
	_turn_by = by
	state = "turn"
	body.play(clip, 0.25, 1.15)


func _set_state(s: String) -> void:
	state = s
	if s == "sit_down":
		_stood = position
		body.play("sit_down", 0.3)
	elif s == "stand":
		_pick_clip()


func _arrive() -> void:
	_speed = 0.0
	if _fled:
		_fled = false
		if _aside or _scare <= 0.0:                    # only a car, or it is over: stand and look
			_aside = false
			state = "stand"
			_timer = 3.5
			body.play("look", 0.4)
			_clip_time = 3.0
			_after_scare()
			return
		_set_state("duck")
		body.play("duck", 0.3)
		return
	if _roof != Vector3.INF:
		_turn_to(_yaw + PI, "stand")                  # look out at the rain
		return
	if stop.get("home", false):
		state = "stand"
		_timer = INF
		_pick_clip()
		return
	if stop.has("pass"):
		go(_which + 1)
		return
	_stay()
	_turn_to(_facing(), "sit_down" if stop.has("sit") else "stand")


## Up from the bench first, if they are on one; then `then`.
func _leave_seat(then: Callable) -> void:
	if state == "sit" or state == "sit_down":
		_then = then
		_set_sit_up()
	else:
		then.call()

var _then := Callable()


func _set_sit_up(speed := 1.0) -> void:
	state = "sit_up"
	_take("")
	body.play("sit_up", 0.35, speed)


# --- Tick by tick ----------------------------------------------------------------

func _physics_process(delta: float) -> void:
	if not visible:
		return
	# far from the eye they move in bigger steps
	_late += delta
	var gap := folk.eye.distance_to(position)
	if gap > 40.0 and (Engine.get_physics_frames() + get_index()) % (3 if gap < PersonBody.DRAWN else 6):
		return
	step(_late)
	_late = 0.0


## Too far off to be drawn: their clips stand still there, so nobody must wait for the end of one.
func _undrawn() -> bool:
	return folk.eye.distance_to(position) > PersonBody.DRAWN


## One step of their life, `delta` seconds long.
func step(delta: float) -> void:
	_scare = maxf(_scare - delta, 0.0)
	_aimed = maxf(_aimed - delta, 0.0)
	var guest := folk.guest
	var to_guest := guest - position if guest != Vector3.INF else Vector3(0, 0, 999)
	to_guest.y = 0.0
	match state:
		"walk", "run":
			_walk(delta, to_guest)
		"wait":
			_wait(delta, to_guest)
		"turn":
			_turn(delta)
		"stand":
			_stand(delta)
		"chat":
			_chat(delta, to_guest)
		"sit_down", "sit_up":
			_sitting(delta)
		"sit":
			_sit(delta)
		"duck":
			_speed = 0.0
			if _scare <= 0.0:
				state = "stand"
				_timer = 3.5
				body.play("look", 0.5)
				_clip_time = 3.0
				_after_scare()
		"up":                                             # hands up
			_speed = 0.0
			_yaw = _toward(_yaw, _heading(to_guest), 2.5 * delta)
			if _aimed <= 0.0:
				body.drop("up")
				state = "stand"
				body.play("nervous", 0.6)
				_clip_time = 5.0
				_timer = minf(_timer, 5.0) if stops.size() > 1 else _timer
	if state != "sit" and state != "sit_down" and state != "sit_up":
		if (Engine.get_physics_frames() + get_index()) % 5 == 0 or delta > 0.03:
			_ground = folk.ground_near(position, _ground)
		position.y = move_toward(position.y, _ground, maxf(0.25, absf(position.y - _ground) * 7.0) * delta)
	rotation.y = _yaw


func _toward(from: float, to: float, most: float) -> float:
	return from + clampf(angle_difference(from, to), -most, most)


func _walk(delta: float, to_guest: Vector3) -> void:
	if state == "run" and _scare <= 0.0:
		state = "walk"
		_pace = float(PersonBody.table(spec["sex"]).get(spec.get("walk", "walk"), 1.2))
	if _next >= _path.size():
		_arrive()
		return
	var last := _next == _path.size() - 1
	var to := _path[_next] - position
	to.y = 0.0
	var left := to.length()
	if left < (0.07 if last else 0.38):
		if last:
			_arrive()
			return
		_next += 1
		to = _path[_next] - position
		to.y = 0.0
		left = to.length()
		last = _next == _path.size() - 1
	var ahead := to / maxf(left, 0.001)
	if chatting:
		state = "chat"
		return
	# somebody or something in the way?
	if state == "walk" and _in_way(to_guest, ahead, left):
		state = "wait"
		_car = null
		_blocked = 0.0
		return
	if state == "walk" and folk.is_road_ahead(position, ahead):
		var car := folk.car_coming(position + ahead * 1.2)
		if car:
			state = "wait"
			_car = car
			_blocked = 0.0
			return
	_look -= delta
	if _look <= 0.0:
		_look = 0.2
		var d := folk.car_across(position, ahead, minf(left, 1.6))
		if d:
			if absf(d.v) < 0.25 and _round_car(d.car):
				return
			if state == "walk":
				state = "wait"
				_car = d.car
				_blocked = 0.0
				return
	_dodge = lerpf(_dodge, folk.dodge(self, ahead), 1.0 - exp(-4.0 * delta))
	var turn := angle_difference(_yaw, _heading(to) + _dodge)
	_yaw += clampf(turn, -TURN * delta, TURN * delta)
	var hurry := folk.hurry(self)
	var want := _pace * hurry * clampf(1.4 - absf(turn), 0.12, 1.0)
	if last and not stop.has("pass"):
		want = minf(want, sqrt(2.0 * 1.1 * left) + 0.12)
	_speed = move_toward(_speed, want, (2.0 if want > _speed else 2.8) * delta)
	var way := Vector3(sin(_yaw), 0.0, cos(_yaw))
	if last and left < 0.5:
		way = ahead                                          # the last steps go exactly there
	var step_ := minf(_speed * delta, left)
	position = folk.beside_cars(position + way * step_)
	_tread(step_)
	var gait := "run" if state == "run" else String(spec.get("walk", "walk"))
	if state == "walk" and hurry > 1.2:
		gait = "walk_fast"
	var usual := float(PersonBody.table(spec["sex"]).get(gait, 1.2))
	body.play(gait, 0.35, clampf(_speed / usual, 0.55, 1.35))


## Does the player stand on the next piece of the way?
func _in_way(to_guest: Vector3, ahead: Vector3, left: float) -> bool:
	var along := to_guest.dot(ahead)
	if along < 0.05 or to_guest.length() > 1.4:
		return false
	return (to_guest - ahead * minf(along, left)).length() < 0.62


func _wait(delta: float, to_guest: Vector3) -> void:
	_speed = move_toward(_speed, 0.0, 4.0 * delta)
	_blocked += delta
	body.play("idle", 0.3)
	var ahead := (_path[mini(_next, _path.size() - 1)] - position)
	ahead.y = 0.0
	var left := ahead.length()
	if _car:
		var on := ahead / maxf(left, 0.01)
		var d := folk.car_across(position, on, minf(left, 1.6))
		if d and absf(d.v) < 0.25 and _blocked > 0.7 and _round_car(d.car):
			state = "walk"
			_car = null
		elif _blocked > 9.0 or not is_instance_valid(_car) or (d == null and folk.car_coming(position + on * 1.2) == null):
			state = "walk"
			_car = null
		return
	_yaw = _toward(_yaw, _heading(to_guest), 1.4 * delta)
	if chatting:
		state = "chat"
	elif _blocked > 0.5 and not _in_way(to_guest * 0.85, ahead / maxf(left, 0.01), left):
		state = "walk"
	elif _blocked > 1.7 and _next == _path.size() - 1 and (to_guest - ahead).length() < 0.75:
		_path.clear()                                       # they stand where this one wanted to: then here
		_stay()
		state = "stand"
		_pick_clip()
	elif _blocked > 1.7 and _step_round(to_guest):
		if _rng.randf() < 0.7:
			Talk.remark(self, "in_way")
		state = "walk"
	elif _blocked > 7.0:                                    # no way past: then the other way round
		_blocked = 0.0
		if stops.size() > 1:
			go(_which + stops.size() - 1)
		else:
			state = "walk"


## Two more corners in the path, round whoever stands there.
func _step_round(to_guest: Vector3) -> bool:
	var goal := _path[mini(_next, _path.size() - 1)]
	var ahead := goal - position
	ahead.y = 0.0
	ahead = ahead.normalized()
	var side := Vector3(-ahead.z, 0.0, ahead.x)                # to the right
	var them := position + to_guest
	for s: float in ([1.0, -1.0] if to_guest.dot(side) < 0.1 else [-1.0, 1.0]):
		var a := them + side * s * 0.95 - ahead * 0.15
		var b := them + side * s * 0.80 + ahead * 0.9
		if folk.map.clear(position, a) and folk.map.clear(a, b):
			while _next < _path.size() - 1 and Vector2(_path[_next].x - them.x, _path[_next].z - them.z).length() < 1.7:
				_path.remove_at(_next)                       # that corner lies behind by then
			_path.insert(_next, Vector3(b.x, 0, b.z))
			_path.insert(_next, Vector3(a.x, 0, a.z))
			return true
	return false


## Round a car that stands in the way, by its corners, on the shorter side of it; and on where they were going.
func _round_car(car: StreetCar) -> bool:
	var back := car.global_transform.affine_inverse()
	var box := StreetTraffic.outline(car).grow(0.3)
	var here := _flat(back * position)
	var k := _next                                            # the first corner of their way that is past the car
	while k < _path.size() - 1 and box.has_point(_flat(back * Vector3(_path[k].x, car.global_position.y, _path[k].z))):
		k += 1
	var goal := _flat(back * Vector3(_path[k].x, car.global_position.y, _path[k].z))
	if box.has_point(goal):
		return false                                      # it stands where they want to stand
	var through := StreetTraffic.span(here, goal, box)
	if through.is_empty():
		return false
	var again := here.lerp(goal, through[1])
	again += (goal - again).limit_length(0.4)
	var solid := StreetTraffic.outline(car).grow(0.1)
	var ring := StreetTraffic.outline(car).grow(0.55)
	var corners := [ring.end, Vector2(ring.position.x, ring.end.y), ring.position, Vector2(ring.end.x, ring.position.y)]
	var best := INF
	var round_ := PackedVector3Array()
	for first in 4:
		for turn: int in [1, -1]:
			var from := here
			var long := 0.0
			var way := PackedVector3Array()
			for n in 3:
				var c: Vector2 = corners[posmod(first + turn * n, 4)]
				if not StreetTraffic.span(from, c, solid).is_empty():
					break
				long += from.distance_to(c)
				from = c
				way.append(car.global_transform * Vector3(c.x, 0.0, c.y))
				if StreetTraffic.span(c, again, solid).is_empty():
					long += c.distance_to(again)
					way.append(car.global_transform * Vector3(again.x, 0.0, again.y))
					if long < best and _open_way(way, car):
						best = long
						round_ = way
					break
	if round_.is_empty():
		return false
	for i in k - _next:
		_path.remove_at(_next)
	for i in range(round_.size() - 1, -1, -1):
		_path.insert(_next, round_[i])
	return true


static func _flat(p: Vector3) -> Vector2:
	return Vector2(p.x, p.z)


func _open_way(way: PackedVector3Array, round_what: StreetCar) -> bool:
	var from := position
	for p in way:
		if not folk.map.clear(from, p) or not folk.free_of_cars(from, p, round_what):
			return false
		from = p
	return true


func _turn(_delta: float) -> void:
	_speed = 0.0
	var turned: Array = PersonBody.table(spec["sex"])[body.clip]
	var at := clampf(body.time() * 15.0, 0.0, turned.size() - 1.0)
	var i := int(at)
	var now := lerpf(float(turned[i]), float(turned[mini(i + 1, turned.size() - 1)]), at - i)
	var share := clampf(now / float(turned[-1]), 0.0, 1.0)
	_yaw = _turn_from + _turn_by * share
	if share > 0.985 or body.over() or _undrawn():
		_yaw = _turn_from + _turn_by
		_set_state(_after)


func _stand(delta: float) -> void:
	_speed = 0.0
	if chatting:
		state = "chat"
		return
	_timer -= delta
	_clip_time -= delta
	if partner and partner.visible and partner.state == "stand" and _roof == Vector3.INF:
		_yaw = _toward(_yaw, _heading(partner.position - position), 0.9 * delta)
		_converse()
	else:
		if _roof == Vector3.INF and stop and not stop.get("home", false) and _scare <= 0.0:
			_yaw = _toward(_yaw, _facing(), 0.7 * delta)
		if body.over() or _clip_time <= 0.0:
			_pick_clip()
	if stop.get("home", false):
		if not folk.seen(position):
			_vanish()
	elif _timer <= 0.0 and stops.size() > 1 and _roof == Vector3.INF:
		go(_which + 1)


## Something to do while they are here.
func _pick_clip(blend := 0.6) -> void:
	var from: Array = stop.get("do", PAUSE) if _roof == Vector3.INF else ["idle_b", "wait", "look", "breathe"]
	if partner:
		from = ["listen"]
	if (stop.has("sit") and state != "sit") or _no_hand_for(stop.get("hold", "")):
		from = PAUSE if state != "sit" else ["sit", "sit_b"]
	var clip: String = from[_rng.randi() % from.size()]
	if clip == body.clip and from.size() > 1:
		clip = from[(from.find(clip) + 1) % from.size()]
	var mine: Array = PersonBody.HOLDS.get(stop.get("hold", ""), {}).get("own", [])
	if clip in PersonBody.ONCE and not clip in mine and not body.clip in PersonBody.ONCE and _rng.randf() < 0.4 and body.clip:
		clip = "sit" if state == "sit" else "idle"         # a while of nothing in between
	body.play(clip, blend)
	_clip_time = INF if clip in PersonBody.ONCE else _rng.randf_range(7.0, 15.0)
	if clip in mine and not clip in PersonBody.ONCE:
		_clip_time = _rng.randf_range(16.0, 40.0)
	if clip == "cough" or (clip == "yawn" and _rng.randf() < 0.5):
		folk.sound(_voice, "%s_%s" % [clip, spec["sex"]], 0.35 if clip == "cough" else 0.9)


## Two who talk to each other. Now and then there is something to overhear (talk.gd).
func _converse() -> void:
	if Talk.current and Talk.current.runs_between(self, partner):
		return
	if speaking:
		if not body.clip in TALKS and body.clip != "slur":
			body.play(TALKS[_rng.randi() % 4], 0.6)
			body.speak("ba da na lo mi ba, da wo na ta", 2.2)
		elif _clip_time <= 0.0:                             # the turn passes to the other one
			speaking = false
			partner.speaking = true
			partner._clip_time = partner._rng.randf_range(5.0, 11.0)
			partner.body.play(TALKS[partner._rng.randi() % 4], 0.6)
			body.play("nod" if _rng.randf() < 0.45 else "listen", 0.6)
		elif body._words.is_empty():
			body.speak(["la ma do na wi, ta lo na", "do wa ni la, ma to na wa di", "na, so la mi ta wo"][_rng.randi() % 3], _rng.randf_range(1.6, 3.0))
	elif not body.clip in ["listen", "nod"] or body.over():
		body.play("listen", 0.6)
		if not partner.speaking:
			speaking = who < partner.who
			_clip_time = _rng.randf_range(4.0, 9.0)


# --- Sitting ----------------------------------------------------------------------

func _sitting(_delta: float) -> void:
	_speed = 0.0
	var slide: Array = PersonBody.table(spec["sex"])[state]
	var at := clampf(body.time() * 15.0, 0.0, slide.size() - 1.0)
	var i := int(at)
	var now := lerpf(float(slide[i]), float(slide[mini(i + 1, slide.size() - 1)]), at - i)
	var share := clampf(now / float(slide[-1]), 0.0, 1.0) if not _undrawn() else 1.0
	if state == "sit_up":
		share = 1.0 - share
	var p: Vector2 = stop["at"]
	position = Vector3(lerpf(_stood.x, p.x, share), _ground - _sink() * share, lerpf(_stood.z, p.y, share))
	if state == "sit_down":
		_yaw = _toward(_yaw, _facing(), 0.05)
	if not body.over() and at < slide.size() - 4.0 and not _undrawn():
		return
	if state == "sit_down":
		state = "sit"
		_take(stop.get("hold", ""))
		_pick_clip(0.4)
	else:
		position = Vector3(_stood.x, _ground, _stood.z)
		state = "stand"
		body.play("idle", 0.4)
		var then := _then
		_then = Callable()
		if then.is_valid():
			then.call()


func _sit(delta: float) -> void:
	_timer -= delta
	_clip_time -= delta
	if chatting:
		if not body.clip.begins_with("sit"):
			body.play("sit", 0.6)
		return
	if body.over() or _clip_time <= 0.0:
		_pick_clip()
	if _timer <= 0.0 and stops.size() > 1:
		_leave_seat(go.bind(_which + 1))


# --- A word with the player ---------------------------------------------------------

func start_chat() -> void:
	chatting = true
	_blocked = 0.0


func end_chat() -> void:
	chatting = false
	body.hush()
	if state == "chat":
		if _next < _path.size() and _roof == Vector3.INF and position.distance_to(_front(stop)) > 0.8:
			_set_off(_front(stop))
		else:
			state = "stand"
			_turn_to(_facing(), "stand")


func _chat(delta: float, to_guest: Vector3) -> void:
	_speed = move_toward(_speed, 0.0, 4.0 * delta)
	if _speed > 0.05:
		position += Vector3(sin(_yaw), 0, cos(_yaw)) * _speed * delta
		return
	if not chatting:
		end_chat()
		return
	var off := angle_difference(_yaw, _heading(to_guest))
	if absf(off) > deg_to_rad(30.0):
		_yaw = _toward(_yaw, _heading(to_guest), 1.9 * delta)
	if body._words.is_empty() and not body.clip in ["idle", "listen", "nod", "drunk"]:
		body.play("drunk" if who == "hank" else "listen", 0.7)


## A line begins: the hands go with it.
func say(words: String, seconds: float) -> void:
	body.speak(words, seconds)
	if state == "sit":
		return
	if state in ["stand", "chat"]:
		var clip: String = TALKS[_rng.randi() % 4]
		if who == "hank":
			clip = "slur"
		elif who in ["erin", "carol"] and _rng.randf() < 0.6:
			clip = "talk_sad" if _rng.randf() < 0.6 else "talk_nervous"
		elif who == "frank" and _rng.randf() < 0.5:
			clip = "talk_angry"
		if words.length() < 24 and _rng.randf() < 0.5:
			clip = "nod"
		if words.contains("?") and words.length() < 40 and _rng.randf() < 0.4:
			clip = "shrug"
		body.play(clip, 0.5)


## A hand up in passing: hello.
func lift_hand() -> void:
	if state in ["stand", "wait"] and body.holds.is_empty() and body.has("wave"):
		body.play("wave", 0.45)
		_clip_time = INF


func use_hint() -> String:
	if state in ["home", "run", "duck", "up"] or not visible or Talk.current == null:
		return ""
	return Talk.current.hint(self)


func use(_player: Node3D) -> void:
	Talk.current.answer(self)


func use_reach() -> float:
	return 2.3


func use_at() -> Vector3:
	return position + Vector3(0, 0.9, 0)


# --- Fright --------------------------------------------------------------------------

func scare(from: Vector3) -> void:
	var fresh := _scare <= 0.0
	_scare = _rng.randf_range(7.0, 12.0)
	var nerve: String = spec.get("nerve", "duck")
	if nerve == "none" or not fresh:
		return
	Talk.stop_with(self)
	if nerve == "stay":
		_scare = 0.0
		if state in ["stand", "walk", "wait"] and folk.guest != Vector3.INF:
			Talk.remark(self, "shot")
		return
	if state == "sit" or state == "sit_down":
		_then = _bolt.bind(from, nerve)
		_set_sit_up(1.9)
		return
	_bolt(from, nerve)


func _bolt(from: Vector3, nerve: String) -> void:
	if nerve == "run":
		var away := position - from
		away.y = 0.0
		away = away.normalized() if away.length() > 0.2 else Vector3(sin(_yaw), 0, cos(_yaw))
		for turn: float in [0.0, 0.6, -0.6, 1.2, -1.2]:
			var goal: Vector3 = folk.map.near(position + away.rotated(Vector3.UP, turn) * 17.0, 7.0, [WalkMap.PAVED, WalkMap.SOFT, WalkMap.BOARDS], _rng)
			if goal != Vector3.INF and folk.map.path(position, goal).size() > 1:
				state = "stand"
				body.drop()
				_set_off(goal, true)
				return
	state = "duck"
	_speed = 0.0
	for h in body.holds:
		h.wanted = h.thing == "umbrella"
	body.play("duck", 0.25)


## A car comes straight at them: out of its way, at a run, and a word after it.
func jump_aside(car: Node3D) -> void:
	if not state in ["stand", "walk", "wait", "chat", "turn"] or _scare > 0.0:
		return
	var across := car.global_basis.x
	var side := signf((position - car.global_position).dot(across))
	for s: float in [side, -side]:
		var goal := position + across * s * 2.6
		if folk.map.clear(position, goal):
			Talk.stop_with(self)
			_scare = 2.6
			state = "stand"
			_set_off(goal, true)
			_aside = true
			glance(car.global_position + Vector3(0, 1.0, 0))
			Talk.remark(self, "car")
			return


## Something near by makes them look up.
func glance(at: Vector3) -> void:
	_glance = at
	_glancing = _rng.randf_range(1.8, 3.5)

var _glance := Vector3.INF
var _glancing := 0.0


## When it is quiet again they go back to what they did.
func _after_scare() -> void:
	if _front(stop).distance_to(Vector3(position.x, 0.0, position.z)) > 0.6:
		_after = ""
		get_tree().create_timer(3.0, false, true).timeout.connect(func() -> void:
			if state == "stand" and visible and _scare <= 0.0 and out:
				go(_which))
	else:
		_take(stop.get("hold", ""))
		if stop.has("sit"):
			_arrive()


## Somebody points a gun at them.
func aimed_at() -> void:
	var fresh := _aimed <= 0.0 and state != "up"
	_aimed = 1.2
	if not fresh or state in ["run", "duck", "sit_down", "sit_up", "home"]:
		return
	Talk.stop_with(self)
	Talk.remark(self, "gun")
	if state == "sit" or spec.get("nerve", "") == "stay":
		return
	for h in body.holds:
		h.wanted = false
	state = "up"
	body.play("nervous", 0.4)
	body.hold("up")


# --- Weather ----------------------------------------------------------------------------

## Cap, scarf and gloves for the cold, off again when it is mild.
func _dress(climate: Climate) -> void:
	if climate:
		body.wrap_up(climate.feels_like() < (8.5 if body.wrapped else 6.0))


## Townsfolk asks once a second.
func feel_weather(climate: Climate) -> void:
	if not visible or climate == null:
		return
	body.chilly = climate.breath()
	if not folk.seen(position):                      # nobody sees them do it
		_dress(climate)
	if spec.get("cold", false) and state in ["stand", "walk"]:                    # hands in the pockets, or out again
		if climate.temperature < 8.0 and body.holds.is_empty() and stop.get("hold", "") == "":
			body.hold("pockets")
		elif climate.temperature > 10.0:
			body.drop("pockets")
	var dry := folk.map.covered(position.x, position.z)
	var rain := climate.rain
	var up := body.holding("umbrella")
	if rain > 0.12 and not dry and state != "duck" and state != "run":
		if spec.has("umbrella"):
			if up == null or not up.wanted:
				body.drop("pockets")
				for h in body.holds:                             # one hand for the umbrella
					if "L" in String(PersonBody.HOLDS[h.thing]["arms"]) and h.thing != "umbrella":
						h.wanted = false
				body.hold("umbrella", spec["umbrella"])
		elif not spec.get("wet", false) and _roof == Vector3.INF and rain > 0.2 and state in ["stand", "walk", "sit", "wait"] and not chatting:
			var roof := folk.map.shelter(position, 34.0, folk.places_taken(self))
			if roof != Vector3.INF:
				_roof = roof
				_leave_seat(_set_off.bind(roof))
	elif up and up.wanted and (dry or rain < 0.05):
		up.wanted = false
		_take(stop.get("hold", ""))
	if _roof != Vector3.INF and rain < 0.05 and state in ["stand", "walk"] and _rng.randf() < 0.25:
		_roof = Vector3.INF
		go(_which)


## Something far off that everybody hears: they stop and look that way.
func hark(at: Vector3) -> void:
	if state in ["stand", "walk", "wait"] and spec.get("nerve", "") != "none":
		state = "stand"
		_harking = 7.0
		_hark_at = at
		body.play("nervous", 0.8)
		_clip_time = 6.0
		_timer = maxf(minf(_timer, 1e6), 7.0)
		partner = null

var _harking := 0.0
var _hark_at := Vector3.ZERO


# --- What one hears and sees of them -----------------------------------------------------

func _tread(metres: float) -> void:
	_stride += metres
	var pace := 0.62 if _speed < 2.0 else 1.1
	if _stride > pace:
		_stride -= pace
		if folk.eye.distance_squared_to(position) < 484.0:
			folk.footstep(_feet, position, _rng)


func _process(delta: float) -> void:
	if not visible:
		return
	var gap := folk.eye.distance_to(position)
	if gap > PersonBody.DRAWN:
		return
	if gap < 20.0:
		_watch(delta)
		_work_sound(delta)
	body.free = not state in ["run", "duck"]
	body.dozing = state == "duck"
	body.advance(delta, gap)


## The broom and the rake, stroke by stroke; a page that is turned.
func _work_sound(delta: float) -> void:
	var beat: float = PersonBody.BEAT.get(body.clip, 0.0)
	if beat > 0.0:
		var n := int(body.time() / beat)
		if n != _stroke and fposmod(body.time(), beat) < 0.25:
			_stroke = n
			folk.sound(_feet, "rake" if body.clip == "rake" else "broom")
	elif body.clip == "read":
		_page -= delta
		if _page <= 0.0:
			_page = _rng.randf_range(16.0, 40.0)
			folk.sound(_voice, "page")


## Whom or what they look at.
func _watch(delta: float) -> void:
	var at := Vector3.INF
	_harking = maxf(_harking - delta, 0.0)
	if partner and partner.visible and state == "stand":
		at = partner.position + Vector3(0, 1.58, 0)
	if _harking > 0.0:
		body.target = _hark_at
		_yaw = _toward(_yaw, _heading(_hark_at - position), 0.8 * delta)
		return
	var guest := folk.guest
	if guest != Vector3.INF:
		var d := guest.distance_to(position)
		if d < NOTICE:
			_stare += delta
			var tired := not chatting and state != "wait" and d > 1.7 and fposmod(_stare, 9.5) > 6.5     # look away now and then
			if (at == Vector3.INF or d < 2.4 or chatting) and not tired and not _busy():
				at = guest + Vector3(0, 1.6, 0)
		else:
			_stare = 0.0
	_glancing = maxf(_glancing - delta, 0.0)
	if _glancing > 0.0 and at == Vector3.INF:
		at = _glance
	if state == "wait" and _car and is_instance_valid(_car):
		at = _car.global_position + Vector3(0, 1.1, 0)
	body.target = at


## Eyes on the work, unless somebody talks to them.
func _busy() -> bool:
	return not chatting and body.clip in ["work", "work_table", "writing", "clipboard", "read", "picture", "listen_door", "try_door"]
