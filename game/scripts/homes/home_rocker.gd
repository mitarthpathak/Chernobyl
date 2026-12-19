class_name HomeRocker
extends Node3D
## One Bakelite switch on a solid strip of wall, by the way into this room.
## The handle and amber locator always follow the actual lamp circuit.

const HEIGHT := 1.33
const TILT := 0.195

var room: String
var lever: MeshInstance3D
var locator: StandardMaterial3D
var on := false


static func install(shell: HomeShell, key: String) -> void:
	var mount := _mount(shell, key)
	if mount.is_empty():
		push_error("No solid wall for the light switch in %s %s" % [shell.plan.lot, key])
		return
	var control := HomeRocker.new()
	control.name = "Switch" + key
	control.room = key
	var n: Vector2 = mount.normal
	control.transform = Transform3D(
		Basis(Vector3.UP, atan2(n.x, -n.y)), HomePlan.xyz(mount.point, HEIGHT)
	)
	shell.add_child(control)
	shell.switches[key] = control
	var plate := shell.library.furnish("SwitchPlate", shell.plan.serial)
	plate.layers = shell.layer
	control.add_child(plate)
	var rocker := shell.library.furnish("SwitchRocker", shell.plan.serial)
	rocker.position.z = 0.018
	rocker.layers = shell.layer
	control.add_child(rocker)
	control.lever = rocker
	for i in rocker.mesh.get_surface_count():
		if rocker.mesh.surface_get_material(i).resource_name == "home_milk":
			control.locator = rocker.get_surface_override_material(i).duplicate()
			control.locator.emission_enabled = true
			control.locator.emission = Color("ff9f49")
			rocker.set_surface_override_material(i, control.locator)
	control.set_lit(false)


func set_lit(lit: bool) -> void:
	on = lit
	lever.rotation.x = -TILT if lit else TILT
	if locator:
		locator.emission_energy_multiplier = 0.055 if lit else 0.67


static func _mount(shell: HomeShell, key: String) -> Dictionary:
	var plan := shell.plan
	var at := plan.portals[key] + plan.into_room[key] * (1.31 if key == "Hall" else 0.77)
	var best := {}
	var score := INF
	var objects: Array[AABB] = []
	for node in shell.get_children():
		if node is MeshInstance3D and node.has_meta("home_piece"):
			objects.append(node.transform * node.get_aabb())
	for strip: Dictionary in shell.wall_runs[key]:
		var start: Vector2 = strip.start
		var end: Vector2 = strip.end
		var normal: Vector2 = strip.normal
		var steps := maxi(1, ceili(start.distance_to(end) / 0.089))
		for i in steps + 1:
			var point := start.lerp(end, float(i) / steps)
			var cost := point.distance_to(at)
			# Prefer the inside jamb. In the hall, leave the hinge side clear.
			if key == "Hall":
				var sign_x := -1.0 if plan.mirrored else 1.0
				if sign_x * (point.x - plan.entry.x) < 0.0:
					cost += 0.46
				if point.y < 1.0:
					cost += 1.12
			elif normal != plan.into_room[key]:
				cost += 0.37
			if cost < score and _clear(point, normal, at, objects):
				best = {"point": point, "normal": normal}
				score = cost
	return best


static func _clear(p: Vector2, n: Vector2, at: Vector2, objects: Array[AABB]) -> bool:
	var centre := HomePlan.xyz(p, HEIGHT)
	var hand := HomePlan.xyz(p + n * 0.29, HEIGHT)
	var reach := HomePlan.xyz(at, 1.36)
	for bounds in objects:
		var margin := bounds.grow(0.082)
		if (
			margin.intersects_segment(centre, hand) != null
			or margin.intersects_segment(centre, reach) != null
		):
			return false
	return true
