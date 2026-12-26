extends SceneTree
## Look at the weather: one load of the town, any number of pictures.
##
##   godot --path game --script res://tools/climate_views.gd -- --world=town --no-title
##       --climate=clear --out=<folder> --shot=name:storm:13:px,py,pz:tx,ty,tz:fov ... [--wait=seconds] [--flash]
##
## Each shot is a kind of weather, an hour, a place, a target and a field of
## view. The weather is shown as if it had gone on for a while. `--flash`
## catches every storm shot in the light of a stroke. Each line also says what
## the picture took to draw.

func _initialize() -> void:
	_run.call_deferred()


func _vector(text: String) -> Vector3:
	var p := text.split_floats(",")
	return Vector3(p[0], p[1], p[2])


func _run() -> void:
	change_scene_to_file("res://main.tscn")
	await process_frame
	await process_frame
	while current_scene == null or current_scene.get_node_or_null("Climate") == null:
		await process_frame
	var main := current_scene
	var climate: Node = main.get_node("Climate")
	var presets: Node = main.get_node("LightingPresets")
	for i in 5:
		await process_frame
	var toast := main.get_node("LightingPresets").get("_toast") as Label
	if toast:
		toast.self_modulate.a = 0.0                   # "03:00 Rain" across the picture
	for n in ["_hud", "_prompt", "player"]:
		var node = main.get(n)
		if node:
			node.visible = false
	var cam := Camera3D.new()
	cam.far = 600.0
	cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	main.add_child(cam)
	cam.make_current()
	var out := "user://"
	var wait := 0.8
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out = arg.get_slice("=", 1)
		elif arg.begins_with("--wait="):
			wait = float(arg.get_slice("=", 1))
	DirAccess.make_dir_recursive_absolute(out)
	for arg in OS.get_cmdline_user_args():
		if not arg.begins_with("--shot="):
			continue
		var p := arg.substr(arg.find("=") + 1).split(":")
		presets.set("time_hours", float(p[2]))
		climate.call("choose", p[1], true, false)
		presets.call("_show_target")
		climate.call("settle")
		cam.fov = float(p[5])
		cam.look_at_from_position(_vector(p[3]), _vector(p[4]))
		var until := Time.get_ticks_msec() + int(wait * 1000.0)
		var frames := 0
		while Time.get_ticks_msec() < until or frames < 6:
			await process_frame
			frames += 1
		if p[1] == "storm" and "--flash" in OS.get_cmdline_user_args():
			climate.get("lightning").call("strike", cam.global_position, 420.0, atan2(cam.global_basis.z.x, cam.global_basis.z.z) + PI)
			await process_frame
			await process_frame
		await RenderingServer.frame_post_draw
		var path := out.path_join(p[0] + ".png")
		root.get_viewport().get_texture().get_image().save_png(path)
		print("VIEW ", path, " ", climate.call("describe"), "   draws %d, triangles %d thousand" % [
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME) / 1000])
	quit()
