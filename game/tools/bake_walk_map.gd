extends SceneTree
## Read the ground of the town from its collision and save it for WalkMap
## (scripts/life/walk_map.gd). Run it again when something solid has moved:
##
##   godot --headless --path game --script res://tools/bake_walk_map.gd -- --world=town --no-title --no-life
##
## [--names] lists what the ground is made of.

const SOFT := ["lawn", "grass", "dirt", "ground_yard", "leaf", "bank", "beyond", "land", "wood_floor", "terrain", "ground_mill_road", "allot", "bed_"]
const ROADS := ["road", "asphalt", "tarmac", "ground_streets"]
const PAVING := ["sidewalk", "path", "walk", "concrete", "kerb", "curb", "drive", "square", "paving", "yard_concrete", "slab", "apron", "ground_mill_yard", "schoolyard", "curb_ramp"]
## Inside the player's house: its doors open and close, so nobody plans a way through it.
const INDOORS := Rect2(-0.4, -8.6, 8.3, 8.95)
const HEAD := 0.75                    # what has to be free above the ground for an animal or a crouching person

var space: PhysicsDirectSpaceState3D
var names := {}


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	change_scene_to_file("res://main.tscn")
	await process_frame
	await process_frame
	while current_scene == null or current_scene.get_node_or_null("Climate") == null:
		await process_frame
	var main := current_scene as Node3D
	for i in 30:
		await physics_frame
	space = main.get_world_3d().direct_space_state
	var map := WalkMap.new()
	var n := WalkMap.WIDE * WalkMap.DEEP
	var kind := PackedByteArray()
	kind.resize(n)
	var y := PackedFloat32Array()
	y.resize(n)
	y.fill(NAN)
	var down := PhysicsRayQueryParameters3D.new()
	down.collision_mask = 1
	var up := PhysicsRayQueryParameters3D.new()
	up.collision_mask = 1
	var box := BoxShape3D.new()
	box.size = Vector3(0.32, HEAD - 0.14, 0.32)
	var body := PhysicsShapeQueryParameters3D.new()
	body.shape = box
	body.collision_mask = 1
	var over := PhysicsShapeQueryParameters3D.new()
	var lid := BoxShape3D.new()
	lid.size = Vector3(0.32, 0.3, 0.32)
	over.shape = lid
	over.collision_mask = 1
	for j in WalkMap.DEEP:
		for i in WalkMap.WIDE:
			var k := j * WalkMap.WIDE + i
			var x := WalkMap.X0 + (i + 0.5) * WalkMap.STEP
			var z := WalkMap.Z0 + (j + 0.5) * WalkMap.STEP
			down.from = Vector3(x, 1.5 if z < 57.0 else 30.0, z)
			down.to = Vector3(x, -9.0, z)
			var hit := space.intersect_ray(down)
			if hit.is_empty():
				continue
			var floor_y: float = (hit["position"] as Vector3).y
			y[k] = floor_y
			var what := _kind(hit["collider"])
			if what == WalkMap.ROAD and floor_y > -0.47 and z < 57.0:
				what = WalkMap.PAVED               # road and pavement are one mesh there: the kerb tells
			if (hit["normal"] as Vector3).y < 0.62:
				what = WalkMap.BLOCKED
			body.transform = Transform3D(Basis.IDENTITY, Vector3(x, floor_y + 0.14 + box.size.y / 2.0, z))
			if what != WalkMap.BLOCKED and not space.intersect_shape(body, 1).is_empty():
				over.transform = Transform3D(Basis.IDENTITY, Vector3(x, floor_y + 1.55, z))
				what = WalkMap.FENCE if space.intersect_shape(over, 1).is_empty() else WalkMap.BLOCKED
			up.from = Vector3(x, floor_y + 0.7, z)
			up.to = Vector3(x, floor_y + 14.0, z)
			if not space.intersect_ray(up).is_empty():
				what |= WalkMap.COVER
			kind[k] = what if not INDOORS.has_point(Vector2(x, z)) else WalkMap.BLOCKED | (what & WalkMap.COVER)
	kind = _walls(kind, y)
	kind = _ledges(kind, y)
	kind = _reach(kind)
	y = _fill(kind, y)
	map.cells = WalkMap.tighten(kind)
	map.levels.resize(n * 2)
	for k in n:
		map.levels.encode_s16(k * 2, clampi(roundi(y[k] * 100.0), -32000, 32000))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://assets/life"))
	ResourceSaver.save(map, WalkMap.FILE, ResourceSaver.FLAG_COMPRESS)
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--raw="):                 # for drawing a plan of it
			var f := FileAccess.open(arg.get_slice("=", 1), FileAccess.WRITE)
			f.store_buffer(map.cells)
			f.store_buffer(map.levels)
	var count := [0, 0, 0, 0, 0, 0]
	for c in kind:
		count[c & 15] += 1
	print("WALK blocked %d, soft %d, paved %d, road %d, boards %d, fence %d; %d KB" % (count + [FileAccess.get_file_as_bytes(WalkMap.FILE).size() / 1024]))
	if "--names" in OS.get_cmdline_user_args():
		var list := names.keys()
		list.sort_custom(func(a: String, b: String) -> bool: return names[a] > names[b])
		for s: String in list.slice(0, 70):
			print("WALK   %6d %s" % [names[s], s])
	quit()


