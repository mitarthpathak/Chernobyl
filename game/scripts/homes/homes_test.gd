class_name HomesTest
extends DistrictTest
## One placement per street. Enter through E and walk all five rooms with
## normal collision. Repeat the camera test and leave through the same door.

var game: Node
var homes: TownHomes
var plan: HomePlan
var checked := 0
var views := 0
var circuits := 0
var returns := 0
var out_of_reach := 0
var objects := 0
var pad_returns := 0
var kinds := {}
var decor := {}
var prints := {}
var kitchen_floors := {}
var relief := {}
var sideboards := {}
var reached_counters := 0
var repeat_finishes := 0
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
	await _first_approach(original)
	for lot in homes.plans:
		plan = homes.plans[lot]
		var before := errors.size()
		var crossed := await _visit()
		_result("%s via E and back" % plan.address, crossed and errors.size() == before)
	_put(original)
	await _settle(36)
	_result("five rooms in each of nine homes", checked == 45)
	_result(
		"three sitting-room rugs and three kitchen floors on rendered surfaces",
		prints.size() >= 3 and kitchen_floors.size() >= 3
	)
	_result("precomputed normals for tile, flaking paint and water marks", relief.size() == 3)
	_result("shared residential finishes keep matched PBR maps and scale", _finishes_match())
	_result("48 working light circuits including the three passages", circuits == 48)
	_result("tea and bread cabinets fit under their crockery shelves", sideboards.size() == 2)
	_result("walk to both kitchen counters and back to the door", reached_counters == 2)
	_result("all tested floors released on leaving", homes.active.is_empty())
	for lot in homes.plans:
		plan = homes.plans[lot]
		await _return_visit()
	_put(original)
	await _settle(36)
	_result("light positions restored across nine visits", returns == 9)
	_result("the same room finishes after nine return visits", repeat_finishes == 9)
	_result("solid walls block interactions in all nine homes", out_of_reach == 9)
	_result("18 shelf objects turned, inspected and returned", objects == 18 and kinds.size() == 4)
	_result("nine mugs inspected with X, the bumper and B", pad_returns == 9)
	await _streaming(original)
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


## Turn back between the shared resource radius and the room construction
## radius. All outstanding requests must finish even after the camera leaves.
func _first_approach(origin: Vector3) -> void:
	var previous := get_viewport().get_camera_3d()
	var eye := Camera3D.new()
	var first := homes.plans["L2"]
	var library := homes.library
	var cold := library.meshes.is_empty() and not library.preparing()
	add_child(eye)
	eye.global_position = origin
	eye.make_current()
	# The caller resumes on a physics tick. Start the approach at a process
	# boundary so TownHomes sees the camera in range for exactly one frame.
	await get_tree().process_frame
	eye.global_position = first.world(first.entry + Vector2.UP * 7.35, 1.6)
	await get_tree().process_frame
	var started := library._requests.size() == HomeLibrary.FIRST_VISIT.size()
	eye.global_position = origin
	for i in 600:
		await get_tree().process_frame
		if not library.preparing():
			break
	eye.free()
	if previous:
		previous.make_current()
	var empty := homes.active.is_empty() and homes._assembling.is_empty()
	var ready := not library.preparing() and library.meshes.has("SwitchPlate")
	ready = ready and library._stock.has_all(["mint", "stain", "peeling"])
	_result("first approach reads the library without building a floor", cold and started and empty)
	_result("turning back collects every pending resource", ready)


