extends Node3D
## Loads the house exported from Blender and makes it walkable: collision,
## lighting, a night environment, doors, a player and a quality setting.
##
## Everything is set up in code from the imported scene, so re-exporting
## house.glb from Blender needs no hand edits here.

## The house model plus its LightmapGI node and reflection probes.
const WORLD_SCENE := "res://world.tscn"
## The house in its town (scripts/town.gd). Chosen with `-- --world=town`, or
## by the "town" feature tag that the Chernobyl export presets set
## (scripts/build_flavor.gd).
const TOWN_SCENE := "res://world_town.tscn"

## Meshes that should not block the player: flat decals, soft furnishings,
## wires and small loose things. The stair steps are left out because the
## ramp collider stands in for them.
const NO_COLLISION_PREFIXES := [
	"decals_", "electrics_", "curtain_", "coat_", "mail_", "clutter_", "fog_", "plant_",
	"rug_", "runner_", "doormat_", "lamp_broken", "stairs_balustrade", "shade_", "gutters",
]
const NO_COLLISION_NAMES := ["stairs"]

## How far each door swings, in degrees about its hinge, if the model does
## not say. Blender's Z rotation is Godot's Y.
const DOOR_SWING_DEFAULT := {"door_front": -95.0}
const DOOR_REACH := 2.1          # metres from the player to a door's leaf for E to reach it
## The way out of the house: the glazed front door and the screen door before it
## stand open for good, and are not doors the player can shut (degrees).
const ALWAYS_OPEN := {"door_front": -95.0, "door_screen": -105.0}

const TV_COLOR := Color(0.55, 0.70, 1.0)
## Night fog: a dark, slightly blue grey. Used for the sky, the distance fog and the haze.
const FOG_COLOR := Color(0.035, 0.045, 0.060)
## The television's glow, where the Blender scene had an area light.
const TV_POSITION := Vector3(6.75, 0.78, -0.92)

var house: Node3D
var homes: TownHomes
var player: CharacterBody3D
var world_env: WorldEnvironment
var moon: DirectionalLight3D
var quality := "high"
## Edge smoothing: "taa" (temporal; also calms twigs, wires and glints) or "smaa" (cheaper,
## edges only). Forward+ High uses TAA. Settings [graphics] edges, or -- --aa=smaa.
var edges := "taa"
var gamepad_hints := false
var interact_key: String:
	get:
		return "X" if gamepad_hints else "E"

var _doors: Array[Node3D] = []
var _door_open := {}
var _door_tweens := {}
var _fps: Label
var _flicker_lights: Array[Light3D] = []
var _flicker_base := {}
var _lamp_lights: Array[OmniLight3D] = []
var _noise := FastNoiseLite.new()
var _time := 0.0
var _hud: Label
var _prompt: Label


## Under any self-test every engine and script error is counted from the
## first frame, and the count is printed as a TEST line when the game quits.
var _catcher: ErrorCatcher


func _enter_tree() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.ends_with("selftest"):
			_catcher = ErrorCatcher.new()
			OS.add_logger(_catcher)
			break


func _exit_tree() -> void:
	# a sound still playing at quit leaves its playback behind: stop them all
	for n in find_children("*", "", true, false):
		if n is AudioStreamPlayer or n is AudioStreamPlayer3D:
			n.stop()
			n.stream = null
	# the static caches hold textures and materials past the scene: let them go,
	# or the engine finds them still in use at exit
	PhotoTextures._cache.clear()
	UserPhotos._small.clear()
	UserPhotos._cuts.clear()
	RoadEdges._tex.clear()
	MillBay._photo_cache.clear()
	MillKit._materials.clear()
	TownDetail._ground.clear()
	TownDetail._kits.clear()
	HouseFronts._mats.clear()
	SmallProps._mats.clear()
	WindowAtlas._mats.clear()
	MillHallDetail._kits.clear()
	MillBay._paint = null
	PhotoTextures._weed_mesh = null
	if _catcher == null:
		return
	var errs := _catcher.taken()
	OS.remove_logger(_catcher)
	_catcher = null
	for e in errs.slice(0, 10):
		print("TEST   error: ", e)
	print("TEST no engine or script errors from start to quit (%d): %s" % [errs.size(), "PASS" if errs.is_empty() else "FAIL"])


