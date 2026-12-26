class_name LineFour
extends Node3D
## The last bus, Mill to Depot. It has not run since 31 October 1995.
##
## Some nights, when the player has been out in Ashgrove or on Mill Road for a
## while, two lamps come up the hill through the fog, quite far apart. The bus
## passes through whatever cones stand there, signals, turns west before number
## 14 and is gone in the fog again. All the seats are taken. They sit very
## straight, and as it goes by they turn their heads. Nobody drives it.
##
## It stops for whoever stands in the road, and opens its door. One had better
## not get in.
##
## StreetTraffic owns this node; while the bus is out the other cars wait
## (`traffic.turn_taken`). Afterwards some of the neighbours have something to
## say about it (Talk.learn).

# where its rear axle goes: x, z, radius of the corner
const WAY := [[4.6, 94.0, 0], [3.75, 80.0, 40], [3.75, 63.0, 40], [4.9, 51.0, 40], [4.9, 14.6, 7.0], [-12.0, 14.25, 30], [-20.0, 14.65, 30],
	[-34.0, 14.65, 30], [-45.0, 13.4, 30], [-69.5, 13.2, 0]]
const PAINT := Color(0.030, 0.062, 0.042)
const PACE := 8.4                    # m/s
const TOWN := Rect2(-24.0, 8.0, 54.0, 54.0)      # where one has to be about for it to come: x, z
const FIRST := 24.0                  # seconds out there before it does
const AGAIN := Vector2(480.0, 900.0)
const RIDERS := [["joan", "f"], ["glen", "m"], ["paul", "m"], ["ruth", "f"], ["peter", "m"], ["nora", "f"], ["gus", "m"], ["grace", "f"], ["ray", "m"]]
## Bench and side they sit on, in the order of RIDERS: 0 is the last row, 1 the driver's side.
const SEATS := [[6, -1], [5, 1], [4, -1], [6, 1], [3, 1], [2, -1], [1, 1], [0, -1], [5, -1]]
const DOOR := Vector3(-1.45, 0.0, 4.2)           # before the open door, in the bus's axes
const FOG := Color(0.60, 0.63, 0.68, 0.75)
const FADE := 1.15                   # seconds until the cloud hides it

var traffic: StreetTraffic
var bus: StreetCar
var drive: StreetTraffic.Drive
var state := "away"                  # away, coming, standing, going, taking, fading
var runs := 0                        # how often it has come (the tests ask)
var route: StreetTraffic.Route

var _wait := FIRST
var _riders: Array = []              # [skeleton, head bone, rest rotation, where it looks 0..1, neck to look from]
var _stood := 0.0
var _door := 0.0
var _seen := false
var _hiss := 0.0
var _fading := 0.0
var _cloud: CPUParticles3D
var _torch := 0.0                    # the player's flashlight as it was, 0 when it is left alone
var _grey: Shader


static func attach(to: StreetTraffic) -> LineFour:
	var l := LineFour.new()
	l.name = "LineFour"
	l.traffic = to
	to.add_child(l)
	return l


# --- When it comes ------------------------------------------------------------------------

## StreetTraffic asks this a few times a second.
func watch(seconds: float, hours: float) -> void:
	if state != "away":
		return
	var who := _somebody()
	var night := hours >= 21.0 or hours < 5.2
	if who == Vector3.INF or not night or not TOWN.has_point(Vector2(who.x, who.z)) or who.y > 1.4:
		return
	_wait -= seconds
	if _wait <= 0.0 and _road_free():
		come()


## The player, on foot or in their car.
func _somebody() -> Vector3:
	if MyCar.at_wheel:
		return MyCar.at_wheel.global_position
	var main := get_tree().current_scene
	var player: Node3D = main.get("player") if main and "player" in main else null
	return player.global_position if player and player.visible else Vector3.INF


## Everybody else is on the far side of the block, or at home.
func _road_free() -> bool:
	for d in traffic.drives:
		if d.resting:
			continue
		if d.leg == 1 or d.s < float(traffic.zones["west"][2]) or d.s > traffic.stop_sign - 1.0:
			return false
	_way()
	var car := _car()
	for at in range(0, int(route.length())):
		for t in car:
			if _meets(at, t):
				return false                       # the player has left their car in its lane
	return true


## Dev Mode: now, whatever the hour. The other cars are put out of its way.
func call_now() -> void:
	if state != "away":
		return
	for d in traffic.drives:
		d.leg = 0
		d.v = 0.0
		d.halted = false
		d.s = float(traffic.zones["west"][2]) + 30.0 + 14.0 * traffic.drives.find(d)
		traffic._set_down(d)
		d.car.reset_physics_interpolation()
	come()


func _way() -> void:
	if route == null:
		route = traffic._route(WAY, false)