## Turn back before the floor is ready, then make a second approach.
## Use the free camera so the player can stay at home for this sweep.
func _streaming(origin: Vector3) -> void:
	var previous := get_viewport().get_camera_3d()
	var eye := Camera3D.new()
	add_child(eye)
	eye.global_position = origin
	eye.make_current()
	await get_tree().process_frame
	var cancelled := 0
	var completed := 0
	for lot: String in homes.plans:
		plan = homes.plans[lot]
		var approach := plan.world(plan.entry + Vector2.UP * 5.4, 1.5)
		eye.global_position = approach
		for i in 2:
			await get_tree().process_frame
		var pending := _pending(2)
		var job: Dictionary = homes._assembling.get(lot, {})
		var partial := job.get("shell") as Node
		eye.global_position = origin
		await get_tree().process_frame
		if pending and not is_instance_valid(partial) and _unloaded(lot):
			cancelled += 1
		eye.global_position = approach
		var phased := true
		for i in plan.rooms.size():
			await get_tree().process_frame
			if i + 1 < plan.rooms.size():
				phased = phased and _pending(i + 1)
		var visible := homes.active.has(lot) and not homes._proxies[lot].visible
		eye.global_position = origin
		await get_tree().process_frame
		if phased and visible and _unloaded(lot):
			completed += 1
	eye.free()
	if previous:
		previous.make_current()
	_result("turning back frees all nine partial floors", cancelled == 9)
	_result("nine floors stream one room per frame before appearing", completed == 9)


func _pending(rooms: int) -> bool:
	var job: Dictionary = homes._assembling.get(plan.lot, {})
	return (
		not job.is_empty()
		and job.todo.size() == plan.rooms.size() - rooms
		and not job.shell.is_inside_tree()
		and homes._proxies[plan.lot].visible
	)


func _unloaded(lot: String) -> bool:
	return (
		not homes._assembling.has(lot) and not homes.active.has(lot) and homes._proxies[lot].visible
	)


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
	var rug: String = shell.finishes.Living[2]
	var floor_key: String = shell.finishes.Kitchen[1]
	if not (
		_uses_material(shell, "Wear", rug)
		and _uses_material(shell, "Kitchen", floor_key)
		and _uses_material(shell, "Kitchen", "mint")
		and _wall_maps(shell)
	):
		return _issue("room finish missing a surface or material map")
	prints[rug] = true
	kitchen_floors[floor_key] = true
	decor[plan.lot] = shell.finishes.duplicate(true)
	if GraphicsQuality.forward_plus():
		var air := shell.clear_air
		if (
			not air
			or air.visible != game.world_env.environment.volumetric_fog_enabled
			or not air.size.is_equal_approx(Vector3(plan.width, plan.height, plan.depth))
			or (air.material as FogMaterial).density >= 0
		):
			return _issue("ground fog in the room")
	elif shell.clear_air:
		return _issue("unsupported fog volume")
	for fixture in shell.fixtures:
		var bulb: OmniLight3D = fixture.lamp
		if (
			not bulb.shadow_enabled
			or bulb.light_cull_mask != (shell.layer | HouseLights.ACTOR_LAYER)
		):
			return _issue("unconfined light")
	return _windows_confined(shell) and _check_sideboard(shell)


func _windows_confined(shell: HomeShell) -> bool:
	for spot in homes.daylight.windows:
		if spot.get_parent() != shell:
			continue
		var mask := shell.layer | HouseLights.ACTOR_LAYER
		if (
			not spot.shadow_enabled
			or spot.light_cull_mask != mask
			or spot.shadow_caster_mask != mask
			or spot.distance_fade_shadow < spot.distance_fade_begin + spot.distance_fade_length
		):
			return _issue("window light lost its room mask or shadow")
	return true


func _check_sideboard(shell: HomeShell) -> bool:
	for kind: String in ["TeaStand", "BreadBin"]:
		var cabinet := shell.get_node_or_null(kind) as MeshInstance3D
		if not cabinet:
			continue
		var shelf := shell.get_node_or_null("Crockery") as MeshInstance3D
		if not shelf:
			return _issue("no rack above " + kind)
		var box := cabinet.transform * cabinet.get_aabb()
		var rack := shelf.transform * shelf.get_aabb()
		var room := plan.clear_room("Kitchen")
		var floor_area := Rect2(box.position.x, -box.end.z, box.size.x, box.size.z)
		if not room.encloses(floor_area) or absf(box.position.y) > 0.002:
			return _issue(kind + " off the kitchen floor")
		var offset := box.get_center() - rack.get_center()
		if box.end.y > rack.position.y - 0.05 or Vector2(offset.x, offset.z).length() > 0.16:
			return _issue(kind + " misplaced under the rack")
		sideboards[kind] = true
	return true


