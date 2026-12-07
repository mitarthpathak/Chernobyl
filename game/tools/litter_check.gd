extends SceneTree
## The wind-blown paper (scripts/world/wind_litter.gd) on a flat stretch of
## road, three simulated minutes at 60 fps: how fast the sheets go and turn,
## how much of the time they lie still, and whether one ever jumps.
##
##   godot --headless --path game --script res://tools/litter_check.gd
##
## Prints CHECK lines and "CHECK litter: PASS" or FAIL.

const STEP := 1.0 / 60.0
const SECONDS := 180.0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var wp := WorldPass.new()
	root.add_child(wp)
	wp.town = Node3D.new()
	wp.add_child(wp.town)
	# road everywhere the sheets go: one big slab, its body under "ground_road"
	var road := Node3D.new()
	road.name = "ground_road"
	wp.add_child(road)
	var body := StaticBody3D.new()
	road.add_child(body)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(400, 1, 400)
	shape.shape = box
	shape.position = Vector3(0, -0.5, 0)
	body.add_child(shape)
	await physics_frame
	await physics_frame
	var stats := WindLitter.attach(wp)
	var litter := wp.get_node("wind_litter") as WindLitter
	litter.set_process(false)
	var sheets := litter._sheets
	print("CHECK sheets: ", stats)
	var top_speed := 0.0
	var top_turn := 0.0
	var jumps := 0
	var still := 0
	var flying := 0
	var samples := 0
	var before: Array[Transform3D] = []
	for s in sheets:
		before.append(s.node.transform)
	var t := 0.0
	while t < SECONDS:
		litter._process(STEP)
		t += STEP
		for i in sheets.size():
			var now: Transform3D = sheets[i].node.transform
			var moved := now.origin.distance_to(before[i].origin)
			var turned := (before[i].basis.get_rotation_quaternion().inverse() * now.basis.get_rotation_quaternion()).get_angle()
			turned = minf(turned, TAU - turned)      # q and -q are the same turn
			if moved > 1.0:
				jumps += 1          # a reset back upwind (allowed only out of view; no camera here)
			else:
				top_speed = maxf(top_speed, moved / STEP)
				top_turn = maxf(top_turn, turned / STEP)
			if moved < 0.0005:
				still += 1
			if sheets[i].height > 0.0:
				flying += 1
			samples += 1
			before[i] = now
	var still_share := float(still) / samples
	var fly_share := float(flying) / samples
	print("CHECK top speed %.2f m/s, top turn %.1f rad/s, still %.0f%% of the time, in the air %.1f%%, resets %d" % [
		top_speed, top_turn, still_share * 100.0, fly_share * 100.0, jumps])
	var good := top_speed < 6.0 and top_turn < 15.0 and still_share > 0.2 and still_share < 0.9 and fly_share < 0.15
	print("CHECK litter: ", "PASS" if good else "FAIL")
	quit()