func _ready() -> void:
	if "--worker-selftest" in OS.get_cmdline_user_args():
		WorkerTest.start(self)
		return
	DisplayMode.apply_saved()       # fullscreen, or the window the player chose (scripts/display_mode.gd)
	_setup_input()
	add_child(DisplayMode.Keys.new())   # F11 / Alt+Enter, also over the pause menu
	var started := Time.get_ticks_msec()
	LoadTimes.mark("engine up, main scene entered")
	var loading: LoadingScreen = await LoadingScreen.open(self)
	var path := _world_scene()
	var packed := await _load_world(path, loading)
	if packed == null:
		push_error("Could not load world scene %s" % path)
		get_tree().quit(1)
		return
	await LoadingScreen.step("The town")
	var world: Node3D = packed.instantiate()
	add_child(world)
	if world.has_signal("built") and not world.get("is_built"):
		await world.built                    # town.gd builds between frames (LoadingScreen.step)
	house = world.get_node("House")
	PhotoTextures.apply_house(house)        # wallpapers, floors, tiles, roof (scripts/world/photo_textures.gd)
	HouseDetail.build(house)                # the small things left about the rooms (scripts/world/house_detail.gd)
	await LoadingScreen.step("The house")
	var stats := _setup_collision()
	_setup_lights()
	_setup_environment()
	_setup_hud()
	await LoadingScreen.step("Lamps")
	_spawn_player()
	await LoadingScreen.step("The player")
	_load_quality()
	LightingPresets.attach(self)    # time-of-day presets and brightness (F2, F4)
	var daylight := HouseDaylight.attach(self)
	if get_tree().has_group("town_entries"):
		homes = TownHomes.attach(self, daylight)
	GameFeel.attach(self)           # title, pause menu, sound, camera feel, HUD (scripts/feel/)
	await LoadingScreen.step("Ready")
	if loading:
		loading.close()
	print("house ready in %d ms: %d collision bodies, %d doors, %d lights" % [
		Time.get_ticks_msec() - started, stats, _doors.size(), _lamp_lights.size() + 2])

	var args := OS.get_cmdline_user_args()
	if "--shots" in args:
		await _take_screenshots(args)
	elif "--door-selftest" in args:
		DoorTest.run(self)          # swing every door through the player (scripts/door_test.gd)
	elif "--selftest" in args:
		await _self_test()
	else:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


## The world scene, with the loading screen saying so first. (Read on a
## thread instead, with the bar following it, it took several times as long:
## the frames drawn meanwhile held the reading up.)
func _load_world(path: String, loading: LoadingScreen) -> PackedScene:
	if loading:
		loading.set_progress(0.02, "Reading the world from disk")
		await get_tree().process_frame
		await get_tree().process_frame
	return load(path) as PackedScene


func _world_scene() -> String:
	var world_name := BuildFlavor.world()      # the export preset's feature tags
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--world="):
			world_name = arg.get_slice("=", 1)
	return TOWN_SCENE if world_name == "town" else WORLD_SCENE


# --- Input ------------------------------------------------------------------

func _setup_input() -> void:
	var keys := {
		"move_forward": [KEY_W, KEY_UP], "move_back": [KEY_S, KEY_DOWN],
		"move_left": [KEY_A, KEY_LEFT], "move_right": [KEY_D, KEY_RIGHT],
		"jump": [KEY_SPACE], "run": [KEY_SHIFT], "interact": [KEY_E], "toggle_quality": [KEY_F1], "toggle_fps": [KEY_F3], "flashlight": [KEY_F],
		"toggle_view": [KEY_V], "toggle_weapon": [KEY_G],
	}
	for action in keys:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
		for key in keys[action]:
			var event := InputEventKey.new()
			event.physical_keycode = key
			InputMap.action_add_event(action, event)
	# F11 and Alt+Enter: fullscreen or a window
	if not InputMap.has_action("toggle_fullscreen"):
		InputMap.add_action("toggle_fullscreen")
		var f11 := InputEventKey.new()
		f11.physical_keycode = KEY_F11
		InputMap.action_add_event("toggle_fullscreen", f11)
		for enter in [KEY_ENTER, KEY_KP_ENTER]:
			var alt_enter := InputEventKey.new()
			alt_enter.physical_keycode = enter
			alt_enter.alt_pressed = true
			InputMap.action_add_event("toggle_fullscreen", alt_enter)