func _finishes_match() -> bool:
	# Rendered kit surfaces include MillKit's 5 m floor and 2.4 m ceiling.
	var pairs := {
		"floor": ["oak", 5.0 / 1.74],
		"paper": ["rosehip", 1.0 / 1.36],
		"stripe": ["pinstripe", 1.0 / 1.16],
		"ceramic": ["porcelain", 1.0 / 0.86],
		"ceiling": ["limewash", 2.4 / 2.0],
		"home_walnut": ["walnut", 1.0 / 0.94],
		"home_tweed": ["duck", 0.53 / 0.47],
	}
	for key in pairs:
		var m := homes.library.finish(key, 0)
		var path: String = SurfacePlates.DIRECTORY + pairs[key][0]
		if (
			not m.albedo_texture or m.albedo_texture.resource_path != path + ".png"
			or not m.normal_enabled or not m.normal_texture
			or m.normal_texture.resource_path != path + "_n.png"
			or not m.ao_enabled or not m.ao_texture
			or m.ao_texture.resource_path != path + "_orm.png"
			or m.roughness_texture != m.ao_texture
			or m.roughness_texture_channel != BaseMaterial3D.TEXTURE_CHANNEL_GREEN
			or not is_equal_approx(m.uv1_scale.x, pairs[key][1])
		):
			return _issue("unmatched maps for " + key)
	return true


func _wall_maps(shell: HomeShell) -> bool:
	for part in ["Kitchen", "Wear"]:
		var node := shell.get_node(part) as MeshInstance3D
		for index in node.mesh.get_surface_count():
			var mat := node.get_active_material(index) as StandardMaterial3D
			var key := mat.resource_name.trim_prefix("dwelling_")
			if key not in ["mint", "peeling", "stain"]:
				continue
			if not mat.normal_enabled or not mat.normal_texture is CompressedTexture2D:
				return false
			if key == "peeling" and not _on_paint(node.mesh.surface_get_arrays(index)):
				return _issue("flaking paint on tile, panelling or trim")
			relief[key] = true
	return true


func _on_paint(arrays: Array) -> bool:
	for point: Vector3 in arrays[Mesh.ARRAY_VERTEX]:
		var room := plan.room_at(Vector2(point.x, -point.z))
		if room in ["", "Bath"] or point.y < 0.123:
			return false
		var lined := room in ["Kitchen", "Hall", "Passage"] or (room == "Living" and plan.serial % 2)
		if lined and point.y < 0.821:
			return false
	return true


func _uses_material(shell: HomeShell, part: String, key: String) -> bool:
	var node := shell.get_node_or_null(part) as MeshInstance3D
	var material := shell.library.finish(key, plan.serial)
	if not node or not material.albedo_texture or not material.normal_texture:
		return false
	if not material.normal_enabled or not material.roughness_texture:
		return false
	for surface in node.mesh.get_surface_count():
		if node.get_active_material(surface) == material:
			return true
	return false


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
	await _light("Passage")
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
	if key == "Kitchen" and not await _counter_walk(goal):
		return false
	return await _go(outside)