func come() -> void:
	state = "coming"
	runs += 1
	traffic.turn_taken = true
	_way()
	_build()
	drive.s = 0.0
	drive.v = PACE
	_seen = false
	_stood = 0.0
	_place()
	bus.reset_physics_interpolation()
	bus.start(true)
	bus.set_process(true)


func _build() -> void:
	bus = StreetCar.new()
	bus.name = "MillBus"
	bus.setup("bus", PAINT, 2, "", "m", 0.85, "mill", 0.12)
	add_child(bus)
	bus.add_to_group("street_cars")
	bus.open_door(0.0)
	drive = StreetTraffic.Drive.new()
	drive.car = bus
	traffic.everyone.append(drive)
	var lamp := OmniLight3D.new()                              # one weak bulb over the aisle
	lamp.light_color = Color(0.62, 0.78, 0.66)
	lamp.light_energy = 0.55
	lamp.omni_range = 5.0
	lamp.position = Vector3(0, 2.45, 1.2)
	lamp.light_volumetric_fog_energy = 0.4
	bus.add_child(lamp)
	for i in RIDERS.size():
		_sit(RIDERS[i][0], RIDERS[i][1], SEATS[i][0], SEATS[i][1])


## One of them: a neighbour's shape without a colour, upright on a bench.
func _sit(who: String, sex: String, row: int, side: int) -> void:
	if _grey == null:
		_grey = load("res://scripts/life/rider.gdshader")
	var body := PersonBody.model(who)
	var clips := PersonBody.clip_player(body, sex)
	bus.add_child(body)
	var bones := body.get_node("Skeleton3D") as Skeleton3D
	clips.play("sit")
	clips.advance(0.0)
	clips.free()
	for mesh: MeshInstance3D in bones.find_children("*", "MeshInstance3D", true, false):
		for s in mesh.mesh.get_surface_count():
			var was := mesh.get_surface_override_material(s) as StandardMaterial3D
			var m := ShaderMaterial.new()
			m.shader = _grey
			m.set_shader_parameter("picture", was.albedo_texture)
			m.set_shader_parameter("cut", 0.42 if was.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED else 0.0)
			mesh.set_surface_override_material(s, m)
	# very straight: hips, back and neck in one line
	var spine := [bones.find_bone("Bip01 Spine"), bones.find_bone("Bip01 Spine1"), bones.find_bone("Bip01 Spine2"), bones.find_bone("Bip01 Neck")]
	for k in spine.size() - 1:
		var a := bones.get_bone_global_pose(spine[k]).origin
		var b := bones.get_bone_global_pose(spine[k + 1]).origin
		bus._swing(bones, spine[k], b - a, Vector3(0, 1, 0.02))
	var head := bones.find_bone("Bip01 Head")
	var hips := bones.get_bone_global_pose(bones.find_bone("Bip01 Pelvis")).origin
	# projects/07-traffic/bus.py: benches at -3.95 + 0.70 a row, seat 0.43 above the floor at 0.86
	var x := -3.95 + 0.70 * row + 2.45 + 0.02
	body.position = Vector3(side * 0.76, 1.29 + 0.10, x) - hips
	_riders.append([bones, head, bones.get_bone_pose_rotation(head), 0.0, 0.55 + 0.05 * (row % 3)])


# --- On the road ----------------------------------------------------------------------------

func _place() -> void:
	var here := route.point(drive.s)
	var front := route.point(minf(drive.s + bus.wheelbase, route.length()))
	var climb := atan2(front.y - here.y, bus.wheelbase) if drive.s + bus.wheelbase < route.length() else 0.0
	bus.global_transform = Transform3D(Basis(Vector3.UP, route.angle(drive.s)) * Basis(Vector3.RIGHT, -climb), here)


## The player's car, wherever they left it: x, z, radius.
func _car() -> Array[Vector3]:
	var out: Array[Vector3] = []
	var car := traffic.mine
	if car:
		for k: float in [0.7 - car.back, 1.2, car.front - 0.7]:
			var p := car.global_transform * Vector3(0, 0, k)
			out.append(Vector3(p.x, p.z, car.half + 0.10))
	return out


## Would the bumper touch this, `s` metres along the way?
func _meets(s: float, thing: Vector3) -> bool:
	var a := route.angle(s)
	var at := route.point(s)
	var off := Vector2(thing.x - at.x, thing.y - at.z)
	return absf(off.dot(Vector2(sin(a), cos(a))) - 6.56) < 0.55 and absf(off.dot(Vector2(cos(a), -sin(a)))) < 1.18 + thing.z