## Called by the layer receiving input, including the paused inspection view.
## Ignore stick drift, key releases and mouse warps with no relative motion.
func track_prompt_input(event: InputEvent) -> void:
	if event is InputEventJoypadMotion:
		if absf(event.axis_value) > 0.21:
			gamepad_hints = true
	elif event is InputEventMouseMotion:
		if not event.relative.is_zero_approx():
			gamepad_hints = false
	elif event.is_pressed():
		if event is InputEventJoypadButton:
			gamepad_hints = true
		elif event is InputEventKey or event is InputEventMouseButton:
			gamepad_hints = false


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("interact"):
		# E is also "up" for the free camera (F6): it must not swing a door
		# by the player standing somewhere else. Nor with the World menu open.
		if not _player_in_control():
			return
		if homes and not homes.active.is_empty() and homes.focus.interact():
			get_viewport().set_input_as_handled()
			return
		var door := _nearest_door()
		if door:
			toggle_door(door)
	elif event.is_action_pressed("toggle_fps"):
		_fps.visible = not _fps.visible
	elif event.is_action_pressed("toggle_quality"):
		set_quality(GraphicsQuality.LEVELS[(GraphicsQuality.LEVELS.find(quality) + 1) % GraphicsQuality.LEVELS.size()])
		_save_quality()


# --- Collision ---------------------------------------------------------------

func _all_nodes(root: Node) -> Array[Node]:
	var out: Array[Node] = []
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var node: Node = stack.pop_back()
		out.append(node)
		for child in node.get_children():
			stack.append(child)
	return out


func _wants_collision(node_name: String) -> bool:
	if node_name in NO_COLLISION_NAMES:
		return false
	for prefix in NO_COLLISION_PREFIXES:
		if node_name.begins_with(prefix):
			return false
	return true


func _is_door(node_name: String) -> bool:
	return (node_name.begins_with("door_") or node_name.ends_with("_door")) and not node_name.begins_with("frame_")


## Trimesh collision for the shell and the furniture. The stair ramp arrives
## from the importer already a StaticBody3D, made from the "-convcolonly" name.
func _setup_collision() -> int:
	var made := 0
	for node in _all_nodes(house):
		if node is MeshInstance3D:
			var mesh_node := node as MeshInstance3D
			if ALWAYS_OPEN.has(String(mesh_node.name)):
				mesh_node.rotation.y = deg_to_rad(ALWAYS_OPEN[String(mesh_node.name)])
			elif _is_door(mesh_node.name):
				_doors.append(mesh_node)
				# Every door is modelled shut at zero turn; some are left ajar.
				mesh_node.set_meta("closed_y", 0.0)
				_door_open[mesh_node] = absf(mesh_node.rotation.y) > absf(deg_to_rad(_door_swing(mesh_node))) * 0.5
			var n := String(mesh_node.name)
			# Godot shadows a blended surface as if it were solid, so glass, decals and
			# the translucent lampshades cast none. Everything else shadows normally:
			# the shell is closed, and each lamp's base is separate from its shade.
			if n.begins_with("glass_") or n.begins_with("decals_") or n.begins_with("shade_"):
				mesh_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			if _wants_collision(mesh_node.name) and mesh_node.mesh:
				mesh_node.create_trimesh_collision()
				made += 1
		elif node is StaticBody3D:
			made += 1
	return made


# --- Doors -------------------------------------------------------------------

func _door_swing(door: Node3D) -> float:
	var extras: Variant = door.get_meta("extras", {})
	if extras is Dictionary and extras.has("opens_degrees"):
		return float(extras["opens_degrees"])
	return DOOR_SWING_DEFAULT.get(String(door.name), 90.0)


func _nearest_door() -> Node3D:
	if not player:
		return null
	var best: Node3D = null
	var best_score := INF
	var ahead := Basis(Vector3.UP, player.view_yaw()) * Vector3.FORWARD
	for door in _doors:
		# Measure to the middle of the leaf, not the hinge.
		var centre := door.global_transform * (door as MeshInstance3D).get_aabb().get_center()
		var to := Vector2(centre.x - player.global_position.x, centre.z - player.global_position.z)
		var distance := to.length()
		if distance > DOOR_REACH or absf(centre.y - (player.global_position.y + 1.0)) >= 1.6:
			continue
		# The door the player looks at, of two in a hallway, not the one behind:
		# one behind counts only when it is right there.
		var facing := Vector2(ahead.x, ahead.z).dot(to / maxf(distance, 0.01))
		if facing < -0.3 and distance > 0.9:
			continue
		var score := distance - 0.6 * facing
		if score < best_score and _can_reach(centre, door):
			best_score = score
			best = door
	return best


