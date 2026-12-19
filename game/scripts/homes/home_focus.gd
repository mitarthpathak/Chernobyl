class_name HomeFocus
extends Control
## Share the same reach and line of sight tests for the E prompt and the
## button press. The dot points to the actual object, even over the shoulder.

const ITEMS := {
	"Camera": "35 mm camera", "Mug": "enamel mug", "AlarmClock": "alarm clock", "Radio": "radio"
}
const REACH := 1.42

var homes: TownHomes
var _pad := false


static func attach(world: TownHomes) -> HomeFocus:
	var control := HomeFocus.new()
	control.homes = world
	control.name = "Focus"
	control.mouse_filter = Control.MOUSE_FILTER_IGNORE
	world.main._prompt.add_child(control)
	control.hide()
	return control


func _input(event: InputEvent) -> void:
	if event is InputEventJoypadButton:
		_pad = true
	elif event is InputEventKey or event is InputEventMouseMotion:
		_pad = false


func _draw() -> void:
	var ring := PackedVector2Array([
		Vector2(0, -6), Vector2(6, 0), Vector2(0, 6), Vector2(-6, 0), Vector2(0, -6)
	])
	draw_polyline(ring, Color(0.04, 0.026, 0.02, 0.74), 3.8, true)
	draw_polyline(ring, Color("f2ddae"), 1.5, true)


func closest() -> Node3D:
	var actor: CharacterBody3D = homes.main.player
	var camera := get_viewport().get_camera_3d()
	if not camera or camera != actor.get("camera"):
		return null
	for shell: HomeShell in homes.active.values():
		var here := shell.to_local(actor.global_position)
		if not shell.plan.contains(here):
			continue
		var room := shell.plan.room_at(Vector2(here.x, -here.z))
		var candidates: Array[Node3D] = []
		if shell.switches.has(room):
			candidates.append(shell.switches[room])
		if room in ["Hall", "Passage"]:
			candidates.append_array(shell.keepsakes)
		return _select(actor, camera, candidates)
	return null


func _select(actor: CharacterBody3D, camera: Camera3D, choices: Array[Node3D]) -> Node3D:
	var from := actor.global_position + Vector3.UP * 1.36
	var ahead := Basis(Vector3.UP, actor.view_yaw()) * Vector3.FORWARD
	var pick: Node3D
	var score := -INF
	for node in choices:
		var at := _target(node)
		var offset := at - from
		var dist := offset.length()
		offset.y = 0
		var facing := ahead.dot(offset.normalized())
		if dist > REACH or facing < 0.72 or not camera.is_position_in_frustum(at):
			continue
		# Use the body heading as well as the camera. In a narrow hall the
		# shoulder offset can exceed the gap between objects on a shelf.
		var sight := camera.global_position.direction_to(at)
		var centre := -camera.global_basis.z.dot(sight)
		var weight := lerpf(facing, centre, 0.27) - dist * 0.022
		if weight <= score or not homes.main._can_reach(at, node):
			continue
		var ray := PhysicsRayQueryParameters3D.create(camera.global_position, at, 1)
		if not camera.get_world_3d().direct_space_state.intersect_ray(ray).is_empty():
			continue
		pick = node
		score = weight
	return pick


func _target(node: Node3D) -> Vector3:
	if node is HomeRocker:
		return node.to_global(Vector3(0, 0, 0.033))
	# Aim at the cabinet face. The bounding box includes the long aerial.
	if node.get_meta("home_piece") == "Radio":
		return node.to_global(Vector3(0, 0.098, 0.142))
	var bounds := (node as MeshInstance3D).get_aabb()
	return node.to_global(bounds.get_center() + Vector3.BACK * bounds.size.z * 0.32)


func hint() -> String:
	var node := closest()
	if not node:
		hide()
		return ""
	var pixel := get_viewport().get_camera_3d().unproject_position(_target(node))
	global_position = pixel.round()
	show()
	var key := "X" if _pad else "E"
	if node is HomeRocker:
		var room: String = node.room.to_lower() if node.room != "Bath" else "bathroom"
		if room == "living":
			room = "living room"
		return "%s  Turn %s %s light" % [key, "off" if node.on else "on", room]
	return "%s  Inspect %s" % [key, ITEMS[node.get_meta("home_piece")]]


func interact() -> bool:
	var node := closest()
	if not node:
		return false
	if node is HomeRocker:
		var shell := node.get_parent() as HomeShell
		var states: Dictionary = homes.settings[shell.plan.lot]
		states[node.room] = not node.on
		HomeLighting.update(
			shell, homes.daylight.daylight(), homes.daylight.presets.brightness, states
		)
	else:
		var label: String = ITEMS[node.get_meta("home_piece")]
		homes.main._prompt.text = ""
		hide()
		HomeInspection.open(homes.main, node as MeshInstance3D, label, _pad)
	return true
