extends SceneTree
## Matched surface and lighting closeups along the original route.
## --path game --resolution 1280x720 --fixed-fps 12 --script res://tools/road_views.gd
## -- --world=town --no-title --quality=low --preset=1000_clear --out=/absolute/dir
## --remaster matches the survey at four times. --views=a,b, --presets=x,y
## and --frames=5 also work independently. The original run stays unchanged.
const WEST := preload("res://tools/world_views.gd")
const EAST := preload("res://tools/town_views.gd")
const SURVEY := [
	"town", "west_road", "street", "porch_15", "market", "sky", "sun", "school",
	"kerb", "puddle", "repair_1", "pavement", "mill_facade", "tree_base", "sedan_close", "west_yard"
]
const WEATHER := ["1000_clear", "0300_foggy", "1700_clear", "0600_normal"]
const EXTRA := {
	"sky": [Vector3(4, 1.6, 14), Vector3(14, 9, 4)],
	"sun": [Vector3(4, 1.6, 14)],
	"pavement": [Vector3(-12, 1.15, 11), Vector3(-8, -0.28, 9.1)],
	"dip": [Vector3(-9.5, 0.48, 14.8), Vector3(-3.40, 0.72, 10.5)],
	"frontshop": [Vector3(11.6, 0.86, 17.6), Vector3(21.4, 1.40, 4.5)],
	"cross": [Vector3(3.7, 0.85, 15.8), Vector3(-1.1, 1.36, 3.6)],
}
const LOOKS := {
	"repair_1": [Vector3(-5.75, 1.25, 9.75), Vector3(-5.15, -.53, 12.33)],
	"repair_2": [Vector3(13.4, 1.13, 15.3), Vector3(8.52, -.5, 16.12)],
	"repair_mill": [Vector3(6.03, 1.37, 29.2), Vector3(3.13, -.54, 24.5)],
	"puddle": [Vector3(-12.85, 1.01, 16.8), Vector3(-10.18, -.46, 17.12)],
	"puddle_east": [Vector3(17.23, .68, 15.34), Vector3(17.78, -.5, 13.)],
	"patch_high": [Vector3(24.46, 1.33, 14.53), Vector3(26.2, -.48, 11.78)],
	"street": [Vector3(23., 1.60, 19.2), Vector3(19.6, 1.3, -.5)],
	"kerb": [Vector3(-8., 1.1, 15.5), Vector3(6., -.4, 10.)],
	"west_yard": [Vector3(-4.25, -1.60, 129.25), Vector3(-30., -1.65, 131.75)],
	"town": [Vector3(-1.23, 1.35, 13.72), Vector3(10.34, .13, 14.7)],
}


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var out := ""
	var remaster := "--remaster" in args
	var frames := 5 if remaster else 6
	var views := PackedStringArray(SURVEY if remaster else LOOKS.keys())
	var times := PackedStringArray(WEATHER if remaster else ["1000_clear", "0300_foggy"])
	var shots := LOOKS.duplicate()
	shots.merge(WEST.VIEWS)
	shots.merge(EAST.VIEWS)
	shots.merge(EXTRA)
	for arg in args:
		if arg.begins_with("--out="):
			out = arg.trim_prefix("--out=")
		elif arg.begins_with("--frames="):
			frames = arg.trim_prefix("--frames=").to_int()
		elif arg.begins_with("--views="):
			views = arg.trim_prefix("--views=").split(",", false)
		elif arg.begins_with("--presets="):
			times = arg.trim_prefix("--presets=").split(",", false)
	if views.is_empty() or times.is_empty() or frames < 1:
		push_error("Expected at least one view, preset and frame")
		quit(2)
		return
	for view in views:
		if not shots.has(view):
			push_error("Unknown view " + view)
			quit(2)
			return
	if not ("--world=town" in args and "--no-title" in args and out.is_absolute_path()):
		push_error("Expected --world=town --no-title --out=/absolute/dir")
		quit(2)
		return
	if DisplayServer.get_name() == "headless" or DirAccess.make_dir_recursive_absolute(out) != OK:
		push_error("Road views need a window and a writable output directory")
		quit(1)
		return
	change_scene_to_file("res://main.tscn")
	await scene_changed
	var main := current_scene
	while not main.get_node_or_null("GameFeel"):
		await process_frame
	for key in ["_hud", "_prompt", "player"]:
		main.get(key).visible = false
	var cam := Camera3D.new()
	cam.near = 0.05
	main.add_child(cam)
	cam.make_current()
	var looks := main.get_node("LightingPresets")
	for preset in times:
		if not looks.presets.has(preset):
			push_error("Unknown lighting preset " + preset)
			quit(2)
			return
		looks.set_preset(preset, false)
		looks._toast.modulate.a = 0.0
		looks._toast_time = 0.0
		for key in views:
			var pair: Array = shots[key]
			cam.fov = pair[2] if pair.size() > 2 else 67.0
			var target: Vector3
			if key == "sun":
				var rays: Vector3 = main.moon.global_transform.basis.z
				target = pair[0] + rays.normalized() * 10.0 - Vector3.UP * 1.5
			else:
				target = pair[1]
			cam.look_at_from_position(pair[0], target)
			cam.reset_physics_interpolation()
			for i in frames:
				await RenderingServer.frame_post_draw
			var path := out.path_join(key + "_" + preset + ".png")
			if root.get_texture().get_image().save_png(path) != OK:
				push_error("Could not write " + path)
				quit(1)
				return
			print("SHOT ", path)
	await ErrorCatcher.quit_quietly(self)
