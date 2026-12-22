extends SceneTree
## The rifle slung (G in the game): the character on its own, standing and
## walking, from behind, the side and the front.
##
##   godot --path game --script res://tools/holster_check.gd
##
## Writes res://screenshots/holster_<pose>_<view>.png. Needs a window (not
## --headless): it renders.
## --out=/absolute/dir redirects the PNGs. --step-poses holds the same
## animation frame while the camera moves around the player.

const OUT := "res://screenshots"


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var world := Node3D.new()
	root.add_child(world)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.32, 0.34, 0.36)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.6, 0.62, 0.66)
	env.environment.ambient_light_energy = 0.7
	env.environment.tonemap_mode = Environment.TONE_MAPPER_AGX
	world.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-40, 30, 0)
	sun.light_energy = 1.6
	sun.shadow_enabled = true
	world.add_child(sun)
	var floor_mesh := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(8, 8)
	floor_mesh.mesh = plane
	world.add_child(floor_mesh)

	var rig := CharacterRig.create()
	if rig == null:
		print("CHECK FAIL: no character")
		quit(1)
		return
	world.add_child(rig)
	var cam := Camera3D.new()
	cam.fov = 40.0
	world.add_child(cam)
	cam.make_current()
	var out := OUT
	var stepped := "--step-poses" in OS.get_cmdline_user_args()
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out = arg.trim_prefix("--out=")
	if DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out)) != OK:
		push_error("Cannot create " + out)
		quit(1)
		return
	var tree := rig.model.get_node("AnimationTree") as AnimationTree
	if stepped:
		tree.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	rig.set_equipped(false)
	for pose in [["idle", Vector3.ZERO], ["walk", Vector3(0, 0, -CharacterRig.WALK_SPEED)],
			["sprint", Vector3(0, 0, -CharacterRig.RUN_SPEED)]]:
		var velocity: Vector3 = pose[1]
		for i in 50 + int(OS.get_cmdline_user_args().has("--late")) * 7:
			rig.update(velocity, true, 1.0 / 60.0)
			if stepped:
				tree.advance(1.0 / 60.0)
			else:
				await process_frame
		if stepped:
			await process_frame
			await process_frame
		for view in [["back", Vector3(0.5, 1.45, 2.6)], ["side", Vector3(2.8, 1.3, 0.2)],
				["front", Vector3(-0.4, 1.3, -2.8)], ["back_close", Vector3(0.35, 1.55, 1.3)],
				["face", Vector3(-0.12, 1.66, -0.75)], ["face_side", Vector3(-0.6, 1.64, -0.45)]]:
			var close: bool = String(view[0]).begins_with("face")
			var head := rig.eye_position() + Vector3(0, -0.04, 0.03)
			cam.fov = 30.0 if close else 40.0
			cam.look_at_from_position(
				head + (view[1] - Vector3(0, 1.66, 0)) if close else view[1],
				head if close else Vector3(0, 1.05, 0)
			)
			await process_frame
			await RenderingServer.frame_post_draw
			var image := root.get_viewport().get_texture().get_image()
			var path := "%s/holster_%s_%s.png" % [out, pose[0], view[0]]
			if image.save_png(path) != OK:
				push_error("Could not save " + path)
				quit(1)
				return
		print("CHECK %s: rifle on %s at %s, arms weight %.2f" % [pose[0], rig.rifle.get_parent().name,
			rig.rifle.global_position, rig.arms.weight if rig.arms else -1.0])
	quit()
