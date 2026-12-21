class_name TownHomes
extends Node
## Floors stream in near either the player or the active camera. While walking,
## assemble one room per frame off-tree. A teleport completes the house before
## the next movement step. Each entrance and its physical leaf stay in the town.

const APPROACH := 6.0
const RELEASE := 8.6
const URGENT := 1.85

var main: Node
var daylight: HouseDaylight
var focus: HomeFocus
var library := HomeLibrary.new()
var plans: Dictionary[String, HomePlan] = {}
var entries: Dictionary[String, MeshInstance3D] = {}
var active: Dictionary[String, HomeShell] = {}
var settings := {}
var _proxies: Dictionary[String, MeshInstance3D] = {}
var _assembling := {}


static func attach(game: Node, sun: HouseDaylight) -> TownHomes:
	var homes := TownHomes.new()
	homes.name = "TownHomes"
	homes.main = game
	homes.daylight = sun
	homes.process_priority = 5
	homes.process_physics_priority = -10
	game.add_child(homes)
	return homes


func _ready() -> void:
	focus = HomeFocus.attach(self)
	for leaf: MeshInstance3D in get_tree().get_nodes_in_group("town_entries"):
		var spec: Dictionary = leaf.get_meta("extras")
		main._doors.append(leaf)
		main._door_open[leaf] = false
		if not spec.has("frontage"):
			continue
		var lot: String = spec.lot
		entries[lot] = leaf
		plans[lot] = HomePlan.new(leaf)
		settings[lot] = {}
		_proxies[lot] = leaf.get_parent().get_node("shade_lot_" + lot)
		var mate := leaf.get_parent().get_node_or_null(String(leaf.name) + "_mate")
		if mate:
			leaf.set_meta("mate", mate)
			mate.set_meta("mate", leaf)


func _exit_tree() -> void:
	library.collect()
	for job: Dictionary in _assembling.values():
		job.shell.free()
	_assembling.clear()


func contains(at: Vector3) -> bool:
	for shell: HomeShell in active.values():
		if shell.plan.contains(shell.to_local(at)):
			return true
	return false


func _physics_process(_delta: float) -> void:
	var player: Node3D = main.player
	if not player:
		return
	for lot in plans:
		var plan := plans[lot]
		var pos := plan.frame.inverse() * player.global_position
		if not active.has(lot) and plan.nearest_edge(pos) < URGENT:
			_assemble(lot, true)
	player.set("in_small_room", contains(player.global_position))


func _process(_delta: float) -> void:
	var player: Node3D = main.player
	var camera := get_viewport().get_camera_3d()
	if not player or not camera:
		return
	var approaching := false
	for lot in plans:
		var plan := plans[lot]
		var inv := plan.frame.inverse()
		var dist := minf(
			plan.nearest_edge(inv * player.global_position),
			plan.nearest_edge(inv * camera.global_position)
		)
		var limit := RELEASE + (3.0 if main._door_open[entries[lot]] else 0.0)
		if dist > limit:
			_release(lot)
		elif not active.has(lot):
			if dist < URGENT:
				_assemble(lot, true)
			elif library.meshes.is_empty():
				approaching = true
			elif dist < APPROACH or _assembling.has(lot):
				_assemble(lot, false)
		if active.has(lot):
			HomeLighting.update(
				active[lot], daylight.daylight(), daylight.presets.brightness, settings[lot]
			)
	if approaching or library.preparing():
		library.warm_up()


func _assemble(lot: String, urgent: bool) -> void:
	var plan := plans[lot]
	if not _assembling.has(lot):
		library.load_parts()
		var shell := HomeShell.new()
		var bit := 1 << (4 + lot.substr(1).to_int())
		shell.configure(plan, library, bit)
		_assembling[lot] = {
			"shell": shell, "fit": HomeFurnish.new(shell), "todo": plan.rooms.keys()
		}
	var job: Dictionary = _assembling[lot]
	var floor_node: HomeShell = job.shell
	while not job.todo.is_empty():
		var key: String = job.todo.pop_front()
		floor_node.build_room(key)
		job.fit.arrange(key)
		if not urgent and not job.todo.is_empty():
			return
	floor_node.finish_wear()
	_assembling.erase(lot)
	active[lot] = floor_node
	add_child(floor_node)
	HomeLighting.fit(floor_node, daylight)
	HomeLighting.update(floor_node, daylight.daylight(), daylight.presets.brightness, settings[lot])
	_proxies[lot].hide()
	floor_node.reset_physics_interpolation()


func _release(lot: String) -> void:
	if _assembling.has(lot):
		_assembling[lot].shell.free()
		_assembling.erase(lot)
	if not active.has(lot):
		return
	_proxies[lot].show()
	var old := active[lot]
	active.erase(lot)
	remove_child(old)
	old.free()
