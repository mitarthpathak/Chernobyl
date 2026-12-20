extends SceneTree
## Compare headless startup and peak memory over the same number of frames.
## /usr/bin/time -v godot --headless --path game --script res://tools/arrival.gd
## -- --world=town --no-title --quality=low --preset=1000_clear --load-times


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if not ("--world=town" in args and "--no-title" in args):
		push_error("Expected --world=town and --no-title")
		quit(2)
		return
	change_scene_to_file("res://main.tscn")
	await scene_changed
	while not current_scene.get_node_or_null("GameFeel"):
		await process_frame
	for i in 120:
		await process_frame
	print(
		"STEADY nodes=",
		get_node_count(),
		" static_MiB=",
		Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0,
		" high_MiB=",
		Performance.get_monitor(Performance.MEMORY_STATIC_MAX) / 1048576.0
	)
	await ErrorCatcher.quit_quietly(self)
