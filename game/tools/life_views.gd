extends SceneTree
## Look at the townspeople and the traffic, or at the town from above.
##
##   godot --path game --script res://tools/life_views.gd -- --world=town --no-title
##       --out=<folder> [--view=name:px,py,pz:tx,ty,tz:fov ...] [--top=name:x,z,metres ...] [--wait=seconds]
##
## A view starting with "@name" follows a person or a car: the position and the
## target are then offsets from it, in its own axes (+z ahead).

func _initialize() -> void:
	_run.call_deferred()


func _vector(text: String) -> Vector3:
	var p := text.split_floats(",")
	return Vector3(p[0], p[1], p[2])


func _run() -> void:
	change_scene_to_file("res://main.tscn")
	await process_frame
	await process_frame
	var world: Node
	while world == null or not world.get("is_built"):
		await process_frame
		world = get_first_node_in_group("outdoor_world")
	var main := current_scene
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
	var wait := 1.0
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out = arg.get_slice("=", 1)
		elif arg.begins_with("--wait="):
			wait = float(arg.get_slice("=", 1))
	for arg in OS.get_cmdline_user_args():
		var top := arg.begins_with("--top=")
		if not (top or arg.begins_with("--view=")):
			continue
		var p := arg.substr(arg.find("=") + 1).split(":")
		var follow: Node3D
		cam.projection = Camera3D.PROJECTION_PERSPECTIVE
		if top:
			var c := p[1].split_floats(",")
			cam.projection = Camera3D.PROJECTION_ORTHOGONAL
			cam.size = c[2]
			cam.look_at_from_position(Vector3(c[0], 60.0, c[1]), Vector3(c[0], 0.0, c[1]), Vector3(0, 0, -1))
		else:
			cam.fov = float(p[3])
			if p[0].begins_with("@"):
				follow = world.find_child(p[0].substr(1).get_slice("/", 0), true, false)
				if follow == null:
					print("VIEW nobody called ", p[0])
					continue
			else:
				cam.look_at_from_position(_vector(p[1]), _vector(p[2]))
		var until := Time.get_ticks_msec() + int(wait * 1000.0)
		var frames := 0
		while Time.get_ticks_msec() < until or frames < 3:
			if follow:
				cam.look_at_from_position(follow.global_transform * _vector(p[1]), follow.global_transform * _vector(p[2]))
			await process_frame
			frames += 1
		await RenderingServer.frame_post_draw
		var path := out.path_join(p[0].trim_prefix("@").replace("/", "_") + ".png")
		root.get_viewport().get_texture().get_image().save_png(path)
		print("VIEW ", path)
	quit()