func _can_reach(at: Vector3, target: Node3D) -> bool:
	var start := player.global_position + Vector3.UP * 1.36
	var ray := PhysicsRayQueryParameters3D.create(start, at, 1)
	var hit := player.get_world_3d().direct_space_state.intersect_ray(ray)
	return hit.is_empty() or target == hit.collider or target.is_ancestor_of(hit.collider)


func toggle_door(door: Node3D) -> void:
	# One press opens a door all the way: a shut one, and one left ajar or
	# stopped part way against the player too. Only a door more than half
	# open closes. Pressed again while it swings, it turns back.
	var closed: float = door.get_meta("closed_y")
	var swing := deg_to_rad(_door_swing(door))
	var moving: bool = _door_tweens.has(door) and is_instance_valid(_door_tweens[door]) \
		and (_door_tweens[door] as Tween).is_running()
	var is_open: bool = _door_open[door] if moving \
		else absf(angle_difference(door.rotation.y, closed)) > absf(swing) * 0.5
	_send_door(door, not is_open)
	if door.has_meta("mate"):
		_send_door(door.get_meta("mate") as Node3D, not is_open)


func _send_door(door: Node3D, opening: bool) -> void:
	var closed: float = door.get_meta("closed_y")
	var target := closed + deg_to_rad(_door_swing(door)) if opening else closed
	_door_open[door] = opening
	if _door_tweens.has(door) and is_instance_valid(_door_tweens[door]):
		(_door_tweens[door] as Tween).kill()
	# in physics steps, so the door is drawn smoothly in between (physics interpolation)
	var tween := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT) \
		.set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	tween.tween_method(_swing_door.bind(door), door.rotation.y, target, 0.9)
	_door_tweens[door] = tween


## One step of a door's swing. A door is a static body turned by hand, so it
## would sweep straight through the player and the physics would shove them
## out wherever there was room, into a wall as easily as back into the room.
## Instead the door eases the player along in front of it, as a real door
## does, and stops against them only if they have nowhere to go (a wall
## behind them).
func _swing_door(angle: float, door: Node3D) -> void:
	var before := door.rotation.y
	var touching := _door_touches_player(door)
	_turn_door(door, angle)
	if touching or not _door_touches_player(door):
		return
	# away from the nearest point of the leaf a step further on than it will
	# stand, by as much as the leaf would reach into the player
	var hinge := Vector2(door.global_position.x, door.global_position.z)
	var mid3 := door.global_transform * (door as MeshInstance3D).get_aabb().get_center()
	var arm := (Vector2(mid3.x, mid3.z) - hinge).rotated(before - angle) * 2.0
	var p := Vector2(player.global_position.x, player.global_position.z)
	var nearest := hinge + arm * clampf((p - hinge).dot(arm) / arm.length_squared(), 0.0, 1.0)
	var away := p - nearest
	if away.length() < 0.001:
		away = Vector2(-arm.y, arm.x)
	var reach := 0.28 + 0.06 - away.length() + 0.02
	_turn_door(door, before)
	var push := Vector3(away.x, 0.0, away.y).normalized() * maxf(reach, 0.02)
	var hit := player.move_and_collide(push)
	if hit:                                      # slide along whatever it met
		player.move_and_collide(hit.get_remainder().slide(hit.get_normal()))
	_turn_door(door, angle)
	if _door_touches_player(door):
		_turn_door(door, before)
		if _door_tweens.has(door) and is_instance_valid(_door_tweens[door]):
			(_door_tweens[door] as Tween).kill()


## Turns a door and moves its collision with it at once (the engine would
## only pass the new place to the physics later in the frame).
func _turn_door(door: Node3D, angle: float) -> void:
	door.rotation.y = angle
	for c in door.get_children():
		if c is CollisionObject3D:
			(c as Node3D).force_update_transform()