## Metres of free road before the bumper. It stops for people and for the player's car; everybody else has gone.
func _free() -> float:
	var things := _car()
	var who := _somebody()
	if who != Vector3.INF and MyCar.at_wheel == null and who.y < 1.6:
		things.append(Vector3(who.x, who.z, 0.5))
	for p: Node3D in get_tree().get_nodes_in_group("townsfolk"):
		if p.visible:
			things.append(Vector3(p.global_position.x, p.global_position.z, 0.45))
	var reach := drive.v * drive.v / 5.0 + 9.0
	var nose := bus.global_transform * Vector3(0, 0, bus.front)
	things = things.filter(func(t: Vector3) -> bool: return Vector2(t.x - nose.x, t.y - nose.z).length() < reach + 2.0)
	var s := drive.s
	while not things.is_empty() and s < minf(drive.s + reach, route.length()):
		for t in things:
			if _meets(s, t):
				return maxf(s - drive.s - 1.0 - t.z, 0.0)
		s += 0.25
	return 1000.0


func _physics_process(delta: float) -> void:
	if bus != null and state != "taking":
		run(delta)


## One step of its way.
func run(delta: float) -> void:
	if state == "fading":
		_fade(delta)
		return
	var i := clampi(int(drive.s / StreetTraffic.STEP), 0, route.pace.size() - 1)
	var free := _free() if state != "standing" else 0.0
	var want := minf(minf(route.pace[i] * 1.1, PACE), sqrt(2.0 * 3.2 * maxf(free - 0.05, 0.0)))
	var before := drive.v
	drive.v = move_toward(drive.v, want if state != "standing" else 0.0, (1.3 if want > drive.v else 4.6) * delta)
	bus.braking = drive.v < before - 0.004 or drive.v < 0.05
	var step := drive.v * delta
	drive.s += step
	bus.signal_to(route.turn[i])
	bus.moved(step, atan(bus.wheelbase * route.lock[i]), delta)
	if step > 0.0:
		_place()
	var who := _somebody()
	var gap := bus.global_position.distance_to(who) if who != Vector3.INF else INF
	if gap < 26.0 and not _seen:
		_seen = true
		Talk.learn("bus")
	if MyCar.at_wheel:
		MyCar.at_wheel.crackle(smoothstep(45.0, 9.0, gap))
	if state != "standing" and drive.v < 0.05 and free < 0.3:
		_stop()
	elif state == "standing":
		_stand(delta, who, gap)
	_hiss -= delta
	if state != "standing" and (drive.s >= route.length() - PACE * FADE or (drive.s > 118.0 and (gap > 42.0 or not _in_sight()))):
		vanish(_in_sight())


func _in_sight() -> bool:
	var cam := get_viewport().get_camera_3d()
	return cam != null and cam.is_position_in_frustum(bus.global_position + Vector3.UP)


## Somebody stood in its way. It waits for them to get in.
func _stop() -> void:
	state = "standing"
	_stood = 0.0
	bus.hear("hiss", 2.0, Vector3(-1.0, 0.6, 4.4))


func _stand(delta: float, who: Vector3, gap: float) -> void:
	_stood += delta
	var open := _stood > 1.6 and _stood < 15.0
	var door := move_toward(_door, 1.0 if open else 0.0, delta / 1.1)
	if (door > 0.0) != (_door > 0.0) or (door < 1.0) != (_door < 1.0):
		bus.hear("knock" if door in [0.0, 1.0] else "hiss", -4.0, Vector3(-1.1, 1.0, 4.4))
	_door = door
	bus.open_door(_door)
	if who != Vector3.INF and MyCar.at_wheel == null and _aboard(who):
		_take_along()
	elif _stood > 17.0:
		if _free() > 6.0:
			state = "going"
		elif gap < 60.0:
			vanish(true)
		else:
			state = "going"


## Up the steps and in.
func _aboard(who: Vector3) -> bool:
	var p := bus.to_local(who)
	return absf(p.x) < 1.05 and p.y > 0.55 and p.y < 2.4 and p.z > -bus.back and p.z < 4.7


## The door shuts, the lamps go out. Then one stands at the stop, on Ashgrove, and the bus has left.
func _take_along() -> void:
	state = "taking"
	_door = 0.0
	bus.open_door(0.0)
	bus.hear("hiss", 4.0, Vector3(-1.0, 1.0, 4.4))
	bus.hear("door_shut", 2.0, Vector3(-1.0, 1.4, 4.4), 0.7)
	bus.set_lamps(false)
	for n in bus.get_children():
		if n is OmniLight3D:
			(n as OmniLight3D).visible = false
	var main := get_tree().current_scene
	var player := main.get("player") as CharacterBody3D
	var feel := main.get_node_or_null("GameFeel")
	var hud: FeelHud = feel.get("hud") if feel else null
	player.set("input_locked", true)
	if hud:
		await hud.fade_to(1.0, 0.55).finished
	for i in 3:                                                # three knocks, and nothing
		await get_tree().create_timer(0.95, false).timeout
		if feel:
			feel.call("play_flat", "impact_metal", -9.0, 0.55)
	await get_tree().create_timer(2.2, false).timeout
	vanish(false)
	player.global_position = Vector3(12.9, -0.36, 9.85)
	player.velocity = Vector3.ZERO
	player.call("face", PI)
	player.reset_physics_interpolation()
	player.set("input_locked", false)
	if hud:
		hud.fade_to(0.0, 2.6)


