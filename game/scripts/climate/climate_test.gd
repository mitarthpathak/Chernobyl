class_name ClimateTest
extends RefCounted
## `-- --world=town --climate-selftest`: the weather.
##
## Every kind has a look for every hour; the map knows the roofs; a storm wets
## the streets and a dry spell dries them back to what they were; snow comes with
## frost and melts; left alone the weather visits every kind; a stroke of
## lightning leaves the light as it found it; and in the other tests the air stands
## still.

static var ok := true


static func say(good: bool, what: String) -> void:
	ok = ok and good
	print("TEST climate %s: %s" % [what, "PASS" if good else "FAIL"])


static func run(climate: Climate) -> void:
	var tree := climate.get_tree()
	while not tree.get_first_node_in_group("outdoor_world").get("is_built"):
		await tree.process_frame
	await tree.create_timer(1.0).timeout
	say(climate._still and climate.rain == 0.0 and climate.snow == 0.0 and is_equal_approx(climate.strength, 1.0), "stands still in tests")
	climate._still = false
	climate.set_process(false)                 # this test turns the clock itself
	_looks(climate)
	_map(climate)
	_storm(climate)
	_snow(climate)
	_changes(climate)
	await _flash(climate)
	_menu(climate)
	print("TEST climate-selftest passed: ", ok)
	tree.quit(0 if ok else 1)


static func _pass_time(c: Climate, seconds: float) -> void:
	var step := 0.1
	for i in int(seconds / step):
		c._time += step
		c._ease(step)
		c._blow_about(step)


static func _looks(c: Climate) -> void:
	var missing := PackedStringArray()
	var dark := PackedStringArray()
	for id: String in LightingPresets.TIME_IDS:
		for kind: String in Climate.ORDER:
			var p: LightingPreset = c.presets.presets.get("%s_%s" % [id, kind])
			if p == null:
				missing.append("%s_%s" % [id, kind])
			elif p.outdoor_ambient_energy < 0.12:
				dark.append("%s_%s" % [id, kind])
	say(missing.is_empty() and dark.is_empty(), "%d kinds have a look at every hour %s %s" % [Climate.ORDER.size(), missing, dark])


static func _map(c: Climate) -> void:
	var h := c.heights
	say(h.at(0.0, -3.0) > 5.0, "the house has a roof at %.1f m" % h.at(0.0, -3.0))
	say(absf(h.at(3.5, 30.0) + 0.53) < 0.25, "Mill Road is open at %.2f m" % h.at(3.5, 30.0))
	say(c.sheltered(Vector3(1.78, 1.6, -0.95)) > 0.8, "the hall is under cover (%.2f)" % c.sheltered(Vector3(1.78, 1.6, -0.95)))
	say(c.sheltered(Vector3(-16.0, 1.2, 14.0)) < 0.05, "the street is not (%.2f)" % c.sheltered(Vector3(-16.0, 1.2, 14.0)))
	var eaves := h.eaves()
	say(eaves.size() > 2000, "%d places drip from the eaves" % eaves.size())