func _door_touches_player(door: Node3D) -> bool:
	if not player:
		return false
	if not door.has_meta("bodies"):
		var rids: Array[RID] = []
		for c in door.find_children("*", "CollisionObject3D", true, false):
			rids.append((c as CollisionObject3D).get_rid())
		door.set_meta("bodies", rids)
	var bodies: Array = door.get_meta("bodies")
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.28
	capsule.height = 1.75
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = capsule
	q.transform = Transform3D(Basis(), player.global_position + Vector3(0, 0.875, 0))
	q.collision_mask = 1
	for hit in get_world_3d().direct_space_state.intersect_shape(q, 16):
		if hit["rid"] in bodies:
			return true
	return false


# --- Lighting ----------------------------------------------------------------

func _setup_lights() -> void:
	# The world scene has already configured its lights (scripts/house_lights.gd).
	var found := HouseLights.apply(house)
	moon = found["moon"]
	for lamp in found["lamps"]:
		_lamp_lights.append(lamp)
		if String(lamp.name).contains("flicker"):
			_add_flicker(lamp)

	var tv := OmniLight3D.new()
	tv.name = "light_tv_flicker"
	HouseLights.confine(tv, HouseLights.HOME_LAYER)
	tv.position = TV_POSITION
	tv.light_color = TV_COLOR
	tv.light_energy = 1.6
	tv.omni_range = 4.0
	tv.omni_attenuation = 1.4
	tv.shadow_enabled = true
	tv.light_volumetric_fog_energy = 0.4
	add_child(tv)
	_add_flicker(tv)
	_noise.frequency = 1.0


func _add_flicker(light: Light3D) -> void:
	_flicker_lights.append(light)
	_flicker_base[light] = light.light_energy


func _process(delta: float) -> void:
	_time += delta
	for i in _flicker_lights.size():
		var light := _flicker_lights[i]
		var base: float = _flicker_base[light]
		if String(light.name).begins_with("light_tv"):
			# A television: restless, never dark.
			var n := _noise.get_noise_2d(_time * 7.0, 40.0 + i * 13.0)
			light.light_energy = base * (0.75 + 0.45 * n)
		else:
			# A failing bulb: mostly steady, with dips and the odd near blackout.
			var slow := _noise.get_noise_2d(_time * 1.3, i * 17.0)
			var fast := _noise.get_noise_2d(_time * 22.0, 90.0 + i * 31.0)
			var level := 1.0 - 0.18 * absf(fast)
			if slow > 0.22:
				level *= 0.25 + 0.75 * absf(fast)
			if fast > 0.42 and slow > 0.05:
				level = 0.04
			light.light_energy = base * level
	_update_prompt()
	if _fps and _fps.visible:
		_fps.text = "%d FPS  %.1f ms" % [Engine.get_frames_per_second(), 1000.0 / maxf(Engine.get_frames_per_second(), 1.0)]


# --- Environment ---------------------------------------------------------------

func _setup_environment() -> void:
	var env := Environment.new()
	# No sky image: in thick fog at night the sky is just the fog's own colour.
	env.background_mode = Environment.BG_COLOR
	env.background_color = FOG_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.20, 0.25, 0.34)
	env.ambient_light_energy = 0.35
	env.reflected_light_source = Environment.REFLECTION_SOURCE_BG
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = 1.25
	env.tonemap_white = 6.0
	env.glow_enabled = true
	env.glow_intensity = 0.5
	env.glow_bloom = 0.05
	env.adjustment_enabled = true
	env.adjustment_saturation = 0.92
	env.adjustment_contrast = 1.06
	world_env = WorldEnvironment.new()
	world_env.environment = env
	add_child(world_env)
	GraphicsExtras.attach(self)     # post-processing, mist, dust, cobwebs, flashlight beam (scripts/graphics/)