func _kind(node: Node) -> int:
	var s := String(node.name).to_lower() + " " + String(node.get_parent().name if node.get_parent() else &"").to_lower()
	var what := WalkMap.BOARDS
	if ROADS.any(func(w: String) -> bool: return s.contains(w)) and not s.contains("mill_road"):
		what = WalkMap.ROAD
	elif PAVING.any(func(w: String) -> bool: return s.contains(w)):
		what = WalkMap.PAVED
	elif SOFT.any(func(w: String) -> bool: return s.contains(w)):
		what = WalkMap.SOFT
	var label := "%d %s" % [what, s]
	names[label] = int(names.get(label, 0)) + 1
	return what


## Walls are only solid from the side they face, so one can lie between two
## places without touching either: look across from each to the next, both ways.
func _walls(kind: PackedByteArray, y: PackedFloat32Array) -> PackedByteArray:
	var ray := PhysicsRayQueryParameters3D.new()
	ray.collision_mask = 1
	for j in WalkMap.DEEP:
		for i in WalkMap.WIDE:
			var k := j * WalkMap.WIDE + i
			if is_nan(y[k]):
				continue
			var a := Vector3(WalkMap.X0 + (i + 0.5) * WalkMap.STEP, y[k], WalkMap.Z0 + (j + 0.5) * WalkMap.STEP)
			for d: Vector2i in [Vector2i(1, 0), Vector2i(0, 1)]:
				if i + d.x >= WalkMap.WIDE or j + d.y >= WalkMap.DEEP:
					continue
				var m := k + d.x + d.y * WalkMap.WIDE
				if is_nan(y[m]) or (kind[k] & 15 == WalkMap.BLOCKED and kind[m] & 15 == WalkMap.BLOCKED):
					continue
				var b := a + Vector3(d.x * WalkMap.STEP, 0.0, d.y * WalkMap.STEP)
				var base := maxf(y[k], y[m])
				var worst := -1
				for up: float in [0.28, 0.6, 1.5]:
					a.y = base + up
					b.y = base + up
					ray.from = a
					ray.to = b
					var hit := not space.intersect_ray(ray).is_empty()
					if not hit:
						ray.from = b
						ray.to = a
						hit = not space.intersect_ray(ray).is_empty()
					if hit and up > 1.0:
						worst = WalkMap.BLOCKED
					elif hit:
						worst = WalkMap.FENCE
					elif up > 0.5 and worst < 0:
						break
				if worst >= 0:
					for n: int in [k, m]:
						if kind[n] & 15 != WalkMap.BLOCKED:
							kind[n] = worst | (kind[n] & WalkMap.COVER)
	return kind


## A step of more than 32 cm is a wall to both sides of it.
func _ledges(kind: PackedByteArray, y: PackedFloat32Array) -> PackedByteArray:
	var shut := PackedInt32Array()
	for j in range(0, WalkMap.DEEP):
		for i in range(0, WalkMap.WIDE):
			var k := j * WalkMap.WIDE + i
			if kind[k] & 15 == WalkMap.BLOCKED or is_nan(y[k]):
				continue
			for d: int in ([1] if i < WalkMap.WIDE - 1 else []) + ([WalkMap.WIDE] if j < WalkMap.DEEP - 1 else []):
				if is_nan(y[k + d]) or kind[k + d] & 15 == WalkMap.BLOCKED:
					continue
				if absf(y[k + d] - y[k]) > 0.32:
					shut.append(k if y[k] > y[k + d] else k + d)        # the top of it is no place to stand
	for k in shut:
		kind[k] = kind[k] & WalkMap.COVER
	return kind


## Only what can be reached from the street counts (and what lies behind something low).
func _reach(kind: PackedByteArray) -> PackedByteArray:
	var seen := PackedByteArray()
	seen.resize(kind.size())
	var todo := PackedInt32Array()
	var seed := int((14.0 - WalkMap.Z0) / WalkMap.STEP) * WalkMap.WIDE + int((-10.0 - WalkMap.X0) / WalkMap.STEP)
	todo.append(seed)
	seen[seed] = 1
	while not todo.is_empty():
		var k := todo[todo.size() - 1]
		todo.remove_at(todo.size() - 1)
		var i := k % WalkMap.WIDE
		for d: int in [1, -1, WalkMap.WIDE, -WalkMap.WIDE]:
			var m := k + d
			if m < 0 or m >= kind.size() or absi(m % WalkMap.WIDE - i) > 1 or seen[m] or kind[m] & 15 == WalkMap.BLOCKED:
				continue
			seen[m] = 1
			todo.append(m)
	for k in kind.size():
		if not seen[k]:
			kind[k] = kind[k] & WalkMap.COVER
	return kind


## Heights where nothing can stand are taken from beside them, so that feet near a wall do not climb it.
func _fill(kind: PackedByteArray, y: PackedFloat32Array) -> PackedFloat32Array:
	for k in y.size():
		var c := kind[k] & 15
		if c == WalkMap.BLOCKED or c == WalkMap.FENCE:
			y[k] = NAN
	for turn in 400:
		var next := y.duplicate()
		var left := 0
		for k in y.size():
			if not is_nan(y[k]):
				continue
			var sum := 0.0
			var n := 0
			for d: int in [1, -1, WalkMap.WIDE, -WalkMap.WIDE]:
				var m := k + d
				if m >= 0 and m < y.size() and not is_nan(y[m]):
					sum += y[m]
					n += 1
			if n > 0:
				next[k] = sum / n
			else:
				left += 1
		y = next
		if left == 0:
			break
		if turn >= 24:
			for k in y.size():
				if is_nan(y[k]):
					y[k] = -0.45
			break
	return y
