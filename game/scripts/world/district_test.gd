class_name DistrictTest
extends CameraTest
## Walk the extended network with the real player controller. Each route starts
## with one placement. No teleporting, forced velocity or jumps between legs.

const WEST := [
	Vector2(-41, 14.15),
	Vector2(-58, 14.15),
	Vector2(-58, 3),
	Vector2(-58, -7.3),
	Vector2(-58, 14.15),
	Vector2(-58, 23.9),
	Vector2(-58, 14.15),
	Vector2(-75, 14.15),
	Vector2(-75, -25.6),
	Vector2(-80.54, -25.6),
	Vector2(-80.54, -42.6),
	Vector2(-80.54, -25.6),
	Vector2(30, -25.6),
	Vector2(-41, -25.6),
	Vector2(-41, 14.15),
	Vector2(-41, 43),
	Vector2(-61.68, 43),
	Vector2(-61.68, 52.32),
	Vector2(-61.68, 43),
	Vector2(-75, 43),
	Vector2(-75, 14.15),
	Vector2(-23, 14.15),
]
const HIGH_PATH := [
	Vector2(-45, 49.3),
	Vector2(-45, 62.7),
	Vector2(-46.8, 70),
	Vector2(-48.75, 79),
	Vector2(-45, 90),
	Vector2(-41.4, 102),
	Vector2(-43.2, 112),
	Vector2(-45, 119.2),
	Vector2(-45, 132.70),
	Vector2(-40.4, 132.70),
	Vector2(-40.4, 130.38),
	Vector2(-10.2, 130.38),
	Vector2(2.5, 127.22),
]
const LOOKOUTS := [
	Vector3(-59.9, -0.4, 23.8),
	Vector3(-61.64, -0.4, 53.2),
	Vector3(-85, -0.45, 32),
	Vector3(-80.54, -0.45, -36),
	Vector3(-63.9, -0.4, -3.68),
	Vector3(-58, -0.4, -7.0),
	Vector3(-1.315, -0.45, -30.03),
	Vector3(-24.945, -0.45, -30.03),
	Vector3(15.495, -0.45, -30.03),
	Vector3(-45, 1.8, 55.88),
	Vector3(-45, -0.87, 126.12),
	Vector3(-29.5, -3.185, 131.85),
	Vector3(-17.9, -3.185, 130.22),
	Vector3(-49.5, -3.185, 129.25),
]


static func run_district(world: Node3D) -> void:
	var test := DistrictTest.new()
	test.name = "DistrictTest"
	test.town = world
	world.add_child(test)
	test._district.call_deferred()


func _district() -> void:
	for i in 60:
		await get_tree().physics_frame
	player = town.get_parent().get("player") as CharacterBody3D
	player.set_first_person(false)
	var falls := int(player.get("falls"))
	_check_street()
	_check_weather()
	_check_reflections()
	_check_photo_selection()
	_check_crowns()
	await _route(
		"streets, market, school, glasshouse and open garage", Vector3(-23, -0.51, 14.15), WEST
	)
	await _route("over the hill to the goods yard", Vector3(-45, -0.48, 43), HIGH_PATH)
	var back := HIGH_PATH.duplicate()
	back.reverse()
	back.append(Vector2(-45, 43))
	await _route("back up from the mill", Vector3(2.5, -3.14, 127.22), back)
	await _gates()
	await _freight_climb(false)
	await _freight_climb(true)
	await _look_around()
	_result("no fall recovery during the sweeps", player.get("falls") == falls)
	print("TEST district-selftest passed: ", ok)
	await ErrorCatcher.quit_quietly(get_tree())


func _result(label: String, passed: bool) -> void:
	ok = ok and passed
	print("TEST ", label, ": ", "PASS" if passed else "FAIL")