## High: volumetric fog, SDFGI, screen-space reflections and occlusion.
## Low: none of those, cheaper shadows and a reduced render scale, aimed at
## integrated graphics such as Intel UHD 620.
func set_quality(wanted: String) -> void:
	quality = _quality_name(wanted)
	var level := quality
	var env := world_env.environment
	var high := GraphicsQuality.advanced(level)
	var detailed := GraphicsQuality.detailed(level)
	var ultra := high and level == "ultra"
	env.volumetric_fog_enabled = high
	env.volumetric_fog_density = 0.045
	env.volumetric_fog_albedo = Color(0.80, 0.84, 0.90)
	env.volumetric_fog_emission = FOG_COLOR * 0.6
	env.volumetric_fog_anisotropy = 0.45
	env.volumetric_fog_length = 48.0
	env.volumetric_fog_gi_inject = 0.6
	# Town's SDFGI allocations can exhaust shared RAM on Vulkan CPU devices.
	# Keep the authored High lighting on hardware renderers and in the house.
	var software_town := RenderingServer.get_video_adapter_type() == RenderingDevice.DEVICE_TYPE_CPU \
		and get_tree().has_group("outdoor_world")
	env.sdfgi_enabled = high and not software_town
	env.sdfgi_use_occlusion = true
	env.sdfgi_cascades = 4
	env.sdfgi_min_cell_size = 0.1
	env.sdfgi_energy = 1.0
	env.ssr_enabled = high
	env.ssao_enabled = true            # kept on Low: it is what seats objects on surfaces
	# Short contacts seat objects on the floor. Leave large-scale shade
	# to GI so that a diffuse corner does not get darkened twice.
	env.ssao_radius = 0.82 if high else 1.2
	env.ssao_intensity = 1.46 if high else 1.6
	env.ssao_detail = 0.68 if high else 0.5
	env.ssao_light_affect = 0.14 if high else 0.0
	env.ssil_enabled = high
	env.glow_enabled = true
	# Low keeps a little distance fog so the rooms do not go flat.
	env.fog_enabled = not high
	env.fog_light_color = FOG_COLOR * 3.2
	env.fog_sky_affect = 1.0
	env.fog_density = 0.055
	env.ambient_light_energy = 0.55
	env.tonemap_exposure = 1.5 if high else 1.25      # the haze eats light, so High is exposed up

	var viewport := get_viewport()
	GraphicsQuality.configure_view(viewport, level, edges, get_tree().has_group("outdoor_world"))
	viewport.positional_shadow_atlas_size = 4096 if detailed else 2048
	# Slots for the shadows of lamps, bulbs and tubes. The mill's every light casts
	# shadows (so none shines through a wall), some forty in the wing alone: the
	# default 85 slots ran out and lights lost half their shadow, leaving half a
	# room black. The nearest lights still get the big slots.
	viewport.positional_shadow_atlas_quad_0 = Viewport.SHADOW_ATLAS_QUADRANT_SUBDIV_4
	viewport.positional_shadow_atlas_quad_1 = Viewport.SHADOW_ATLAS_QUADRANT_SUBDIV_16
	viewport.positional_shadow_atlas_quad_2 = Viewport.SHADOW_ATLAS_QUADRANT_SUBDIV_64
	viewport.positional_shadow_atlas_quad_3 = Viewport.SHADOW_ATLAS_QUADRANT_SUBDIV_64
	var atlas := 8192 if ultra else (4096 if detailed else 2048)
	RenderingServer.directional_shadow_atlas_set_size(atlas, true)
	if moon:
		moon.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS if high \
			else DirectionalLight3D.SHADOW_ORTHOGONAL
	for lamp in _lamp_lights:
		# Keep the porch legible from across the street. Interior lamps can
		# retire much sooner, still shadowed by the walls around them.
		lamp.shadow_enabled = true
		if "sodium" in lamp.name:
			lamp.distance_fade_enabled = false
		elif "porch" in lamp.name:
			HouseLights.fade(lamp, 40.0 if detailed else 30.0, 6.0)
		else:
			HouseLights.fade(lamp, 22.0 if detailed else 14.0)
	if _hud:
		_hud.text = "WASD move   Shift run   Space jump   Mouse look   V view   E door   F flashlight   F1 quality: %s   F3 FPS   F11 fullscreen   Esc free mouse" \
			% level.capitalize()
	if has_node("LightingPresets"):
		(get_node("LightingPresets") as LightingPresets).apply()


## Accept existing settings and command-line values with mixed case or extra spaces.
static func _quality_name(level: Variant) -> String:
	var wanted := str(level).strip_edges().to_lower()
	if wanted in GraphicsQuality.LEVELS:
		return wanted
	push_warning("Unknown quality '%s'; using %s" % [level, BuildFlavor.default_quality()])
	return BuildFlavor.default_quality()


func _load_quality() -> void:
	var config := ConfigFile.new()
	var level := BuildFlavor.default_quality()
	if config.load(BuildFlavor.settings_file()) == OK:
		level = str(config.get_value("graphics", "quality", level))
		edges = str(config.get_value("graphics", "edges", edges)).strip_edges().to_lower()
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--quality="):
			level = arg.get_slice("=", 1)
		elif arg.begins_with("--aa="):
			edges = arg.get_slice("=", 1).strip_edges().to_lower()
	set_quality(level)


