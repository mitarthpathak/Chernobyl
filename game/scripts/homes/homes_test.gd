class_name HomesTest
extends DistrictTest
## One placement per street. Enter through E and walk all five rooms with
## normal collision. Repeat the camera test and leave through the same door.

var game: Node
var homes: TownHomes
var plan: HomePlan
var checked := 0
var views := 0
var errors: Array[String] = []


static func run_homes(world: Node3D) -> void:
	var test := HomesTest.new()
	test.name = "HomesTest"
	test.town = world
	world.add_child(test)
	test._exercise.call_deferred()


func _exercise() -> void:
	# As in StabilityTest, the town drops loose props one physics frame apart.
	var last := -1
	var stable := 0
	while stable < 60:
		await get_tree().physics_frame
		var size := get_tree().get_node_count()
		stable = stable + 1 if size == last else 0
		last = size
	game = town.get_parent()
	player = game.player
	player.set_first_person(false)
	homes = game.homes
	var original := player.global_position
	var windows := homes.daylight.windows.size()
	var falls := int(player.falls)
	var count := get_tree().get_node_count()
	_result("only the original floor at spawn", homes.active.is_empty() and homes.plans.size() == 9)
	for lot in homes.plans:
		plan = homes.plans[lot]
		var before := errors.size()
		var crossed := await _visit()
		_result("%s via E and back" % plan.address, crossed and errors.size() == before)
	_put(original)
	await _settle(36)
	_result("five rooms in each of nine homes", checked == 45)
	_result("no respawn", player.falls == falls)
	var cleared := homes.active.is_empty() and homes._assembling.is_empty()
	cleared = cleared and homes.daylight.windows.size() == windows
	for proxy: MeshInstance3D in homes._proxies.values():
		cleared = cleared and proxy.visible
	_result("rooms, window lights and collision released", cleared)
	var delta := get_tree().get_node_count() - count
	_result("node count change %+d after returning" % delta, delta <= 5)
	_result("%d camera bearings and room visits" % views, errors.is_empty() and views >= 720)
	for issue in errors.slice(0, 16):
		print("TEST visit problem ", issue)
	print("TEST homes-selftest passed: ", ok)
	await ErrorCatcher.quit_quietly(get_tree())


func _settle(frames: int) -> void:
	for i in frames:
		await get_tree().physics_frame


func _visit() -> bool:
	var start := plan.entry + Vector2.UP * 1.157
	var street := plan.world(plan.entry)
	if plan.address.ends_with("Mill Road"):
		street.x = 3.5
	else:
		street.z = -25.6 if plan.address.ends_with("Garden Lane") else 14.15
	var approach: Array[Vector2] = []
	if plan.lot == "L8":
		# The original crashed car is parked diagonally across the kerb here.
		street.x = -24.58
		approach = [Vector2(-24.58, 10.35), Vector2(-27.28, 9.06), Vector2(-27.71, 7.60)]
	_put(street)
	_face(plan.entry)
	await _settle(19)
	for point in approach:
		if not await _walk_leg(point):
			return _issue("street route blocked on the way in")
	if not await _from_porch(start):
		return false
	approach.reverse()
	for point in approach:
		if not await _walk_leg(point):
			return _issue("street route blocked on the way out")
	return await _walk_leg(Vector2(street.x, street.z))


func _from_porch(start: Vector2) -> bool:
	if not await _go(start):
		return false
	await _settle(9)
	if not _check_rooms() or not await _use_door(true):
		return false
	var hall := plan.entry + Vector2.DOWN * 1.39
	if not await _go(hall):
		return false
	await _scan("Hall")
	if not await _route_inside(hall):
		return false
	if not await _go(hall) or not await _go(start):
		return false
	return await _use_door(false)


func _check_rooms() -> bool:
	if not homes.active.has(plan.lot) or homes._proxies[plan.lot].visible:
		return _issue("floor missing at the porch")
	var shell := homes.active[plan.lot]
	for fixture in shell.fixtures:
		var bulb: OmniLight3D = fixture.lamp
		if (
			not bulb.shadow_enabled
			or bulb.light_cull_mask != (shell.layer | HouseLights.ACTOR_LAYER)
		):
			return _issue("unconfined light")
	return true


func _route_inside(hall: Vector2) -> bool:
	if not plan.side_entry:
		for key in ["Living", "Kitchen", "Bedroom", "Bath"]:
			var outside := Vector2(hall.x, plan.portals[key].y)
			if not await _room(key, outside):
				return false
		return true
	if not await _room("Living", Vector2(hall.x, plan.portals.Living.y)):
		return false
	var elbow := Vector2(plan.portals.Passage.x, plan.portals.Bath.y)
	if not await _go(elbow):
		return false
	for key in ["Bedroom", "Kitchen"]:
		if not await _room(key, Vector2(plan.portals[key].x, elbow.y)):
			return false
	var at := plan.portals.Bath - plan.into_room.Bath * 0.744
	return await _room("Bath", at) and await _go(elbow)


func _room(key: String, outside: Vector2) -> bool:
	var d := 0.682 if (key == "Bath" and plan.side_entry) else 0.881
	var goal := plan.portals[key] + plan.into_room[key] * d
	if not await _go(outside) or not await _go(goal):
		return false
	await _scan(key)
	return await _go(outside)


func _face(target: Vector2) -> void:
	var diff := plan.world(target) - player.global_position
	player.face(atan2(-diff.x, -diff.z))


func _go(target: Vector2) -> bool:
	var destination := plan.world(target)
	var walked := await _walk_leg(Vector2(destination.x, destination.z))
	if not walked:
		return _issue("stopped before %s" % target)
	return true


func _use_door(opening: bool) -> bool:
	var leaf := homes.entries[plan.lot]
	_face(plan.entry)
	await _settle(4)
	var door := game._nearest_door() as Node3D
	if not door or door.get_meta("extras", {}).get("lot") != plan.lot:
		return _issue("E has no door")
	if not game._prompt.text.contains("open" if opening else "close"):
		return _issue("missing or incorrect door prompt")
	var event := InputEventAction.new()
	event.action = "interact"
	event.pressed = true
	Input.parse_input_event(event)
	await _settle(2)
	event = event.duplicate()
	event.pressed = false
	Input.parse_input_event(event)
	await _settle(67)
	for panel in [leaf, leaf.get_meta("mate", leaf)]:
		var moved := absf(angle_difference(panel.rotation.y, panel.get_meta("closed_y")))
		if (opening and moved < 1.55) or (not opening and moved > 0.01):
			return _issue("door stopped at %.1f degrees" % rad_to_deg(moved))
	return true


func _scan(key: String) -> void:
	var local := plan.frame.inverse() * player.global_position
	if plan.room_at(Vector2(local.x, -local.z)) != key:
		_issue("did not reach " + key)
		return
	if not player.is_on_floor() or absf(local.y) > 0.057 or _inside(player.global_position):
		_issue("bad footing in " + key)
		return
	checked += 1
	for step in YAWS:
		for pitch: float in PITCHES:
			player.look_at_angles(step * TAU / YAWS, pitch)
			await _settle(4)
			await get_tree().process_frame
			var problem := _camera_problem()
			views += 1
			if not problem.is_empty():
				_issue("camera " + key + " " + problem)


func _issue(reason: String) -> bool:
	var pos := plan.frame.inverse() * player.global_position
	var issue := "%s %s at (%.2f, %.2f, %.2f)" % [plan.lot, reason, pos.x, -pos.z, pos.y]
	errors.append(issue)
	print("HOME ", issue)
	return false