func _counter_walk(door: Vector2) -> bool:
	var shell := homes.active[plan.lot]
	for kind: String in ["TeaStand", "BreadBin"]:
		var cabinet := shell.get_node_or_null(kind) as MeshInstance3D
		if not cabinet:
			continue
		# Turn into the aisle and stop an arm's length from the counter.
		var front := Vector2(cabinet.basis.z.x, -cabinet.basis.z.z)
		var base := Vector2(cabinet.position.x, -cabinet.position.z)
		var target := base + front * 0.875
		var middle := plan.clear_room("Kitchen").get_center()
		var bend := middle + front * (target - middle).dot(front)
		if not await _go(middle) or not await _go(bend) or not await _go(target):
			return false
		_face(base)
		await _settle(8)
		var issue := _camera_problem()
		if not issue.is_empty() or _inside(player.global_position):
			return _issue(kind + " approach " + issue)
		if not await _go(bend) or not await _go(middle) or not await _go(door):
			return false
		reached_counters += 1
	return true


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
	# A small stick movement must leave the mouse hint intact. A deliberate
	# movement on the way out must show X before the first button press.
	var mouse := InputEventMouseMotion.new()
	mouse.relative = Vector2(1, 0)
	Input.parse_input_event(mouse)
	for value: float in [0.03 if opening else 0.72, 0.0]:
		var stick := InputEventJoypadMotion.new()
		stick.axis = JOY_AXIS_RIGHT_X
		stick.axis_value = value
		Input.parse_input_event(stick)
	await _settle(3)
	var expected := "E  open door" if opening else "X  close door"
	if game._prompt.text != expected:
		return _issue("expected %s, saw %s" % [expected, game._prompt.text])
	if opening:
		await _key(KEY_E)
	else:
		await _button(JOY_BUTTON_X)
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
	await _light(key)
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


func _key(code: Key) -> void:
	for down in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.physical_keycode = code
		event.pressed = down
		Input.parse_input_event(event)
		for i in 2:
			await get_tree().process_frame


func _button(code: JoyButton) -> void:
	for down in [true, false]:
		var event := InputEventJoypadButton.new()
		event.button_index = code
		event.pressed = down
		Input.parse_input_event(event)
		for i in 2:
			await get_tree().process_frame


func _look(at: Vector3, pitch: float) -> void:
	var dir := at - player.global_position
	player.face(atan2(-dir.x, -dir.z))
	player.look_at_angles(0.0, pitch)
	await _settle(7)
	await get_tree().process_frame


func _light(key: String) -> void:
	var shell := homes.active[plan.lot]
	if not shell.switches.has(key):
		_issue("missing switch " + key)
		return
	var switch := shell.switches[key]
	var was := switch.on
	var others := {}
	for name: String in shell.switches:
		others[name] = shell.switches[name].on
	await _look(switch.global_position, -0.13)
	if (
		homes.focus.closest() != switch
		or not game._prompt.text.contains("Turn off" if was else "Turn on")
	):
		_issue("unreachable switch %s %s, got %s" % [key, switch.position, game._prompt.text])
		return
	if key == "Hall":
		player.input_locked = true
		await _key(KEY_E)
		player.input_locked = false
		if switch.on != was or game._prompt.text != "" or homes.focus.visible:
			_issue("prompt or switch active behind menu")
			return
		await _button(JOY_BUTTON_X)
		if not game._prompt.text.begins_with("X  Turn "):
			_issue("missing pad prompt after switching the hall light")
	else:
		await _key(KEY_E)
	if switch.on == was or switch.locator == null or (switch.lever.rotation.x < 0) != switch.on:
		_issue("stuck switch " + key)
		return
	for circuit in shell.fixtures:
		var lamp: OmniLight3D = circuit.lamp
		var want: bool = not was if circuit.key == key else others[circuit.key]
		if (
			circuit.on != want
			or lamp.visible != want
			or (lamp.light_energy > 0.0) != want
			or (circuit.glass.emission_energy_multiplier > 0.0) != want
		):
			_issue("wrong lamp " + key + " / " + circuit.key)
			return
	circuits += 1


func _return_visit() -> void:
	_put(plan.world(plan.entry + Vector2.DOWN * 1.365, 0.03))
	await _settle(14)
	if not homes.active.has(plan.lot):
		_issue("floor missing on return")
		return
	var shell := homes.active[plan.lot]
	if shell.finishes == decor.get(plan.lot):
		repeat_finishes += 1
	var stored: Dictionary = homes.settings[plan.lot]
	var same := stored.size() == plan.rooms.size()
	for key in shell.switches:
		same = same and stored.has(key) and stored[key] == shell.switches[key].on
	if same:
		returns += 1
	for item in shell.keepsakes:
		await _inspect(item)
	await _other_side(shell)


