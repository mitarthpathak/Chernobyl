extends SceneTree
## Fixed cameras outside the original town plus live third-person input.
## --path game --fixed-fps 12 --script res://tools/world_views.gd -- --world=town
## --no-title --quality=low --preset=1000_clear --out=/absolute/dir [--only=a,b]
const VIEWS := {
	"west_exit": [Vector3(-19.5, 1.25, 11.0), Vector3(-54.0, 1.15, 17.0)],
	"west_road": [Vector3(-27.1, 1.2, 15.0), Vector3(-60.0, 0.65, 13.5)],
	"porch_12": [Vector3(-13.1, 1.23, 6.35), Vector3(-15.2, 1.18, 0.5)],
	"porch_15": [Vector3(-9.8, 1.20, 20.1), Vector3(-8.45, 1.35, 25.0)],
	"porch_13": [Vector3(-23.4, 1.24, 19.1), Vector3(-23.2, 1.15, 23.1)],
	"porch_3": [Vector3(-1.25, 1.25, 48.4), Vector3(-6.7, 1.15, 49.3)],
	"back_alley": [Vector3(-22.0, 1.25, -13.6), Vector3(-35.0, 0.7, -20.5)],
	"north_edge": [Vector3(3.8, 1.2, -12.8), Vector3(-3.4, 1.0, -31.1)],
	"mill_works": [Vector3(1.1, -1.56, 132.4), Vector3(-18.0, -1.0, 127.6)],
	"market": [Vector3(-42.5, 1.21, 11.2), Vector3(-62.0, 1.1, -1.2)],
	"school": [Vector3(-55.3, 1.18, 19.8), Vector3(-68.0, 1.8, 29.7)],
	"above": [Vector3(-30, 77, 78), Vector3(-30, 0, 12)],
	"west_overview": [Vector3(-16.0, 17.5, 19.7), Vector3(-65.0, 0.5, 11.0)],
}
var out := ""
var only: PackedStringArray
var spot := Vector3(-6.0, -0.45, 14.0)
var main: Node
var p: CharacterBody3D
var camera: Camera3D
var preset := "1000_clear"


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out = arg.get_slice("=", 1)
		if arg.begins_with("--only="):
			only = arg.get_slice("=", 1).split(",")
		if arg.begins_with("--preset="):
			preset = arg.get_slice("=", 1)
	if not "--world=town" in OS.get_cmdline_user_args() or out.is_empty():
		push_error("Expected --world=town and --out=/absolute/dir")
		quit(2)
		return
	if DirAccess.make_dir_recursive_absolute(out) != OK:
		push_error("Could not create " + out)
		quit(1)
		return
	change_scene_to_file("res://main.tscn")
	await scene_changed
	main = current_scene
	DisplayServer.window_set_size(Vector2i(1280, 720))
	while not main.get_node_or_null("GameFeel"):
		await process_frame
	p = main.get("player")
	for k in ["_hud", "_prompt"]:
		main.get(k).visible = false
	for i in 6:
		await process_frame
	p.global_position = spot
	p.face(PI * 0.5)
	p.velocity = Vector3.ZERO
	p.reset_physics_interpolation()
	await _shot("third", 12)
	Input.action_press("move_forward")
	await _shot("walk", 12)
	Input.action_press("run")
	await _shot("running", 12)
	Input.action_release("move_forward")
	Input.action_release("run")
	p.force_aim = true
	await _shot("aim", 10)
	p.set_first_person(true)
	await _shot("first", 8)
	p.force_aim = false
	p.set_first_person(false)
	p.global_position = spot
	p.face(PI)
	p.reset_physics_interpolation()
	camera = Camera3D.new()
	camera.fov = 43.0
	main.add_child(camera)
	camera.make_current()
	for i in 8:
		await process_frame
	spot = p.global_position
	var poses := {
		"worker_front": [Vector3(1.25, 1.5, 2.4), Vector3(0, 0.98, 0)],
		"worker_back": [Vector3(-0.9, 1.60, -2.35), Vector3(0, 0.98, 0)],
		"portrait": [Vector3(0.43, 1.66, 0.94), Vector3(0, 1.47, 0.0)],
		"coat": [Vector3(0.4, 1.4, -1.25), Vector3(0.0, 1.31, 0.0)],
		"hands": [Vector3(-0.84, 1.37, 0.85), Vector3(0.0, 1.24, 0.38)],
		"grip": [Vector3(0.9, 1.68, 0.7), Vector3(0, 1.47, 0.3)],
	}
	for view in poses:
		var pair: Array = poses[view]
		camera.look_at_from_position(spot + pair[0], spot + pair[1])
		camera.reset_physics_interpolation()
		if view == "grip":
			p.force_aim = true
		await _shot(view, 8)
	p.force_aim = false
	p.visible = false
	camera.fov = 72.0
	for view in VIEWS:
		var pair: Array = VIEWS[view]
		camera.look_at_from_position(pair[0], pair[1])
		camera.reset_physics_interpolation()
		await _shot(view, 7)
	await ErrorCatcher.quit_quietly(self)


func _shot(view: String, frames: int) -> void:
	if not only.is_empty() and not view in only and view in VIEWS:
		return
	for i in frames:
		await RenderingServer.frame_post_draw
	if not only.is_empty() and not view in only:
		return
	var file := "%s/%s_%s.png" % [out, view, preset]
	if root.get_texture().get_image().save_png(file) != OK:
		push_error("Could not write " + file)
		quit(1)
		return
	print(
		"SHOT ", file, " player ", p.global_position, " cam ", root.get_camera_3d().global_position
	)