static func _storm(c: Climate) -> void:
	var road: Array = []
	for w: Array in c._wettable:
		if w[0] is BaseMaterial3D and (w[0] as BaseMaterial3D).resource_name == "sidewalk":
			road = w
	say(not road.is_empty(), "%d materials of the town get wet" % c._wettable.size())
	c.choose("storm", true, false)
	_pass_time(c, 3.0)
	say(c.rain == 0.0, "a storm darkens the sky before the first drops")
	_pass_time(c, 90.0)
	var strongest := 0.0
	var weakest := INF
	for i in 600:
		_pass_time(c, 0.1)
		strongest = maxf(strongest, c.strength)
		weakest = minf(weakest, c.strength)
	say(c.rain > 0.99 and c.wet > 0.99 and c.falling.flow > 0.95, "it pours: rain %.2f, wet %.2f, eaves %.2f" % [c.rain, c.wet, c.falling.flow])
	say(strongest > 3.0 and weakest < 2.6, "gusts from %.1f to %.1f" % [weakest, strongest])
	say(c.rained_on(Vector3(3.0, 0.5, 14.0)) and not c.rained_on(Vector3(1.78, 1.6, -0.95)), "it rains in the street and not in the hall")
	c._wet_everything()
	if road:
		var m := road[0] as BaseMaterial3D
		say(m.roughness < float(road[1]) * 0.6 and m.albedo_color.v < (road[2] as Color).v * 0.8, "the pavement is dark and shines")
	c.choose("clear", true, false)
	_pass_time(c, 200.0)
	c._wet_everything()
	say(c.rain == 0.0 and c.wet == 0.0 and c.falling.flow == 0.0, "it dries: rain %.2f, wet %.2f" % [c.rain, c.wet])
	if road:
		var m := road[0] as BaseMaterial3D
		say(is_equal_approx(m.roughness, road[1]) and m.albedo_color.is_equal_approx(road[2]), "the pavement is as it was")


static func _snow(c: Climate) -> void:
	c.choose("snow", true, false)
	_pass_time(c, 120.0)
	say(c.snowing > 0.7 and c.snow > 0.95 and c.temperature < 1.0, "snow lies %.2f deep at %.1f degrees" % [c.snow, c.temperature])
	c.choose("normal", true, false)
	_pass_time(c, 160.0)
	say(c.snow == 0.0 and c.snowing == 0.0, "it melts")


static func _changes(c: Climate) -> void:
	var been := {}
	var kind := "normal"
	var rng := RandomNumberGenerator.new()
	rng.seed = 26
	for i in 4000:
		kind = c.pick_next(kind, rng.randf())
		been[kind] = been.get(kind, 0) + 1
	say(been.size() == Climate.KINDS.size() and int(been["snow"]) < 700, "left alone it visits every kind: %s" % been)
	c.set_auto(true, false)
	c.set_process(true)
	c._until = 0.05
	var before := c.kind
	for i in 5:
		c._process(0.05)
	say(c.kind != before and c.auto and c.presets.weather == c.kind, "it changes by itself, %s to %s" % [before, c.kind])
	say(c.presets.fade_seconds > 10.0, "and the light follows over %.0f seconds" % c.presets.fade_seconds)
	c.choose("normal", true, false)
	say(not c.auto and c.presets.fade_seconds < 5.0, "picked by hand it comes at once and stays")


static func _flash(c: Climate) -> void:
	for i in 60:
		await c.get_tree().process_frame
	c.presets._fade = 1.0
	c.presets._show_target()
	await c.get_tree().process_frame
	var key: DirectionalLight3D = c.main.moon
	var env: Environment = c.main.world_env.environment
	var was := [key.light_energy, key.light_color, env.ambient_light_energy]
	c.lightning.strike(Vector3(0, 1.5, 14.0), 400.0)
	var brightest := 0.0
	for i in 90:
		c.lightning._process(0.02) if c.lightning.has_method("_process") else null
		await c.get_tree().process_frame
		brightest = maxf(brightest, key.light_energy)
	for i in 400:
		if c.lightning.glow <= 0.0:
			break
		await c.get_tree().create_timer(0.02).timeout
	await c.get_tree().process_frame
	await c.get_tree().process_frame
	say(brightest > float(was[0]) + 0.8, "a stroke lights the town (%.1f, was %.1f)" % [brightest, was[0]])
	say(absf(key.light_energy - float(was[0])) < 0.02 and absf(env.ambient_light_energy - float(was[2])) < 0.02 and key.light_color.is_equal_approx(was[1]),
		"and leaves the light as it was (%.2f, %.2f)" % [key.light_energy, env.ambient_light_energy])


static func _menu(c: Climate) -> void:
	var labels := PackedStringArray()
	for b in c._buttons:
		labels.append(b.text)
	say(c._buttons.size() == ClimateLooks.KINDS.size() and c._auto_box != null, "the World menu offers %s" % ", ".join(labels))
