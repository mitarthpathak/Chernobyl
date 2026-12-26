extends SceneTree
## Look at the cars of the town: one load, any number of pictures.
##
##   godot --path game --script res://tools/car_views.gd -- --world=town --no-title
##       --out=<folder> --shot=name:foggy:3:scene:px,py,pz:tx,ty,tz:fov ... [--wait=seconds] [--torch]
##
## Each shot is a kind of weather, an hour, a scene, a place, a target and a
## field of view. Scenes:
##   -                      the town as it is
##   four@s  four@s,1       the last bus, s metres along its way; with 1 it stands there, door open,
##   four@s,2,t             t seconds after the fog began to close over it
##   seat@x,z,degrees,v     the player's own car there, seen from the seat, at v m/s; instead of place
##   behind@x,z,degrees,v   and target give where they look: yaw:pitch:0 (radians); behind is the other view
##   mine@x,z,degrees,v     the same car, seen from place
##   walk@x,z,x2,z2,s       s seconds pass first (undrawn, so they pass quickly), and the player walks
##                          from one place to the other: for tracks in the snow
##   near@deer,s,far,high,degrees   s seconds pass, then the camera stands that far from an animal
##                          (deer, dog, cat, rabbit, squirrel, screech_owl, barn_owl) and looks at it; place and target are not
##                          used. With ,x,z behind it the animal is put there first, and stays
##   chase@s,far,high,degrees   s seconds pass, then the camera goes along with a car that is on its way
##                          (,5 behind it: one that does at least 5 m/s; ,0: also one that waits at a corner)
##   geese@s                the geese, s seconds after they set out, seen from place
##   children@s             the school bus, s seconds after its voices have stopped

var main: Node
var traffic: StreetTraffic
var player: CharacterBody3D
var cam: Camera3D
var geese: Birds


func _initialize() -> void:
	_run.call_deferred()


func _vector(text: String) -> Vector3:
	var p := text.split_floats(",")
	return Vector3(p[0], p[1], p[2])