func _save_quality() -> void:
	if DisplayMode.left_alone():
		return
	var config := ConfigFile.new()
	config.load(BuildFlavor.settings_file())      # keep the other sections (lighting presets)
	config.set_value("graphics", "quality", quality)
	config.save(BuildFlavor.settings_file())


# --- Player and HUD ----------------------------------------------------------

func _spawn_player() -> void:
	player = CharacterBody3D.new()
	player.set_script(load("res://scripts/player.gd"))
	player.name = "Player"
	add_child(player)
	# Just inside the front door, looking down the hall. Blender (x, y, z) is Godot (x, z, -y).
	player.position = Vector3(1.78, 0.05, -0.95)
	player.rotation.y = 0.0


func _setup_hud() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	_hud = Label.new()
	_hud.position = Vector2(16, 12)
	_hud.add_theme_font_size_override("font_size", 14)
	_hud.modulate = Color(1, 1, 1, 0.55)
	layer.add_child(_hud)
	_fps = Label.new()
	_fps.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_fps.position = Vector2(-150, 12)
	_fps.add_theme_font_size_override("font_size", 16)
	_fps.visible = false
	layer.add_child(_fps)
	_prompt = Label.new()
	_prompt.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_prompt.position = Vector2(-90, -90)
	_prompt.add_theme_font_size_override("font_size", 20)
	layer.add_child(_prompt)


## False while the free camera flies (the player stands still, its processing
## off) or a menu has taken the input (player.input_locked).
func _player_in_control() -> bool:
	return player != null and player.is_physics_processing() and not player.get("input_locked")


func _update_prompt() -> void:
	if not _prompt:
		return
	if homes and homes.focus.visible and (homes.active.is_empty() or not _player_in_control()):
		homes.focus.hide()
	if not _player_in_control():
		_prompt.text = ""
		return
	if homes and not homes.active.is_empty():
		var hint := homes.focus.hint()
		if not hint.is_empty():
			_prompt.text = hint
			return
	var door := _nearest_door()
	if door:
		_prompt.text = "%s  %s door" % [interact_key, "close" if _door_open[door] else "open"]
	else:
		_prompt.text = ""


# --- Screenshots and self-test -------------------------------------------------

## `-- --shots [--quality=low]`: render the three hero cameras saved in the
## model and quit. Used to check the scene without anyone at the keyboard.
func _take_screenshots(args: PackedStringArray) -> void:
	_hud.visible = false
	_prompt.visible = false
	player.visible = false
	var out := "res://screenshots"
	for arg in args:
		if arg.begins_with("--out="):
			out = arg.get_slice("=", 1)
	var frames := 48
	for arg in args:
		if arg.begins_with("--frames="):
			frames = int(arg.get_slice("=", 1))
	for node in _all_nodes(house):
		if node is Camera3D and String(node.name).begins_with("cam_hero_"):
			var cam := node as Camera3D
			cam.fov = 72.0
			cam.make_current()
			for i in frames:            # let global illumination and fog settle
				await get_tree().process_frame
			await RenderingServer.frame_post_draw
			var image := get_viewport().get_texture().get_image()
			var path := "%s/%s_%s.png" % [out, String(cam.name).trim_prefix("cam_hero_"), quality]
			image.save_png(path)
			print("SHOT ", path, " ", image.get_size())
	await ErrorCatcher.quit_quietly(get_tree())


## `-- --selftest`: walk the player up the stairs and open the front door,
## with no rendering needed. Prints what happened and quits.
func _test_porch() -> void:
	var looks := get_node("LightingPresets") as LightingPresets
	var lawn := house.get_node("yard_ground").get_active_material(0) as ShaderMaterial
	var road := house.get_node("street_road").material_override as ShaderMaterial
	var path := house.get_node("yard_paths").material_override as ShaderMaterial
	var saved := looks.look_id()
	var fixture := house.get_node("porch_light") as MeshInstance3D
	var lamp := house.get_node("light_porch") as OmniLight3D
	var off := GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var passes := fixture.cast_shadow == off and lamp.shadow_enabled
	var ok := lawn != null and road != null and path != null
	for id in ["1000_clear", "0300_foggy"]:
		looks.set_preset(id, false)
		var wet := WetPaving.moisture(looks.preset())
		passes = passes and lamp.visible == looks.preset().porch_lights_on
		passes = passes and (lamp.light_energy > 0.0) == lamp.visible
		ok = ok and not lawn.get_shader_parameter("painted")
		ok = ok and is_equal_approx(lawn.get_shader_parameter("wetness"), wet)
		ok = ok and is_equal_approx(road.get_shader_parameter("moisture"), wet)
		ok = ok and is_equal_approx(path.get_shader_parameter("moisture"), wet)
	looks.set_preset(saved, false)
	print("TEST porch ground follows the weather: ", "PASS" if ok else "FAIL")
	print("TEST porch lamp clears its shade and follows the clock: ", "PASS" if passes else "FAIL")


