class_name JumpTest
extends StabilityTest
## `-- --world=town --jump-selftest`: the player runs and jumps all over the
## house (both floors, the stairs, under the low ceilings), the mill's halls
## and both floors of its wing, in four directions from every spot, where a
## jump meets walls, door heads, beams and steps. Each jump must come down:
## back on a floor within a second, not stuck in a ceiling or a
## wall, not flung higher than a jump goes, not dropped through a floor. A
## jump into a ledge in reach climbs it: it must end standing on top, clear
## of everything, like any other landing.
## Prints TEST lines and quits.

var _trace := false
## A jump's own height: JUMP_SPEED up against gravity (about 0.59 m).
const PEAK := CharacterRig.JUMP_SPEED * CharacterRig.JUMP_SPEED / (2.0 * 9.8)


static func run_jumps(town_node: Node3D) -> void:
	var t := JumpTest.new()
	t.name = "JumpTest"
	t.town = town_node
	town_node.add_child(t)
	t._jump_run.call_deferred()


func _jump_run() -> void:
	for i in 120:
		await get_tree().physics_frame
	player = town.get_parent().get("player") as CharacterBody3D
	for arg in OS.get_cmdline_user_args():
		# `--jump-at=x,y,z,facing`: one jump there, traced frame by frame
		if arg.begins_with("--jump-at="):
			var v := arg.get_slice("=", 1).split_floats(",")
			_put(Vector3(v[0], v[1], v[2]))
			player.face(v[3] * PI / 180.0)
			for i in 4:
				await get_tree().physics_frame
			_trace = true
			print("TEST traced jump: ", await _jump())
			print("TEST last climb: ", player.get("_climb_ledge"))
			await ErrorCatcher.quit_quietly(get_tree())
			return
	var F := MillBuild.F
	var W := MillWing
	var house := [Rect2(-1.0, -11.0, 12.0, 11.5)]
	await _jump_sweep("the house, ground floor", house, 2.2, 0.6, 1.5)
	await _jump_sweep("the house, first floor", house, 5.2, 3.6, 1.5, 2.7)
	var halls := [Rect2(MillBuild.A_X.x, MillBuild.A_Z.x, MillBuild.A_X.y - MillBuild.A_X.x, MillBuild.A_Z.y - MillBuild.A_Z.x),
		Rect2(MillBuild.B_X.x, MillBuild.B_Z.x, MillBuild.B_X.y - MillBuild.B_X.x, MillBuild.B_Z.y - MillBuild.B_Z.x),
		Rect2(MillBuild.C_X.x, MillBuild.C_Z.x, MillBuild.C_X.y - MillBuild.C_X.x, MillBuild.C_Z.y - MillBuild.C_Z.x)]
	await _jump_sweep("the mill's halls", halls, F + 2.2, F + 1.2, 6.0)
	var wing := [Rect2(W.X0, W.Z0, W.X1 - W.X0, W.Z1 - W.Z0)]
	await _jump_sweep("the mill's east wing, ground floor", wing, F + 2.2, F + 1.2, 3.0)
	await _jump_sweep("the mill's east wing, upper floor", wing, W.U + 2.0, W.U + 1.0, 3.0, W.U - 0.5)
	await _jump_sweep("the town, its roads and the mill yard", WorldSurround.PLAY, 4.0, 1.2, 12.0)
	print("TEST jump-selftest passed: ", ok)
	await ErrorCatcher.quit_quietly(get_tree())     # no landing left playing at exit


func _jump_sweep(label: String, rects: Array, from_y: float, top: float, step: float, bottom := -INF) -> void:
	var jumps := 0
	var bad: Array[String] = []
	for r: Rect2 in rects:
		var x := r.position.x + step * 0.5
		while x < r.end.x:
			var z := r.position.y + step * 0.5
			while z < r.end.y:
				var hit := _floor(x, z, from_y, top)
				var at := Vector3(x, 0, z)
				z += step
				if hit.is_empty() or (hit["position"] as Vector3).y < bottom:
					continue
				at.y = (hit["position"] as Vector3).y + 0.05
				if _inside(at):
					continue
				for dir in 4:
					_put(at)
					player.face(dir * PI / 2.0)
					for i in 4:
						await get_tree().physics_frame
					var problem := await _jump()
					jumps += 1
					if problem != "":
						bad.append("(%.1f, %.1f) facing %d: %s" % [at.x, at.z, dir * 90, problem])
			x += step
	for s in bad.slice(0, 12):
		print("TEST   ", s)
	var good := jumps > 0 and bad.is_empty()
	ok = ok and good
	print("TEST jump: %s: %d running jumps, %d went wrong: %s" % [label, jumps, bad.size(), "PASS" if good else "FAIL"])


## A short run, a jump, and the run carried on into whatever is ahead.
func _jump() -> String:
	Input.action_press("run")
	Input.action_press("move_forward")
	for i in 12:
		await get_tree().physics_frame
	var start_y := player.global_position.y
	var top := start_y
	var low := start_y
	Input.action_press("jump")
	await get_tree().physics_frame
	Input.action_release("jump")
	var landed_after := -1
	for i in 60:
		await get_tree().physics_frame
		var p := player.global_position
		if is_nan(p.y):
			Input.action_release("move_forward")
			Input.action_release("run")
			return "position went NaN"
		top = maxf(top, p.y)
		low = minf(low, p.y)
		if _trace:
			print("TRACE %d %s floor=%s climbing=%s v=%s" % [i, p.snapped(Vector3.ONE * 0.01), player.is_on_floor(),
				player.call("is_climbing"), player.velocity.snapped(Vector3.ONE * 0.01)])
		if landed_after < 0 and i > 3 and player.is_on_floor():
			landed_after = i
	Input.action_release("move_forward")
	Input.action_release("run")
	# a jump into a ledge in reach climbs it: let the climb finish
	for i in 90:
		if not player.call("is_climbing"):
			break
		await get_tree().physics_frame
		top = maxf(top, player.global_position.y)
	for i in 10:
		await get_tree().physics_frame
		if landed_after < 0 and player.is_on_floor():
			landed_after = 60 + i
	var end := player.global_position
	var problems: Array[String] = []
	if landed_after < 0 and not player.is_on_floor():
		problems.append("never came down (y %.2f, from %.2f)" % [end.y, start_y])
	if top > maxf(start_y, end.y) + PEAK + 0.45:
		problems.append("flung up to %.2f (from %.2f)" % [top, start_y])
	if low < start_y - 3.5:
		problems.append("dropped to %.2f (from %.2f)" % [low, start_y])
	if _inside(end):
		problems.append("ended inside something at %s" % end.snapped(Vector3.ONE * 0.01))
	return ", ".join(problems)