func _check_street() -> void:
	var patches := town.get_node("Town/road_patches") as MeshInstance3D
	var arrays := patches.mesh.surface_get_arrays(0)
	var positions: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var tangents: PackedFloat32Array = arrays[Mesh.ARRAY_TANGENT]
	var centres := 0
	for r: Rect2 in RoadEdges.PATCHES:
		var c := r.get_center()
		for p in positions:
			if patches.to_global(p).distance_to(Vector3(c.x, -0.526, c.y)) < 0.001:
				centres += 1
				break
	var valid := tangents.size() == 4 * positions.size()
	for i in range(0, tangents.size(), 4):
		var t := Vector3(tangents[i], tangents[i + 1], tangents[i + 2])
		valid = valid and t.is_finite() and t.is_normalized()
	_result("sealed repairs on all five road cuts", centres == 5 and valid)
	var paving := patches.get_active_material(0) as ShaderMaterial
	var ready := paving != null
	for uniform in ["aggregate", "water", "relief", "response"]:
		ready = ready and paving.get_shader_parameter(uniform) is Texture2D
	_result("repair cut has stone, water, normal and packed surface maps", ready)
	if UserPhotos.enabled():
		var water := UserPhotos.small(UserPhotos.PUDDLE)
		var shared := false
		for item: MeshInstance3D in town.get_node("Town").find_children(
			"decals_*", "MeshInstance3D", true, false
		):
			for s in item.mesh.get_surface_count():
				var m := item.get_active_material(s) as BaseMaterial3D
				if m and m.resource_name == "puddle":
					shared = m.albedo_texture == water
					break
			if shared:
				break
		_result("road film uses the shared 512px decal", shared and water.get_width() == 512)
	var lamps := 0
	var guarded := true
	for lamp: Light3D in town.find_children("*", "Light3D", true, false):
		if lamp.shadow_enabled and lamp.distance_fade_enabled:
			lamps += 1
			guarded = guarded and lamp.distance_fade_shadow >= lamp.distance_fade_begin
	_result("shadow reach covers all %d fading lamps" % lamps, lamps > 8 and guarded)
	if GraphicsQuality.forward_plus():
		var mist := town.get_parent().get_node("GraphicsExtras").get("mist") as Array
		var reached := 0
		for point in [
			Vector3(-58, 0, 0), Vector3(-22, 0, -25.6), Vector3(-75, 0, 43),
			Vector3(-46, 3.4, 84), Vector3(-29, -2.9, 130)
		]:
			for volume: FogVolume in mist:
				if AABB(-volume.size * 0.5, volume.size).has_point(volume.to_local(point)):
					reached += 1
					break
		_result("ground mist extends over five new outdoor areas", reached == 5)


func _check_photo_selection() -> void:
	var selected := true
	for key in ["floor", "tile", "varnish", "shutter", "plaster", "brick"]:
		var m := MillKit.material(key) as ORMMaterial3D
		var file: String = MillKit.SETS[key][0]
		var name := file.get_file()
		var path := MillKit.TEX + file
		if UserPhotos.enabled():
			path = UserPhotos.USER + UserPhotos.REPLACE.get(name, name)
		selected = selected and m.albedo_texture.resource_path == path
		selected = selected and m.normal_texture != null
	var sheet := MillKit.material(MillWing.PILLOW_KEY) as StandardMaterial3D
	var cover := MillKit.material(MillWing.BLANKET_KEY) as StandardMaterial3D
	var screen := MillKit.material("privacy") as ORMMaterial3D
	var cotton := sheet.normal_scale < cover.normal_scale
	cotton = cotton and sheet.albedo_texture == cover.albedo_texture
	cotton = cotton and cover.albedo_texture != screen.albedo_texture
	var gathered := screen.albedo_texture.resource_path.get_file() == "curtain_hospital.png"
	_result("curtain folds stay off the bedding", cotton and gathered == UserPhotos.enabled())
	var absent := "res://no_matching_file.png"
	selected = selected and UserPhotos.surface_path(absent) == absent
	_result("mill photos match the selected library and keep their relief", selected)


func _check_reflections() -> void:
	var sample := WetPaving.new()
	var road := sample.surface("road")
	var kerb := sample.surface("sidewalk")
	var gl := RenderingServer.get_current_rendering_method() == "gl_compatibility"
	sample.weather(1.0, true)
	var pass_one := road.next_pass as ShaderMaterial
	var ok := (pass_one != null) == gl and kerb.next_pass == null
	if pass_one:
		var mask := road.get_shader_parameter("water") as Texture2D
		ok = ok and mask != null and pass_one.get_shader_parameter("water") == mask
	sample.weather(1.0, false)
	ok = ok and road.next_pass == null
	sample.weather(0.49, true)
	ok = ok and road.next_pass == null
	sample.weather(0.97, true)
	_result("wet road reuses one GL pass on detailed tiers", ok and road.next_pass == pass_one)


