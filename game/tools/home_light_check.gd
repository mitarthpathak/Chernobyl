extends SceneTree
## Check both sides of the shared walls without an opening. Photograph the
## same patch in darkness, with the neighbour's lamp and with its own lamp.
## See docs/GRAPHICS.md for the windowed Compatibility command.

var camera: Camera3D
var homes: TownHomes
var folder := ""
var checks := 0
var failures := 0
var upper := false


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	upper = "--upper" in args
	var required := ["--world=town", "--no-title", "--no-post"]
	var renderer := RenderingServer.get_current_rendering_method()
	if DisplayServer.get_name() == "headless" or renderer != "gl_compatibility":
		push_error("A Compatibility window is needed for the pixel comparison")
		quit(2)
		return
	for arg in required:
		if arg not in args:
			push_error("Missing " + arg)
			quit(2)
			return
	if not ("--preset=0300_foggy" in args or "--preset=1000_clear" in args):
		push_error("Select --preset=0300_foggy or --preset=1000_clear")
		quit(2)
		return
	for arg in args:
		if arg.begins_with("--out="):
			folder = arg.trim_prefix("--out=")
	if not folder.is_empty() and DirAccess.make_dir_recursive_absolute(folder) != OK:
		push_error("Cannot write " + folder)
		quit(2)
		return

	change_scene_to_file("res://main.tscn")
	await scene_changed
	while not current_scene.get_node_or_null("GameFeel"):
		await process_frame
	homes = current_scene.homes
	current_scene.player.visible = false
	current_scene._hud.visible = false
	current_scene._prompt.visible = false
	camera = Camera3D.new()
	current_scene.add_child(camera)
	camera.fov = 35.0 if upper else 41.0
	camera.make_current()
	for plan: HomePlan in homes.plans.values():
		if plan.side_entry:
			await _both(plan, "Kitchen", "Bedroom", Vector2.RIGHT)
		else:
			await _both(plan, "Kitchen", "Bath", Vector2.DOWN)
			await _both(plan, "Living", "Bedroom", Vector2.DOWN)
	var good := failures == 0 and checks == 30
	print(
		(
			"TEST shared walls: %d of %d lit only from this side: %s"
			% [checks - failures, checks, "PASS" if good else "FAIL"]
		)
	)
	if not good:
		quit(1)
		return
	await ErrorCatcher.quit_quietly(self)


func _both(plan: HomePlan, a: String, b: String, axis: Vector2) -> void:
	var between := plan.rooms[b].get_center() - plan.rooms[a].get_center()
	var normal := axis * signf(between.dot(axis))
	await _check(plan, a, b, normal)
	await _check(plan, b, a, -normal)


func _check(plan: HomePlan, near_room: String, far_room: String, normal: Vector2) -> void:
	var room := plan.clear_room(near_room)
	var wall := room.get_center() + room.size * normal * 0.5
	# Some kitchen units cover the centre of the wall. The upper sample
	# looks at exposed plaster above even the 2.21 m wardrobes.
	var eye := wall - normal * (0.92 if upper else 1.12)
	var y := plan.height - 0.22 if upper else 1.55
	camera.look_at_from_position(plan.world(eye, y), plan.world(wall, y if upper else 1.51))
	camera.reset_physics_interpolation()
	var flags: Dictionary = homes.settings[plan.lot]
	for key in plan.rooms:
		flags[key] = false
	for i in 12:
		await RenderingServer.frame_post_draw
	var label := plan.lot + "_" + near_room + ("_upper" if upper else "")
	var dark := await _read(label + "_off")
	var lamps_ok := _lit_as_expected(plan, "")
	flags[far_room] = true
	var far_delta := _difference(dark, await _read(label + "_other"))
	lamps_ok = lamps_ok and _lit_as_expected(plan, far_room)
	flags[far_room] = false
	flags[near_room] = true
	var local_delta := _difference(dark, await _read(label + "_local"))
	lamps_ok = lamps_ok and _lit_as_expected(plan, near_room)
	flags.clear()
	# Allow one 8-bit level for rounding. The positive control also rules
	# out a black viewport or a sample of a room that failed to load.
	var good := lamps_ok and far_delta <= 1.0 and local_delta > 5.0
	checks += 1
	if not good:
		failures += 1
	print(
		(
			"WALL %s facing %s  other=%.4f local=%.4f  %s"
			% [label, far_room, far_delta, local_delta, "pass" if good else "FAIL"]
		)
	)


func _lit_as_expected(plan: HomePlan, room: String) -> bool:
	if not homes.active.has(plan.lot):
		return false
	var found := room.is_empty()
	for fixture in homes.active[plan.lot].fixtures:
		var lamp: OmniLight3D = fixture.lamp
		var on := lamp.is_visible_in_tree() and lamp.light_energy > 0.0
		if on != (fixture.key == room):
			return false
		found = found or on
	return found


func _read(label: String) -> PackedByteArray:
	for i in 4:
		await RenderingServer.frame_post_draw
	var photo := root.get_texture().get_image()
	if not folder.is_empty() and photo.save_png(folder.path_join(label + ".png")) != OK:
		push_error("Cannot save " + label)
		quit(1)
	var size := photo.get_size()
	var region := Rect2i(size.x / 4, size.y * 3 / 10, size.x / 2, size.y * 4 / 10)
	var patch := photo.get_region(region)
	patch.convert(Image.FORMAT_RGB8)
	return patch.get_data()


func _difference(a: PackedByteArray, b: PackedByteArray) -> float:
	var total := 0
	for i in a.size():
		total += absi(a[i] - b[i])
	return float(total) / a.size()
