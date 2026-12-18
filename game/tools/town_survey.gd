extends SceneTree
## Measure the connected, usable outdoor floor. No teleports between isolated patches.
## Run with --headless --fixed-fps 60 --path game --script res://tools/town_survey.gd
## -- --world=town --no-title --quality=low --preset=1000_clear [--out=/absolute/dir].
## Start at the junction. The mill interior and upstairs floors do not count.
## Layer 1 holds the architecture. Loose props can move and do not affect the result.
## Use the same door state on each run. A half-metre grid is an estimate, not a
## substitute for walking the routes under CharacterBody3D control.
const STEP := 0.5
const LIMIT := Rect2(-124, -68, 178, 205)
const WIDTH := int(LIMIT.size.x / STEP)
const HEIGHT := int(LIMIT.size.y / STEP)
const STEPS := [-1, 1, -WIDTH, WIDTH]
const BLOCKED := -150.0
const UNKNOWN := -100.0
var floor_y := PackedFloat32Array()
var seen := PackedByteArray()
var todo := PackedInt32Array()
var space: PhysicsDirectSpaceState3D
var ray := PhysicsRayQueryParameters3D.new()
var headroom := PhysicsShapeQueryParameters3D.new()
var out := ""
var plan := Image.create(WIDTH, HEIGHT, false, Image.FORMAT_RGB8)


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out = arg.get_slice("=", 1)
	if not "--world=town" in OS.get_cmdline_user_args():
		push_error("Expected --world=town")
		quit(2)
		return
	change_scene_to_file("res://main.tscn")
	await scene_changed
	var main := current_scene
	while not main.get_node_or_null("GameFeel"):
		await process_frame
	for i in 6:
		await physics_frame
	space = main.get_world_3d().direct_space_state
	ray.collision_mask = 1
	headroom.collision_mask = 1
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.28
	capsule.height = 1.75
	headroom.shape = capsule
	floor_y.resize(WIDTH * HEIGHT)
	floor_y.fill(UNKNOWN)
	seen.resize(WIDTH * HEIGHT)
	var index := _index(3.25, 14.25)
	if _height(index, -0.53) == BLOCKED:
		push_error("Missing start on Ashgrove")
		quit(1)
		return
	_add(index)
	var processed := 0
	while processed < todo.size():
		index = todo[processed]
		processed += 1
		for offset: int in STEPS:
			var next := index + offset
			if seen[next]:
				continue
			var floor_level := _height(next, floor_y[index])
			if absf(floor_y[index] - floor_level) > 0.30:
				continue
			# Opposing capsules overlap. A ray also rules out a crossing
			# between sample points at the edge of a thin rail.
			ray.from = _position(index, floor_y[index] + 0.65)
			ray.to = _position(next, floor_level + 0.65)
			if space.intersect_ray(ray).is_empty():
				_add(next)
	print(
		(
			"SURVEY reached %d half-metre cells, %.2f square metres"
			% [todo.size(), todo.size() * STEP * STEP]
		)
	)
	for target: Vector2 in [
		Vector2(2, 70),
		Vector2(3.0, 130),
		Vector2(-46, 14),
		Vector2(-52, 0),
		Vector2(0, -23),
		Vector2(-45, 83),
		Vector2(-25, 129)
	]:
		print("SURVEY ", target, " ", seen[_index(target.x, target.y)])
	if out:
		plan.resize(WIDTH * 4, HEIGHT * 4, Image.INTERPOLATE_NEAREST)
		if (
			DirAccess.make_dir_recursive_absolute(out) != OK
			or plan.save_png(out.path_join("walkable.png")) != OK
		):
			push_error("Cannot write survey to " + out)
			quit(1)
			return
	await ErrorCatcher.quit_quietly(self)


func _index(x: float, z: float) -> int:
	return floori((z - LIMIT.position.y) / STEP) * WIDTH + floori((x - LIMIT.position.x) / STEP)


func _position(index: int, y: float) -> Vector3:
	@warning_ignore("integer_division")
	return Vector3(
		LIMIT.position.x + (index % WIDTH + 0.5) * STEP,
		y,
		LIMIT.position.y + (index / WIDTH + 0.5) * STEP
	)


## Probe from the last connected floor, including stair runs on the ridge.
## A failed approach is tried again if a different neighbour reaches the cell.
func _height(index: int, previous: float) -> float:
	if floor_y[index] != UNKNOWN:
		return floor_y[index]
	@warning_ignore("integer_division")
	var row := index / WIDTH
	var col := index % WIDTH
	if row <= 0 or row >= HEIGHT - 1 or col <= 0 or col >= WIDTH - 1:
		return BLOCKED
	var p := _position(index, 0)
	if Rect2(-0.30, -8.30, 7.90, 8.60).has_point(Vector2(p.x, p.z)):
		return BLOCKED
	plan.set_pixel(col, row, Color("bf6849"))
	ray.from = p + Vector3.UP * (previous + 0.35)
	ray.to = p + Vector3.UP * (previous - 0.35)
	var hit := space.intersect_ray(ray)
	if hit.is_empty() or hit.normal.y < 0.71 or absf(hit.position.y - previous) > 0.30:
		return BLOCKED
	var y: float = hit.position.y
	headroom.transform = Transform3D(Basis.IDENTITY, Vector3(p.x, y + 0.925, p.z))
	if not space.intersect_shape(headroom, 1).is_empty():
		return BLOCKED
	floor_y[index] = y
	return y


func _add(index: int) -> void:
	seen[index] = 1
	todo.append(index)
	@warning_ignore("integer_division")
	plan.set_pixel(index % WIDTH, index / WIDTH, Color("80bcb4"))
