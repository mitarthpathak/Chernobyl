extends SceneTree
## Fixed exterior and interior views for the nine newly accessible floors.
## Use the town renderer and --script res://tools/home_views.gd -- --world=town
## --no-title --preset=1000_clear --out=/absolute/dir [--lots=L4,L10,L12]
## [--rooms=Entry,Hall,Living,Kitchen,Bedroom,Bath] [--frames=10].

var main: Node
var homes: TownHomes
var camera: Camera3D
var out := ""
var lots := PackedStringArray()
var rooms := PackedStringArray(["Entry", "Hall", "Living", "Kitchen", "Bedroom", "Bath"])
var preset := "1000_clear"
var frames := 10


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	for arg in OS.get_cmdline_user_args():
		var value := arg.get_slice("=", 1)
		match arg.get_slice("=", 0):
			"--out":
				out = value
			"--lots":
				lots = value.split(",")
			"--rooms":
				rooms = value.split(",")
			"--preset":
				preset = value
			"--frames":
				frames = maxi(1, value.to_int())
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
	while not main.get_node_or_null("GameFeel"):
		await process_frame
	homes = main.homes
	if lots.is_empty():
		lots = PackedStringArray(homes.plans.keys())
	for k in ["_hud", "_prompt"]:
		main.get(k).visible = false
	main.player.visible = false
	camera = Camera3D.new()
	main.add_child(camera)
	camera.make_current()
	for lot: String in lots:
		var plan := homes.plans[lot]
		var leaf: Node3D = homes.entries[lot]
		main._turn_door(leaf, leaf.get_meta("closed_y") + deg_to_rad(main._door_swing(leaf)))
		if leaf.has_meta("mate"):
			var other := leaf.get_meta("mate") as Node3D
			main._turn_door(other, other.get_meta("closed_y") + deg_to_rad(main._door_swing(other)))
		for key in rooms:
			await _photo(plan, key)
	await ErrorCatcher.quit_quietly(self)


func _photo(plan: HomePlan, key: String) -> void:
	var point := plan.entry + Vector2.UP * 1.54
	var focus := plan.entry + Vector2.DOWN * 3.1
	camera.fov = 62.0
	if key != "Entry":
		var direction := plan.into_room[key]
		point = plan.portals[key] + direction * 0.192
		focus = plan.clear_room(key).get_center()
		camera.fov = 74.0
		if key in ["Kitchen", "Living", "Bedroom"]:
			focus += Vector2(0, 0.34) if focus.y < plan.depth / 2 else Vector2(0, -0.34)
	camera.look_at_from_position(plan.world(point, 1.514), plan.world(focus, 1.07))
	camera.reset_physics_interpolation()
	for i in frames:
		await RenderingServer.frame_post_draw
	var file := "%s/%s_%s_%s_%s.png" % [out, plan.lot, key, preset, main.quality]
	var error := root.get_texture().get_image().save_png(file)
	if error:
		push_error("Could not write " + file)
	print("SHOT ", file, " loaded ", homes.active.keys())