func _check_weather() -> void:
	var detail := town.get_node("WorldPass/CarTreeDetail") as CarTreeDetail
	var looks := town.get_parent().get_node("LightingPresets") as LightingPresets
	var patch := town.get_node("Town/road_patches") as MeshInstance3D
	var road := patch.get_active_material(0) as ShaderMaterial
	var yards := town.get("_yards") as YardSurfaces
	var plots := yards._lawns.size() >= 3 and yards._materials.has("leaves")
	var cards := yards._materials.get("leaf_card") as StandardMaterial3D
	plots = plots and cards != null and cards.uv1_scale == Vector3(0.5, 0.5, 1)
	plots = plots and cards.backlight_enabled
	var lawn_filter := BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	plots = plots and cards.texture_filter == lawn_filter
	for turf in yards._lawns:
		for slot in ["grass_arm", "grass_normal", "dirt_arm", "dirt_normal", "leaf_normal", "water"]:
			plots = plots and turf.get_shader_parameter(slot) is Texture2D
	var saved := looks.look_id()
	var previous := 0.0
	var synced := road != null
	var maps := true
	var names := {}
	for look in ["1000_clear", "0300_foggy"]:
		looks.set_preset(look, false)
		var wetness := WetPaving.moisture(looks.preset())
		synced = synced and wetness > previous
		synced = synced and is_equal_approx(road.get_shader_parameter("moisture"), wetness)
		for plant in yards._wet:
			plots = plots and is_equal_approx(plant.get_shader_parameter("wetness"), wetness)
		for surface in detail._exposed:
			var file := surface.shader.resource_path.get_file().get_basename()
			names[file] = true
			synced = synced and is_equal_approx(surface.get_shader_parameter("wetness"), wetness)
			if file in ["bark", "car_tyre"]:
				var prefix := "bark" if file == "bark" else "tyre"
				for suffix in ["_nrm", "_orm"]:
					maps = maps and surface.get_shader_parameter(prefix + suffix) is Texture2D
			if file in ["car_paint", "car_glass"]:
				maps = maps and surface.get_shader_parameter("drops_tex") is Texture2D
		previous = wetness
	looks.set_preset(saved, false)
	_result("tree, leaf, car and street wetness follow both presets", synced and names.size() == 6)
	_result("lawns, banks and leaf cutouts share relief and follow the rain", plots)
	_result("bark and rubber relief, cavities and rain normals are resident", maps)


func _check_crowns() -> void:
	var detail := town.get_node("WorldPass/CarTreeDetail") as CarTreeDetail
	var anchored := not detail._tree_info.is_empty()
	for mesh: Mesh in detail._tree_info:
		var wood := {}
		for i in mesh.get_surface_count():
			var mat := mesh.surface_get_material(i) as ShaderMaterial
			if mat and mat.shader.resource_path.ends_with("bark.gdshader"):
				for v: Vector3 in mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX]:
					wood[v] = true
		var tips: PackedVector3Array = detail._tree_info[mesh].tips
		anchored = anchored and not tips.is_empty()
		for p in tips:
			anchored = anchored and wood.has(p)
	var stands := detail.find_children("dead_leaves_*", "MultiMeshInstance3D", false, false)
	var total := 0
	for item: MultiMeshInstance3D in stands:
		total += item.multimesh.instance_count
		anchored = anchored and item.multimesh.use_custom_data and item.visibility_range_end > 0
	var complete: bool = stands.size() > 1 and total > 0 and total == detail.stats.dead_leaves
	_result("%d leaves batched on solid branches" % total, anchored and complete)


func _route(label: String, at: Vector3, path: Array) -> void:
	_put(at)
	for i in 16:
		await get_tree().physics_frame
	var reached := 0
	for target: Vector2 in path:
		if not await _walk_leg(target):
			print("TEST ", label, " stopped at ", player.global_position, " going to ", target)
			break
		reached += 1
	_result("%s, %d/%d legs" % [label, reached, path.size()], reached == path.size())