func _self_test() -> void:
	await get_tree().physics_frame
	await get_tree().physics_frame
	if house.has_node("yard_ground"):
		_test_porch()
	var front: Node3D = null
	for door in _doors:
		if String(door.name) == "door_front":
			front = door
	var fixed := house.find_child("door_front", true, false) as Node3D
	print("TEST front door stands open for good: ", fixed != null and absf(rad_to_deg(fixed.rotation.y) + 95.0) < 1.0 and front == null)
	if front:
		var before := front.rotation.y
		toggle_door(front)
		await get_tree().create_timer(1.2).timeout
		print("TEST front door turned %.1f degrees" % rad_to_deg(front.rotation.y - before))

	for door in _doors:
		if String(door.name) == "door_living":
			# left wide (more than half way): one press shuts it
			var was := rad_to_deg(door.rotation.y)
			toggle_door(door)
			await get_tree().create_timer(1.2).timeout
			print("TEST door left wide: %.1f -> %.1f degrees in one press" % [was, rad_to_deg(door.rotation.y)])
			# a crack open, as one stopped against the player: one press opens it all the way
			_turn_door(door, deg_to_rad(_door_swing(door) * 0.25))
			toggle_door(door)
			await get_tree().create_timer(1.2).timeout
			print("TEST ajar door opens fully in one press (%.1f of %.1f degrees): %s" % [rad_to_deg(door.rotation.y),
				_door_swing(door), "PASS" if absf(rad_to_deg(door.rotation.y) - _door_swing(door)) < 2.0 else "FAIL"])
			toggle_door(door)
			await get_tree().create_timer(1.2).timeout
			print("TEST then shuts in one press (%.1f degrees): %s" % [rad_to_deg(door.rotation.y),
				"PASS" if absf(rad_to_deg(door.rotation.y)) < 2.0 else "FAIL"])
	# Settle on the hall floor, then walk to the foot of the stairs and up.
	for i in 30:
		await get_tree().physics_frame
	print("TEST standing on floor: ", player.is_on_floor(), " at y=%.2f" % player.global_position.y)
	player.global_position = Vector3(0.52, 0.05, -1.2)
	player.face(0.0)                  # movement follows the camera: reset it with the body
	Input.action_press("move_forward")
	var top := 0.0
	for i in 60 * 9:
		await get_tree().physics_frame
		top = maxf(top, player.global_position.y)
	Input.action_release("move_forward")
	print("TEST after climbing: y=%.2f (first floor is 3.06), position %s, on floor: %s" % [
		player.global_position.y, player.global_position, player.is_on_floor()])
	# The camera's spring arm indoors: in the hall, turned four ways, it pulls in
	# where a wall is closer than the arm.
	player.global_position = Vector3(0.9, 0.05, -2.2)
	var pulled := 0
	for quarter in 4:
		player.face(quarter * PI / 2.0)
		for i in 8:
			await get_tree().physics_frame
		var arm: Vector2 = player.arm_lengths()
		pulled += 1 if arm.x < arm.y - 0.05 else 0
		print("TEST hall camera arm, facing %d deg: %.2f of %.2f m" % [quarter * 90, arm.x, arm.y])
	print("TEST spring arm pulls in indoors: %s" % ("PASS" if pulled > 0 else "FAIL"))
	# Dropped through the world: the player is put back where they last stood.
	player.global_position = Vector3(0.9, -30.0, -2.2)
	for i in 10:
		await get_tree().physics_frame
	print("TEST fell out of the world, put back at y=%.2f: %s" % [
		player.global_position.y, "PASS" if player.global_position.y > -1.0 else "FAIL"])
	await ErrorCatcher.quit_quietly(get_tree())        # the landing sound still playing leaked at exit
