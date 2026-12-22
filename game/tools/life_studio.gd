extends SceneTree
## The townspeople and the cars alone, under a plain sky: quick to draw, for
## judging faces, clothes, motion and paint without the town round them.
##
##   godot --path game --script res://tools/life_studio.gd -- --out=<folder>
##       [--people=ruth:talk:1.5,danny:walk_b:0.4] [--car=sedan:glen] [--close] [--night]
##
## People stand in a row; each is name:clip:second. --close frames the faces.

func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var stage := Node3D.new()
	root.add_child(stage)
	current_scene = stage
	var night := "--night" in OS.get_cmdline_user_args()
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	var sky := Sky.new()
	var look := ProceduralSkyMaterial.new()
	look.sky_top_color = Color(0.42, 0.50, 0.60)
	look.sky_horizon_color = Color(0.72, 0.74, 0.76)
	look.ground_bottom_color = Color(0.16, 0.15, 0.14)
	look.ground_horizon_color = Color(0.55, 0.55, 0.54)
	sky.sky_material = look
	env.environment.background_mode = Environment.BG_SKY
	env.environment.sky = sky
	env.environment.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.environment.ambient_light_energy = 0.03 if night else 0.8
	env.environment.background_energy_multiplier = 0.03 if night else 1.0
	stage.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-42, -38, 0)
	sun.light_energy = 0.03 if night else 1.5
	sun.light_color = Color(1.0, 0.95, 0.87)
	sun.shadow_enabled = true
	stage.add_child(sun)
	var floor_mesh := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(60, 60)
	floor_mesh.mesh = plane
	var tar := StandardMaterial3D.new()
	tar.albedo_color = Color(0.17, 0.17, 0.17)
	tar.roughness = 0.9
	floor_mesh.material_override = tar
	stage.add_child(floor_mesh)
	var cam := Camera3D.new()
	stage.add_child(cam)
	cam.make_current()
	var out := "user://"
	var close := "--close" in OS.get_cmdline_user_args()
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out = arg.get_slice("=", 1)
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--people="):
			await _people(stage, cam, arg.get_slice("=", 1).split(","), close, out)
		elif arg.begins_with("--car="):
			await _car(stage, cam, arg.get_slice("=", 1), night, out)
	quit()


func _shoot(path: String) -> void:
	for i in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_viewport().get_texture().get_image().save_png(path)
	print("STUDIO ", path)


func _people(stage: Node3D, cam: Camera3D, wanted: PackedStringArray, close: bool, out: String) -> void:
	var x := 0.0
	var row: Array[Node3D] = []
	for w in wanted:
		var p := w.split(":")
		var sex := "f" if p[0] in ["ruth", "carol", "diane", "joan"] else "m"
		var body := Townsperson.model(p[0])
		stage.add_child(body)
		body.position.x = x
		x += 0.75
		var clips := Townsperson.clip_player(body, sex)
		clips.play(p[1] if p.size() > 1 else "idle")
		clips.advance(float(p[2]) if p.size() > 2 else 1.0)
		row.append(body)
	if close:
		for body in row:
			var bones := body.get_node("Skeleton3D") as Skeleton3D
			var head := body.position + bones.get_bone_global_pose(bones.find_bone("Bip01 Head")).origin + Vector3(0, 0.07, 0)
			cam.fov = 24.0
			cam.look_at_from_position(head + Vector3(0.28, 0.02, 1.15), head)
			for other in row:
				other.visible = other == body
			await _shoot(out.path_join("face_%s.png" % wanted[row.find(body)].get_slice(":", 0)))
	else:
		cam.fov = 30.0
		var middle := (x - 0.75) / 2.0
		cam.look_at_from_position(Vector3(middle, 1.35, 2.2 + x * 1.05), Vector3(middle, 0.92, 0))
		await _shoot(out.path_join("people_%s.png" % wanted[0].get_slice(":", 0)))
	for body in row:
		body.free()


func _car(stage: Node3D, cam: Camera3D, wanted: String, night: bool, out: String) -> void:
	var p := wanted.split(":")
	var car := StreetCar.new()
	var paint: Color = {"sedan": Color(0.085, 0.13, 0.20), "wagon": Color(0.20, 0.035, 0.035), "pickup": Color(0.36, 0.35, 0.31)}[p[0]]
	car.setup(p[0], paint, 1, p[1] if p.size() > 1 else "", "f" if p.size() > 1 and p[1] == "joan" else "m")
	stage.add_child(car)
	car.start(night)
	for i in 40:
		car.moved(0.02, 0.35, 0.05)
	cam.fov = 36.0
	for view: Array in [["front", Vector3(3.6, 1.55, 7.2), Vector3(0, 0.62, 1.3)], ["rear", Vector3(-3.4, 1.6, -4.6), Vector3(0, 0.62, 1.0)],
			["driver", Vector3(1.75, 1.35, 3.0), Vector3(0.35, 0.95, 1.2)], ["glass", Vector3(0.35, 1.5, 4.6), Vector3(0.3, 0.98, 1.2)]]:
		cam.look_at_from_position(view[1], view[2])
		await _shoot(out.path_join("%s_%s%s.png" % [p[0], view[0], "_night" if night else ""]))
	car.free()