func _other_side(shell: HomeShell) -> void:
	for key in ["Living", "Kitchen", "Bedroom", "Bath", "Hall"]:
		if not shell.switches.has(key):
			continue
		var plate := shell.switches[key]
		var pos := plate.global_position - plate.global_basis.z * 0.654
		pos.y = plan.frame.origin.y + 0.018
		if not plan.contains(shell.to_local(pos)) or _inside(pos):
			continue
		_put(pos)
		var target := homes.focus._target(plate)
		await _look(target, -0.13)
		var through: Array[Node3D] = [plate]
		if (
			game._can_reach(target, plate)
			or homes.focus.closest() == plate
			or homes.focus._select(player, player.get("camera"), through) == plate
		):
			_issue("switch reached through " + key + " wall")
			return
		out_of_reach += 1
		return
	_issue("no solid partition available for reach test")


func _inspect(item: MeshInstance3D) -> void:
	var at := homes.focus._target(item)
	var spot := at + item.global_basis.z * 0.68
	spot.y = plan.frame.origin.y + 0.016
	_put(spot)
	await _look(at, -0.402)
	if (
		homes.focus.closest() != item
		or not game._prompt.text.contains("Inspect")
		or not player.is_on_floor()
		or _inside(player.global_position)
	):
		_issue("bad shelf approach for %s, got %s" % [item.name, game._prompt.text])
		return
	var original := item.global_transform
	var facing: float = player.view_yaw()
	var pad := item.name == "Mug"
	if pad:
		await _button(JOY_BUTTON_X)
	else:
		await _key(KEY_E)
	var desk := game.get_node_or_null("Inspect") as HomeInspection
	if desk == null or not get_tree().paused or item.visible:
		_issue("failed to pick up " + item.name)
		if desk:
			desk.put_back()
		return
	var expected := HomeInspection.PAD_HELP if pad else HomeInspection.MOUSE_HELP
	if desk.instructions.text != expected:
		_issue("wrong initial inspection controls")
	var basis := desk.pivot.basis
	var z := desk.camera.position.z
	var button := InputEventMouseButton.new()
	button.pressed = true
	button.button_index = MOUSE_BUTTON_LEFT
	Input.parse_input_event(button)
	var motion := InputEventMouseMotion.new()
	motion.relative = Vector2(115, 32)
	Input.parse_input_event(motion)
	var wheel := InputEventMouseButton.new()
	wheel.button_index = MOUSE_BUTTON_WHEEL_UP
	wheel.pressed = true
	Input.parse_input_event(wheel)
	var release := button.duplicate() as InputEventMouseButton
	release.pressed = false
	Input.parse_input_event(release)
	await get_tree().process_frame
	await get_tree().process_frame
	var rotated := not desk.pivot.basis.is_equal_approx(basis)
	var zoomed := desk.camera.position.z < z
	if desk.instructions.text != HomeInspection.MOUSE_HELP:
		_issue("mouse controls did not return on drag")
	if pad:
		var distance := desk.camera.position.z
		await _button(JOY_BUTTON_RIGHT_SHOULDER)
		if desk.instructions.text != HomeInspection.PAD_HELP or desk.camera.position.z >= distance:
			_issue("bumper did not restore pad controls and zoom")
		await _button(JOY_BUTTON_B)
	else:
		await _key(KEY_ESCAPE)
	if get_tree().paused or is_instance_valid(desk):
		if is_instance_valid(desk):
			desk.put_back()
		get_tree().paused = false
		_issue("could not put back " + item.name)
		return
	if not (
		item.visible and item.global_transform.is_equal_approx(original) and rotated and zoomed
	):
		_issue("inspection did not turn, zoom or restore " + item.name)
		return
	if not is_equal_approx(player.view_yaw(), facing):
		_issue("inspection also turned the player")
		return
	if pad and game._prompt.text.begins_with("X  Inspect"):
		pad_returns += 1
	player.face(facing + PI)
	await _settle(5)
	if homes.focus.closest() == item or not _camera_problem().is_empty():
		_issue("shelf in focus behind player or obstructed camera")
		return
	kinds[item.get_meta("home_piece")] = true
	objects += 1
