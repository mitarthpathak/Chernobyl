class_name HomeLighting
extends RefCounted
## Share the player's house daylight model and keep the fixtures local to each
## residence. The blinds and boards stay where the original builder put them.


static func fit(shell: HomeShell, daylight: HouseDaylight) -> void:
	var plan := shell.plan
	if GraphicsQuality.forward_plus():
		# Subtract outdoor ground fog only inside this floor. This volume
		# follows the orientation and streaming lifetime of the house.
		var clear := FogMaterial.new()
		clear.density = -2.0
		var air := FogVolume.new()
		air.shape = RenderingServer.FOG_VOLUME_SHAPE_BOX
		air.size = Vector3(plan.width, plan.height, plan.depth)
		air.position = HomePlan.xyz(plan.bounds.get_center(), plan.height * 0.5)
		air.material = clear
		shell.clear_air = air
		shell.add_child(air)
	var sunlit := {}
	for cut: Dictionary in plan.openings:
		if cut.state in ["door", "boarded"]:
			continue
		var p: Vector2 = cut.centre
		var inward: Vector2 = cut.inward
		var key := plan.room_at(p + inward * 0.24)
		if not sunlit.has(key) or cut.state == "bay":
			sunlit[key] = cut
	for key: String in sunlit:
		var cut: Dictionary = sunlit[key]
		var p: Vector2 = cut.centre
		var inward: Vector2 = cut.inward
		var c := plan.world(p, (float(cut.top) + float(cut.sill)) / 2.0)
		var n := plan.frame.basis * HomePlan.xyz(inward)
		var area := minf(float(cut.span), 1.52) * (float(cut.top) - float(cut.sill))
		daylight.add_window(shell, key, c, n, area, shell.layer)
	for key: String in plan.rooms:
		_fixture(shell, key, sunlit.has(key))
		if key == "Hall" and plan.clear_room(key).size.y > 7.1:
			_fixture(shell, key, sunlit.has(key), true)


static func _fixture(shell: HomeShell, key: String, window: bool, rear := false) -> void:
	var plan := shell.plan
	var r := plan.clear_room(key)
	var at := r.get_center()
	if key == "Hall" and not plan.side_entry:
		at.y = minf(2.82, r.size.y * 0.39)
		if rear:
			at.y = plan.depth - at.y
	var style := "Shade" if key in ["Bedroom", "Living"] else "Globe"
	var shade := shell.library.furnish(style, plan.serial)
	shade.position = HomePlan.xyz(at, plan.height)
	shade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shade.layers = shell.layer
	shell.add_child(shade, true)
	var glass: StandardMaterial3D
	for i in shade.mesh.get_surface_count():
		if shade.mesh.surface_get_material(i).resource_name == "home_milk":
			glass = shade.get_surface_override_material(i).duplicate()
			glass.emission_enabled = true
			glass.emission = Color(1.0, 0.797, 0.533)
			shade.set_surface_override_material(i, glass)
	var bulb := OmniLight3D.new()
	bulb.name = "Pendant" + key + ("Rear" if rear else "")
	bulb.position = HomePlan.xyz(at, plan.height - 0.449)
	bulb.light_color = HouseLights.TUBE if key == "Bath" else HouseLights.WARM
	bulb.omni_range = clampf(r.size.length() * 0.716 + 0.505, 3.16, 5.92)
	bulb.omni_attenuation = 1.12
	bulb.shadow_enabled = true
	bulb.shadow_bias = 0.04
	bulb.shadow_normal_bias = 0.85
	bulb.shadow_blur = 1.42
	bulb.light_size = 0.041
	bulb.light_volumetric_fog_energy = 0.02
	bulb.light_bake_mode = Light3D.BAKE_DISABLED
	HouseLights.confine(bulb, shell.layer, 9.5)
	shell.add_child(bulb)
	shell.fixtures.append(
		{
			"lamp": bulb,
			"key": key,
			"glass": glass,
			"window": window,
			"energy": clampf(1.41 + r.get_area() * 0.097, 1.7, 3.51),
			"on": false
		}
	)


static func update(shell: HomeShell, day: float, brightness: float, overrides: Dictionary) -> void:
	if shell.clear_air:
		shell.clear_air.visible = shell.get_world_3d().environment.volumetric_fog_enabled
	for fixture in shell.fixtures:
		var bulb: OmniLight3D = fixture.lamp
		var key: String = fixture.key
		var glass: StandardMaterial3D = fixture.glass
		var on: bool = overrides.get(key, not fixture.window or day < 0.36)
		var strength := float(fixture.energy) * brightness if on else 0.
		if is_equal_approx(strength, bulb.light_energy) and bulb.visible == on:
			continue
		fixture.on = on
		if shell.switches.has(key):
			shell.switches[key].set_lit(on)
		bulb.visible = on
		bulb.light_energy = strength
		if glass:
			glass.emission_energy_multiplier = 1.8 * brightness if on else 0.0
