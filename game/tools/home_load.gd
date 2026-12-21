extends SceneTree
## Measure synchronous work on approach, with the renderer out of the loop.
## --headless --path game --max-fps 60 --script res://tools/home_load.gd --
## --world=town --no-title --quality=low --preset=1000_clear [--first=L2]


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
	for arg in args:
		if arg.begins_with("--first="):
			first = arg.trim_prefix("--first=")
	if first not in lots or not homes.library.meshes.is_empty():
		push_error("Expected a known lot and an empty furniture library")
		quit(2)
		return
	var offset := lots.find(first)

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
