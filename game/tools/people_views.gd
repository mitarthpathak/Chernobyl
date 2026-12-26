extends SceneTree
## Look at the people: one load of the town, any number of pictures.
##
##   godot --path game --script res://tools/people_views.gd -- --world=town --no-title --out=<folder>
##       --shot=name:weather:hour:who:stop:angle:distance:height:fov[:aim] ... [--wait=seconds]
##
## `who` is put at one of the stops of that hour (town_cast.gd) and looked at
## from `angle` degrees off the way they face (0 from in front, 90 from their
## left), at `aim` metres above their feet. "w3" instead of a stop: on the way there, three seconds after setting
## off from the one before.

func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	change_scene_to_file("res://main.tscn")
	await process_frame
	await process_frame
	while current_scene == null or current_scene.get_node_or_null("Climate") == null:
		await process_frame
	var main := current_scene
	while main.find_child("Townsfolk", true, false) == null or main.find_child("StreetTraffic", true, false) == null:
		await process_frame
	var folk := main.find_child("Townsfolk", true, false) as Townsfolk
	for i in 30:
		await physics_frame
	var climate: Node = main.get_node("Climate")
	var presets: Node = main.get_node("LightingPresets")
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
	var wait := 1.0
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
		folk._hours(true)
		var who := folk.person(p[3])
		if who.stops.is_empty():
			print("VIEW ", p[3], " is at home")
			continue
		var stop := int(p[4].trim_prefix("w")) % who.stops.size()
		if p[4].begins_with("w"):
			who.be_there((stop + who.stops.size() - 1) % who.stops.size())
			who.go(stop)
			cam.global_position = who.position + Vector3(0, 2, 8)
			for i in 220:
				who.step(1.0 / 60.0)
				who.body.advance(1.0 / 60.0, 0.0)
		else:
			who.be_there(stop)
			for i in 90:                                         # settle into what they do, take the umbrella up
				who.body.advance(1.0 / 60.0, 0.0)
				if i % 20 == 0:
					who.feel_weather(climate as Climate)
		var yaw := who.rotation.y + deg_to_rad(float(p[5]))
		var foot := Vector3(who.position.x, who.position.y, who.position.z)
		cam.fov = float(p[8])
		var aim := float(p[9]) if p.size() > 9 else (0.75 if who.state == "sit" else 1.0)
		cam.look_at_from_position(foot + Vector3(sin(yaw), 0, cos(yaw)) * float(p[6]) + Vector3(0, float(p[7]), 0), foot + Vector3(0, aim, 0))
		var until := Time.get_ticks_msec() + int(wait * 1000.0)
		var frames := 0
		while Time.get_ticks_msec() < until or frames < 6:
			await process_frame
			frames += 1
			if p[4].begins_with("w"):
				foot = who.position
				cam.look_at_from_position(foot + Vector3(sin(yaw), 0, cos(yaw)) * float(p[6]) + Vector3(0, float(p[7]), 0), foot + Vector3(0, aim, 0))
		await RenderingServer.frame_post_draw
		root.get_viewport().get_texture().get_image().save_png(out.path_join(p[0] + ".png"))
		print("VIEW %s: %s %s, %s, holds %s" % [p[0], who.who, who.state, who.body.clip, who.body.holds.map(func(h): return h.thing)])
	quit()
