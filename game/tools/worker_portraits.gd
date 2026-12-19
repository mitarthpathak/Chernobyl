extends SceneTree
## Matched photos under a neutral sky, with the actual in-game skinned meshes.
## --script res://tools/worker_portraits.gd -- --out=/tmp/worker [--stock-worker]
## Advance the tree by hand so lighting, grip and pose match between captures.

const TICK := 1.0 / 60.0

var _out := "user://worker"
var _only := PackedStringArray()
var _cam := Camera3D.new()
var _actor: CharacterRig
var _tree: AnimationTree
var _stage := Node3D.new()


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			_out = arg.trim_prefix("--out=")
		if arg.begins_with("--only="):
			_only = arg.trim_prefix("--only=").split(",")
	if DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_out)) != OK:
		quit(1)
		return
	root.add_child(_stage)
	_light_stage()
	_actor = CharacterRig.create()
	if _actor == null or _actor.rifle == null:
		quit(1)
		return
	_stage.add_child(_actor)
	_tree = _actor.model.get_node("AnimationTree")
	_tree.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	_stage.add_child(_cam)
	_cam.make_current()
	_cam.near = 0.035
	_cam.far = 25.0
	root.mesh_lod_threshold = 0.0
	await _pose(false, false, Vector3.ZERO, 50)
	var head := _actor.eye_position() + Vector3(0, -0.024, 0.041)
	await _shot("portrait", head, Vector3(-0.39, 0.025, -0.94), 22.0)
	await _shot("profile", head, Vector3(0.86, 0.06, -0.43), 23.0)
	await _shot("collar", head, Vector3(-0.54, 0.18, 0.86), 27.0)
	await _shot("front", Vector3(0, 1.33, 0), Vector3(-0.39, 0.08, -1.73), 33.0)
	await _shot("back", Vector3(0, 1.31, 0), Vector3(0.81, 0.17, 1.67), 35.0)
	await _shot("sling", Vector3(0, 1.3, 0), Vector3(-1.95, 0.10, 0.32), 34.0)
	await _shot("full", Vector3(0, 0.91, 0), Vector3(1.08, 0.28, -3.37), 32.0)
	await _shot("boots", Vector3(0, 0.3, 0), Vector3(-0.9, 0.0, -1.32), 25.0)
	await _pose(true, false, Vector3.ZERO, 38)
	var grip := _actor.rifle.global_position
	await _shot("gloves", grip + Vector3(-0.045, 0.0, -0.19), Vector3(0.93, 0.17, -0.45), 24.0)
	await _pose(true, true, Vector3.ZERO, 36)
	await _shot("aim", _actor.eye_position() + Vector3(0, -0.13, -0.23),
			Vector3(-0.99, 0.03, -0.99), 34.0)
	await _shot("grip", _actor.rifle.global_position + Vector3(0, 0, -0.23),
			Vector3(-0.56, -0.18, -0.55), 31.0)
	await _pose(false, false, Vector3.FORWARD * CharacterRig.RUN_SPEED, 43)
	await _shot("stride", Vector3(0, 0.93, 0), Vector3(-2.9, 0.1, -1.36), 35.0)
	quit()


func _pose(armed: bool, aim: bool, velocity: Vector3, ticks: int) -> void:
	_actor.set_equipped(armed)
	_actor.aiming = aim
	for i in ticks:
		_actor.update(velocity, true, TICK)
		_tree.advance(TICK)
	await process_frame
	await process_frame


func _shot(label: String, target: Vector3, offset: Vector3, fov: float) -> void:
	if _only.size() > 0 and not _only.has(label):
		return
	_cam.fov = fov
	_cam.look_at_from_position(target + offset, target)
	await process_frame
	await RenderingServer.frame_post_draw
	var path := _out.path_join(label + ".png")
	var err := root.get_texture().get_image().save_png(path)
	if err != OK:
		push_error("Could not save %s" % path)
		quit(1)
	print("Portrait ", label, "  ", _cam.position, " towards ", target)


func _light_stage() -> void:
	root.msaa_3d = Viewport.MSAA_4X
	var world := WorldEnvironment.new()
	var env := Environment.new()
	world.environment = env
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("333c40")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("bac9d7")
	env.ambient_light_energy = 0.4
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	_stage.add_child(world)
	_light(Vector3(-2, 2.4, -3), Color("ffecce"), 1.1, true)
	_light(Vector3(2, 0.7, -1.8), Color("cedcea"), 0.25, false)
	_light(Vector3(2, 1.4, 1), Color("f7eee2"), 1.0, false)
	_backdrop()


func _backdrop() -> void:
	# A continuous dark grey sweep avoids a hard horizon behind the head.
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var sides := 64
	for ring in 15:
		var angle := clampf((ring - 1.0) / 12.0, 0.0, 1.0) * PI * 0.5
		var height := 7.0 if ring == 14 else 1.8 * (1 - cos(angle))
		var radius := 0.0 if ring == 0 else 3.2 + 1.8 * sin(angle)
		for i in sides:
			var a := TAU * i / sides
			var out := Vector3(cos(a), 0, sin(a))
			surface.set_normal(Vector3.UP * cos(angle) - out * sin(angle))
			surface.add_vertex(out * radius + Vector3.UP * height)
			if ring == 0:
				continue
			var p := (ring - 1) * sides + i
			var q := (ring - 1) * sides + (i + 1) % sides
			for index in [p, p + sides, q + sides]:
				surface.add_index(index)
			if ring > 1:
				for index in [p, q + sides, q]:
					surface.add_index(index)
	var floor_mesh := MeshInstance3D.new()
	var floor_mat := StandardMaterial3D.new()
	floor_mat.albedo_color = Color("343d3e")
	floor_mat.roughness = 1.0
	floor_mesh.material_override = floor_mat
	floor_mesh.mesh = surface.commit()
	floor_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_stage.add_child(floor_mesh)


func _light(offset: Vector3, colour: Color, energy: float, shadows: bool) -> void:
	var lamp := DirectionalLight3D.new()
	_stage.add_child(lamp)
	lamp.look_at_from_position(offset, Vector3.ZERO)
	lamp.light_color = colour
	lamp.light_energy = energy
	lamp.shadow_enabled = shadows
	lamp.directional_shadow_max_distance = 5.5
	lamp.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	lamp.shadow_normal_bias = 0.56
