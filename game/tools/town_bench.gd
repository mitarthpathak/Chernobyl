extends SceneTree
## Five matched views of the town. --extra=a,b also samples town preset cameras.
## --path game --script res://tools/town_bench.gd -- --world=town --no-title
## --quality=low --preset=1000_clear --load-times --loading-screen
## Run in a window under the same renderer on both revisions. The 15 warm-up
## frames are outside each interval. A software GPU reports allocated buffers,
## which is different from memory on a physical video card.
const VIEWS := {
	"front_door": [Vector3(1.70, 1.62, -0.45), Vector3(2.8, 0.9, 18.0)],
	"junction": [Vector3(9.5, 1.65, 9.4), Vector3(2.0, 1.4, 24.0)],
	"ashgrove_west": [Vector3(-19.5, 1.25, 11.0), Vector3(-54.0, 1.15, 17.0)],
	"mill_road": [Vector3(5.6, 1.65, 27.0), Vector3(1.2, 1.6, 50.0)],
	"mill_yard": [Vector3(4.8, -1.6, 123.0), Vector3(6.0, -1.9, 137.0)],
}


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	if DisplayServer.get_name() == "headless" or not "--world=town" in OS.get_cmdline_user_args():
		push_error("This benchmark needs a window and --world=town")
		quit(2)
		return
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	change_scene_to_file("res://main.tscn")
	await scene_changed
	var main := current_scene
	DisplayServer.window_set_size(Vector2i(960, 540))
	while not main.get_node_or_null("GameFeel"):
		await process_frame
	while root.disable_3d:
		await process_frame
	print("READY ", Time.get_ticks_msec(), " ms")

	# Keep the original spawn, HUD and camera until the first uncovered
	# gameplay frame. Shader setup and the progress bar fade take real time.
	await RenderingServer.frame_post_draw
	print("FIRST_DRAW ", Time.get_ticks_msec(), " ms")
	while _has_loading_screen(main):
		await RenderingServer.frame_post_draw
	print("CLEAR_DRAW ", Time.get_ticks_msec(), " ms")

	var p := main.get("player") as CharacterBody3D
	var camera := Camera3D.new()
	camera.fov = 72.0
	main.add_child(camera)
	camera.make_current()
	p.visible = false
	for label in ["_hud", "_prompt"]:
		main.get(label).visible = false
	var views := VIEWS.duplicate()
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--extra="):
			for key in arg.get_slice("=", 1).split(","):
				var c := main.find_child("cam_preset_" + key, true, false) as Camera3D
				if not c:
					push_error("Unknown camera " + key)
					quit(2)
					return
				views[key] = [c.global_position, c.global_position - c.global_basis.z]
	for view: String in views:
		var pair: Array = views[view]
		camera.look_at_from_position(pair[0], pair[1], Vector3.UP)
		camera.reset_physics_interpolation()
		for i in 15:
			await RenderingServer.frame_post_draw
		print("Viewport ", root.size)
		var samples := PackedFloat64Array()
		var elapsed := 0.0
		var last := Time.get_ticks_usec()
		for i in 30:
			await RenderingServer.frame_post_draw
			var now := Time.get_ticks_usec()
			var frame_ms := (now - last) / 1e3
			samples.append(frame_ms)
			elapsed += frame_ms
			last = now
		samples.sort()
		var report := (
			" FPS=%.3f p50_ms=%.2f p95_ms=%.2f draws=%d"
			+ " primitives=%d video_MiB=%.1f textures_MiB=%.1f"
		)
		print(
			"SAMPLE ",
			view,
			(
				report
				% [
					1000.0 * samples.size() / elapsed,
					samples[15],
					samples[28],
					RenderingServer.get_rendering_info(
						RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME
					),
					RenderingServer.get_rendering_info(
						RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME
					),
					(
						RenderingServer.get_rendering_info(
							RenderingServer.RENDERING_INFO_VIDEO_MEM_USED
						)
						/ 1048576.0
					),
					(
						RenderingServer.get_rendering_info(
							RenderingServer.RENDERING_INFO_TEXTURE_MEM_USED
						)
						/ 1048576.0
					)
				]
			)
		)
	await ErrorCatcher.quit_quietly(self)


func _has_loading_screen(main: Node) -> bool:
	for child in main.get_children():
		if child is LoadingScreen:
			return true
	return false