## It drives into a thicker patch of the fog, and when that thins again there is nothing.
## `seen`: somebody is looking.
func vanish(seen: bool) -> void:
	if bus == null or (seen and state == "fading"):
		return
	if not seen:
		_gone()
		return
	state = "fading"
	_fading = 0.0
	_cloud = Things.vapour(FOG, 5.0, 90, 5.0, 0.22)
	_cloud.scale_amount_curve.set_point_value(0, 0.55)
	_cloud.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_cloud.emission_box_extents = Vector3(2.2, 1.3, 5.4)
	_cloud.explosiveness = 0.9
	_cloud.one_shot = true
	_cloud.visibility_range_end = 110.0
	add_child(_cloud)
	var there := minf(drive.s + drive.v * FADE * 0.85, route.length())
	_cloud.global_transform = Transform3D(Basis(Vector3.UP, route.angle(there)), Vector3.ZERO).translated(route.point(there)) * Transform3D(Basis.IDENTITY, Vector3(0, 1.2, 2.0))
	_cloud.emitting = true
	get_tree().create_timer(9.0, false).timeout.connect(_cloud.queue_free)


func _fade(delta: float) -> void:
	var before := _fading
	_fading += delta
	drive.v = move_toward(drive.v, 0.0, 2.0 * delta)
	drive.s = minf(drive.s + drive.v * delta, route.length())
	bus.moved(drive.v * delta, 0.0, delta)
	_place()
	if before < 0.55 and _fading >= 0.55:                       # the lamps go first
		bus.set_lamps(false)
		for n in bus.get_children():
			if n is OmniLight3D:
				(n as OmniLight3D).visible = false
	if _fading >= FADE:
		_gone()


func _gone() -> void:
	traffic.everyone.erase(drive)
	traffic.turn_taken = false
	bus.queue_free()
	bus = null
	_riders.clear()
	state = "away"
	_wait = randf_range(AGAIN.x, AGAIN.y)
	_leave_torch()


# --- Those who ride it --------------------------------------------------------------------------

func _process(delta: float) -> void:
	if bus == null:
		return
	var who := _somebody()
	if who == Vector3.INF:
		return
	var gap := bus.global_position.distance_to(who)
	var eyes := who + Vector3(0, 1.55, 0)
	for r: Array in _riders:
		var bones: Skeleton3D = r[0]
		var head: int = r[1]
		r[3] = move_toward(r[3], 1.0 if gap < 17.0 else 0.0, delta * float(r[4]))
		var neck := bones.get_bone_parent(head)
		var above := bones.global_transform * bones.get_bone_global_pose(neck)
		var from := (bones.global_transform * bones.get_bone_global_pose(head)).origin
		var way := (bones.global_basis.inverse() * (eyes - from)).normalized()
		var yaw := clampf(atan2(way.x, way.z), -1.45, 1.45) * smoothstep(0.0, 1.0, r[3])
		var pitch := clampf(asin(way.y), -0.6, 0.3) * smoothstep(0.0, 1.0, r[3])
		var up := above.basis.orthonormalized().inverse() * bones.global_basis.orthonormalized()
		var turn := up * (Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, -pitch)) * up.inverse()
		bones.set_bone_pose_rotation(head, turn.get_rotation_quaternion() * (r[2] as Quaternion))
	_flicker(gap)


## A flashlight does not like it.
func _flicker(gap: float) -> void:
	var main := get_tree().current_scene
	var player: Node = main.get("player") if main and "player" in main else null
	var torch := player.get("flashlight") as Light3D if player else null
	if torch == null:
		return
	if gap > 15.0 or not torch.visible:
		_leave_torch()
		return
	if _torch == 0.0:
		_torch = torch.light_energy
	var t := Time.get_ticks_msec() * 0.001
	torch.light_energy = _torch * (0.08 if sin(t * 37.0) + sin(t * 23.0) + sin(t * 61.0) > lerpf(-0.6, 1.4, clampf(gap / 15.0, 0.0, 1.0)) else 1.0)


func _leave_torch() -> void:
	if _torch == 0.0:
		return
	var main := get_tree().current_scene
	var player: Node = main.get("player") if main and "player" in main else null
	var torch := player.get("flashlight") as Light3D if player else null
	if torch:
		torch.light_energy = _torch
	_torch = 0.0
