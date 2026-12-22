extends SceneTree
## Measure synchronous work on approach, with the renderer out of the loop.
## --headless --path game --max-fps 60 --script res://tools/home_load.gd --
## --world=town --no-title --quality=low --preset=1000_clear [--first=L2]
## For a soak test, replace --max-fps with --fixed-fps and add --cycles=25.


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if (
		DisplayServer.get_name() != "headless"
		or not ("--world=town" in args and "--no-title" in args)
	):
		push_error("Expected --headless and --world=town --no-title")
		quit(2)
		return
	change_scene_to_file("res://main.tscn")
	await scene_changed
	while not current_scene.get_node_or_null("GameFeel"):
		await process_frame
	for i in 120:
		await process_frame
	var homes: TownHomes = current_scene.homes
	var lots := homes.plans.keys()
	var first: String = lots[0]
	var cycles := 0
	for arg in args:
		if arg.begins_with("--first="):
			first = arg.trim_prefix("--first=")
		elif arg.begins_with("--cycles="):
			var value := arg.trim_prefix("--cycles=")
			if not value.is_valid_int() or value.to_int() < 1:
				push_error("Expected a positive number of cycles")
				quit(2)
				return
			cycles = value.to_int()
	if first not in lots or not homes.library.meshes.is_empty():
		push_error("Expected a known lot and an empty furniture library")
		quit(2)
		return
	var offset := lots.find(first)
	if cycles:
		# Keep the real streamer running for the camera walk. Only the
		# single-call timing mode below advances construction manually.
		if await _tour(homes, offset, cycles):
			await ErrorCatcher.quit_quietly(self)
		else:
			quit(1)
		return

	# Isolate the same calls the streaming code makes on a gradual approach.
	# A manual advance lets us exclude physics and all unrelated frame work.
	homes.set_process(false)
	homes.set_physics_process(false)
	for i in 600:
		if not homes.library.meshes.is_empty():
			break
		var start := Time.get_ticks_usec()
		homes.library.warm_up()
		print("PREPARE ", i, " ", Time.get_ticks_usec() - start, " us")
		await process_frame
	if homes.library.meshes.is_empty() or homes.library.preparing():
		push_error("First approach timed out")
		quit(1)
		return
	for pass_index in 2:
		for i in lots.size():
			var lot: String = lots[(offset + i) % lots.size()]
			for key in homes.plans[lot].rooms:
				var start := Time.get_ticks_usec()
				homes._assemble(lot, false)
				var us := Time.get_ticks_usec() - start
				print("ROOM ", pass_index, " ", lot, " ", key, " ", us, " us")
				await process_frame
			if not homes.active.has(lot):
				push_error(lot + " did not finish")
				quit(1)
				return
			var start := Time.get_ticks_usec()
			homes._release(lot)
			var us := Time.get_ticks_usec() - start
			print("RELEASE ", pass_index, " ", lot, " ", us, " us")
			await process_frame
	await ErrorCatcher.quit_quietly(self)


func _tour(homes: TownHomes, offset: int, cycles: int) -> bool:
	var lots := homes.plans.keys()
	var origin: Vector3 = current_scene.player.global_position
	var windows := homes.daylight.windows.size()
	var previous := root.get_camera_3d()
	var eye := Camera3D.new()
	eye.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	current_scene.add_child(eye)
	eye.make_current()
	var first := homes.plans[lots[offset]]
	eye.global_position = first.world(first.entry + Vector2.UP * 7.35, 1.6)
	for i in 900:
		await process_frame
		if not homes.library.meshes.is_empty():
			break
	if homes.library.meshes.is_empty():
		push_error("First approach timed out")
		return false
	eye.global_position = origin
	await process_frame
	print("CYCLE,lap,visits,cancellations,nodes,objects,resources,static_bytes,windows")
	for lap in cycles:
		for i in lots.size():
			var index := (offset + i + lap) % lots.size()
			var plan := homes.plans[lots[index]]
			var urgent := (lap + index) % 2 == 0
			var issue := await _visit(homes, plan, eye, origin, urgent)
			if issue or homes.daylight.windows.size() != windows:
				push_error("Lap %d at %s: %s" % [lap + 1, plan.lot, issue if issue else "windows"])
				return false
		for i in 8:
			await process_frame
		var total := (lap + 1) * lots.size()
		print(
			"CYCLE,", lap + 1, ",", total, ",", total, ",", get_node_count(), ",",
			int(Performance.get_monitor(Performance.OBJECT_COUNT)), ",",
			int(Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT)), ",",
			OS.get_static_memory_usage(), ",", homes.daylight.windows.size()
		)
	eye.free()
	if previous:
		previous.make_current()
	return true


func _visit(
	homes: TownHomes, plan: HomePlan, eye: Camera3D, origin: Vector3, urgent: bool
) -> String:
	var lot := plan.lot
	var outer := plan.world(plan.entry + Vector2.UP * 5.4, 1.6)
	eye.global_position = outer
	for i in 2:
		await process_frame
	if not homes._assembling.has(lot):
		return "construction did not start"
	var partial: Node = homes._assembling[lot].shell
	eye.global_position = origin
	await process_frame
	if is_instance_valid(partial) or not _released(homes):
		return "cancelled floor retained"
	eye.global_position = plan.world(plan.entry + Vector2.UP * 1.2, 1.6) if urgent else outer
	for i in (1 if urgent else plan.rooms.size()):
		await process_frame
	if not homes.active.has(lot) or homes._proxies[lot].visible:
		return "incomplete floor"
	var shell := homes.active[lot]
	for key in plan.rooms:
		eye.global_position = plan.world(plan.clear_room(key).get_center(), 1.6)
		await process_frame
		if not is_instance_valid(shell) or not homes.active.has(lot):
			return "lost floor in " + key
	eye.global_position = origin
	await process_frame
	if is_instance_valid(shell) or not _released(homes):
		return "completed floor retained"
	return ""


func _released(homes: TownHomes) -> bool:
	if not homes._assembling.is_empty() or not homes.active.is_empty():
		return false
	for proxy: MeshInstance3D in homes._proxies.values():
		if not proxy.visible:
			return false
	return true