func _walk_leg(target: Vector2) -> bool:
	var best := INF
	var stationary := 0
	var xz := Vector3(target.x, 0, target.y)
	Input.action_press("move_forward")
	var success := false
	var obstacles := {}
	var fastest := 0.0
	for i in 7200:
		var d := xz - player.global_position
		d.y = 0
		var gap := d.length()
		if gap < 0.24:
			success = true
			break
		if gap < best - 0.07:
			best = gap
			stationary = 0
		stationary += 1
		if stationary > 60:
			print("TEST obstruction ", obstacles)
			break
		player.face(atan2(-d.x, -d.z))
		if gap > 3.20:
			Input.action_press("run")
		else:
			Input.action_release("run")
		await get_tree().physics_frame
		var flat := Vector2(player.velocity.x, player.velocity.z)
		fastest = maxf(fastest, flat.length())
		for j in player.get_slide_collision_count():
			var hit := player.get_slide_collision(j)
			if absf(hit.get_normal().y) < 0.5:
				var collider := hit.get_collider() as Node
				obstacles[collider.get_path()] = hit.get_position()
	Input.action_release("move_forward")
	Input.action_release("run")
	for i in 14:
		await get_tree().physics_frame
	if fastest > CharacterRig.RUN_SPEED + 0.1:
		print("TEST picked up %.2f m/s moving to %s" % [fastest, target])
		return false
	return success and player.is_on_floor()


func _gates() -> void:
	for x: float in [-25.7, -12.6, 1.8, 13.5, 26.3, 34.0]:
		await _route(
			"rear gate at %.1f" % x,
			Vector3(x, -0.34, -17.25),
			[Vector2(x, -24.5), Vector2(x, -17.22)]
		)


## Eight pallets beside the freight sign. The normal running-jump sweep
## accepts either a safe landing or a climb. Here the climb has to happen.
func _freight_climb(running: bool) -> void:
	_put(Vector3(-35.2, -3.12, 126.0 if running else 124.36))
	player.face(0)
	for i in 26:
		await get_tree().physics_frame
	var floor_y := player.global_position.y
	var count := int(player.get("climbs"))
	if running:
		Input.action_press("move_forward")
		Input.action_press("run")
		for i in 23:
			await get_tree().physics_frame
	Input.action_press("jump")
	await get_tree().physics_frame
	Input.action_release("jump")
	var caught := false
	var in_air := false
	var camera_fault := ""
	for i in 110:
		await get_tree().physics_frame
		if not caught and player.is_climbing():
			caught = true
			Input.action_release("move_forward")
			Input.action_release("run")
		if not caught and not player.is_on_floor():
			in_air = true
		if camera_fault.is_empty():
			camera_fault = _camera_problem()
	Input.action_release("move_forward")
	Input.action_release("run")
	var rise := player.global_position.y - floor_y
	var climbed := caught and int(player.get("climbs")) == count + 1 and in_air == running
	var landed := player.is_on_floor() and absf(rise - 1.20) < 0.02
	var method := "mid-air catch" if running else "standing climb"
	if not (climbed and landed and camera_fault.is_empty()):
		print("TEST ", method, " rise ", rise, " caught ", caught, " camera ", camera_fault)
	_result("freight pallets, " + method, climbed and landed and camera_fault.is_empty())


func _look_around() -> void:
	var bad := []
	var views := 0
	for at: Vector3 in LOOKOUTS:
		_put(at + Vector3.UP * 0.08)
		player.face(0)
		for i in 20:
			await get_tree().physics_frame
		if absf(player.global_position.y - at.y) > 0.15 or not player.is_on_floor():
			bad.append("unexpected footing %s at %s" % [player.global_position, at])
		for step in YAWS:
			for pitch: float in PITCHES:
				player.call("look_at_angles", step * TAU / YAWS, pitch)
				for i in 4:
					await get_tree().physics_frame
				await get_tree().process_frame
				var problem := _camera_problem()
				views += 1
				if not problem.is_empty():
					bad.append("%s at %s" % [problem, at])
	if not bad.is_empty():
		print("TEST district camera failures ", bad.slice(0, 12))
	_result("%d district camera angles and %d landings" % [views, LOOKOUTS.size()], bad.is_empty())