func _run() -> void:
	change_scene_to_file("res://main.tscn")
	await process_frame
	await process_frame
	while current_scene == null or current_scene.find_child("Wildlife", true, false) == null:
		await process_frame
	main = current_scene
	var climate: Node = main.get_node("Climate")
	var presets: Node = main.get_node("LightingPresets")
	traffic = main.find_child("StreetTraffic", true, false)
	player = main.get("player")
	for i in 30:
		await process_frame
	var toast := presets.get("_toast") as Label
	if toast:
		toast.self_modulate.a = 0.0
	for n in ["_hud", "_prompt"]:
		if main.get(n):
			main.get(n).visible = false
	traffic.set_physics_process(false)
	cam = Camera3D.new()
	cam.far = 600.0
	cam.near = 0.03
	cam.cull_mask = 0xFFFFF & ~HouseLights.ACTOR_LAYER          # the player is where the camera is
	cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	main.add_child(cam)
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
		main.find_child("Townsfolk", true, false)._hours(true)
		traffic._clock(true)
		var scene := p[3].get_slice("@", 0)
		var data := p[3].get_slice("@", 1).split_floats(",") if "@" in p[3] else PackedFloat64Array()
		if MyCar.at_wheel:
			MyCar.at_wheel.get_out(Vector3(3, 0.5, -3))
		if traffic.line_four.bus:
			traffic.line_four.vanish(false)
			await process_frame
		if scene in ["seat", "behind", "mine"]:
			await _sit(scene, data)
			if scene != "mine":
				traffic.mine._look_at = Vector2(float(p[4]), float(p[5]))
		if not scene in ["seat", "behind"]:
			cam.fov = float(p[6])
			cam.look_at_from_position(_vector(p[4]), _vector(p[5]))
			cam.make_current()
			if scene != "mine":
				player.set_physics_process(false)
				player.global_position = cam.global_position - Vector3(0, 1.6, 0)
		if scene == "walk":
			await _walk(data)
		if scene == "near":
			await _near(p[3].get_slice("@", 1).split(","))
		if player.get("flashlight"):
			var torch := player.get("flashlight") as Light3D
			torch.visible = "--torch" in OS.get_cmdline_user_args()
			if torch.visible:                                # held by the camera, not by the player
				player.set_process(false)
				torch.top_level = true
				torch.global_transform = cam.global_transform
		if scene == "four":
			_four(data)
		if scene == "chase":
			await _chase(data)
		if scene == "geese":
			var birds := main.find_child("Birds", true, false) as Birds
			birds.send_geese()
			birds._geese_t = data[0]
			geese = birds
		if scene == "children":
			var bus := main.find_children("*", "SchoolBus", true, false)[0] as SchoolBus
			bus.ride()
			bus._voices.stop()
			bus._flash = 0.55 * 7.0 - data[0]
		var until := Time.get_ticks_msec() + int(wait * 1000.0)
		var frames := 0
		while Time.get_ticks_msec() < until or frames < 8:
			if scene in ["seat", "behind"]:
				traffic.mine._look_still = -9.0
			if scene == "geese":
				cam.look_at(geese._geese_from + geese._geese_way * (13.0 * geese._geese_t - 9.0))
			await process_frame
			frames += 1
		await RenderingServer.frame_post_draw
		var path := out.path_join(p[0] + ".png")
		root.get_viewport().get_texture().get_image().save_png(path)
		print("VIEW ", path, " ", climate.call("describe"), "   draws %d" % RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
	quit()


func _walk(data: PackedFloat64Array) -> void:
	var from := Vector2(data[0], data[1])
	var way := Vector2(data[2], data[3]) - from
	var stays := player.global_position
	await _pass_time(data[4], func(share: float) -> void:
		var at := from + way * minf(share * 1.1, 1.0)
		player.global_position = Vector3(at.x, Climate.current.heights.at(at.x, at.y), at.y)
		Climate.current.tracks._walk(player, "boot", 0.72, 0.10))
	player.global_position = stays


## The town goes on for so many seconds, without being drawn.
func _pass_time(seconds: float, meanwhile := Callable()) -> void:
	root.disable_3d = true
	traffic.set_physics_process(true)
	Engine.time_scale = 4.0
	Engine.max_physics_steps_per_frame = 32
	var gone := 0.0
	while gone < seconds:
		await physics_frame
		gone += 1.0 / Engine.physics_ticks_per_second
		if meanwhile.is_valid():
			meanwhile.call(gone / seconds)
	Engine.time_scale = 1.0
	root.disable_3d = false
	traffic.set_physics_process(false)


func _near(data: PackedStringArray) -> void:
	player.global_position = Vector3(0, -60, 0)                      # nobody there to run from
	await _pass_time(float(data[1]))
	var wild := main.find_child("Wildlife", true, false) as Wildlife
	for a in wild.animals:
		if a.kind == data[0] and (a.visible or data.size() > 6):
			if data.size() > 6:
				a.visible = true
				a.stop()
				a.put(wild.map.on_ground(float(data[5]), float(data[6])), deg_to_rad(20.0))
				for i in 10:
					a.clips.advance(0.05)
			var at := a.global_position + Vector3(0, 0.6 if a.kind == "deer" else 0.15, 0)
			var way := deg_to_rad(float(data[4]))
			var from := at + Vector3(sin(way), 0, cos(way)) * float(data[2])
			from.y = Climate.current.heights.at(from.x, from.z) + float(data[3]) if Climate.current.heights.at(from.x, from.z) < 1.5 else at.y + float(data[3])
			cam.look_at_from_position(from, at)
			if a.kind == "squirrel" or data.size() > 6:              # it would be up the tree at once
				wild.process_mode = Node.PROCESS_MODE_DISABLED
			else:
				player.global_position = from - Vector3(0, 1.6, 0)
			print("NEAR %s at %.1v, state %s" % [data[0], a.global_position, a.get("state")])
			return
	print("NEAR no %s about" % data[0])


func _chase(data: PackedFloat64Array) -> void:
	player.global_position = Vector3(2.0, -0.4, 6.0)
	await _pass_time(data[0])
	var best: StreetCar = null
	var least := data[4] if data.size() > 4 else 3.5
	for i in 60:                                                     # until one comes by
		for c: StreetCar in get_nodes_in_group("street_cars"):
			if c.is_visible_in_tree() and c.running and absf(c.speed) >= least and traffic.drives.any(func(d): return d.car == c) and absf(c.global_position.x) < 45.0:
				best = c
		if best:
			break
		await _pass_time(1.5)
	if best == null:
		print("CHASE nobody is on the road")
		return
	traffic.set_physics_process(true)
	var way := Vector3(sin(deg_to_rad(data[3])), 0, cos(deg_to_rad(data[3])))
	for i in 26:
		var at := best.global_position + best.global_basis.z * 1.3 + Vector3.UP * 0.7
		cam.look_at_from_position(at + best.global_basis * way * data[1] + Vector3.UP * data[2], at)
		player.global_position = cam.global_position - Vector3(0, 1.6, 0)
		await process_frame
	traffic.set_physics_process(false)
	print("CHASE %s at %.1v, %.1f m/s" % [best.kind, best.global_position, best.speed])


func _four(data: PackedFloat64Array) -> void:
	var l := traffic.line_four
	l.come()
	l.set_physics_process(false)
	l.drive.s = data[0]
	l._place()
	l.bus.reset_physics_interpolation()
	l.bus.signal_to(l.route.turn[int(data[0] / StreetTraffic.STEP)])
	for r: Array in l._riders:
		r[3] = 1.0 if l.bus.global_position.distance_to(player.global_position) < 17.0 else 0.0
	if data.size() > 1 and data[1] == 2.0:
		l.vanish(true)
		l._cloud.preprocess = data[2]                        # as it is then, standing still
		l._cloud.speed_scale = 0.0
		l._cloud.restart()
		for i in int(data[2] * 50.0):
			if l.bus:
				l._fade(0.02)
	elif data.size() > 1:
		l.bus.open_door(1.0)
		l.bus.braking = true
		l.bus._show_lamps()


func _sit(scene: String, data: PackedFloat64Array) -> void:
	var car := traffic.mine
	car.told = {"gas": 0.0}
	car.global_position = Vector3(data[0], -0.4, data[1])
	car._yaw = deg_to_rad(data[2])
	car._warm = true
	car.get_in(player)
	car.start(car._dark())
	car._lit = car._dark()
	car.set_view(scene == "seat")
	for i in 60:
		await physics_frame
	var v := data[3] if data.size() > 3 else 0.0
	if v > 0.0:
		car.velocity = Vector3(sin(car._yaw), 0, cos(car._yaw)) * v
		car.told = {"gas": 0.3}
