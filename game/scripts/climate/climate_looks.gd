class_name ClimateLooks
extends RefCounted
## The light for the weathers LightingPresets does not have: Windy, Drizzle,
## Rain, Storm and Snow. Like its Normal and Hazy, each is worked out for the
## six times of day from the hand-made Sunny and Foggy looks (docs/CLIMATE.md).

## mix     how far everything goes from Sunny towards Foggy
## fog     the same for the thickness of the fog
## sun     what is left of the sun by day, and of the moon by night
## sky     brightness of the cloud and of the haze under it (as light: half is half), by day and by night
## shade   brightness of the light that comes from the whole sky, by day and by night
## lamps   how far the lamps come on in daytime because it is dark
const KINDS := {
	"windy": {"label": "Windy", "mix": 0.45, "fog": 0.03, "sun": Vector2(0.42, 0.42), "sky": Vector2(0.96, 0.84), "shade": Vector2(1.08, 0.96), "lamps": 0.0, "colour": 0.90, "tint": Color(0.98, 1.0, 1.03)},
	"drizzle": {"label": "Drizzle", "mix": 0.7, "fog": 0.26, "sun": Vector2(0.09, 0.24), "sky": Vector2(1.02, 0.76), "shade": Vector2(1.25, 0.92), "lamps": 0.0, "colour": 0.86, "tint": Color(0.98, 1.0, 1.02)},
	"rain": {"label": "Rain", "mix": 0.75, "fog": 0.27, "sun": Vector2(0.05, 0.17), "sky": Vector2(0.86, 0.56), "shade": Vector2(1.18, 0.82), "lamps": 0.25, "colour": 0.84, "tint": Color(0.96, 1.0, 1.05)},
	"storm": {"label": "Storm", "mix": 0.8, "fog": 0.33, "sun": Vector2(0.03, 0.09), "sky": Vector2(0.52, 0.30), "shade": Vector2(0.86, 0.60), "lamps": 0.75, "colour": 0.80, "tint": Color(0.93, 1.0, 1.02)},
	"snow": {"label": "Snow", "mix": 0.8, "fog": 0.30, "sun": Vector2(0.10, 0.30), "sky": Vector2(1.30, 1.12), "shade": Vector2(1.38, 1.08), "lamps": 0.15, "colour": 0.84, "tint": Color(0.98, 1.0, 1.04)},
}


## Put the looks of every kind at every time into LightingPresets' table.
static func add_to(presets: LightingPresets) -> void:
	for id: String in LightingPresets.TIME_IDS:
		var clear: LightingPreset = presets.presets[id + "_clear"]
		var foggy: LightingPreset = presets.presets[id + "_foggy"]
		for kind: String in KINDS:
			presets.presets["%s_%s" % [id, kind]] = make(clear, foggy, kind)


static func make(clear: LightingPreset, foggy: LightingPreset, kind: String) -> LightingPreset:
	var k: Dictionary = KINDS[kind]
	var tint: Color = k["tint"]
	var day := clear.sky_sun_disc > 0.4
	var sun: float = k["sun"].x if day else k["sun"].y
	var sky: float = k["sky"].x if day else k["sky"].y
	var shade: float = k["shade"].x if day else k["shade"].y
	var m := LightingPreset.new()
	for info in clear.get_property_list():
		if not (info["usage"] & PROPERTY_USAGE_SCRIPT_VARIABLE):
			continue
		var prop: String = info["name"]
		var va: Variant = clear.get(prop)
		var vb: Variant = foggy.get(prop)
		if va is float or va is int:
			m.set(prop, lerpf(va, vb, k["mix"]))
		elif va is Color:
			m.set(prop, (va as Color).lerp(vb, k["mix"]))
		else:
			m.set(prop, va)
	for prop: String in ["street_lights_on", "street_energy_scale", "porch_lights_on", "porch_energy_scale",
			"lamp_energy_scale", "window_glow_scale", "key_elevation_deg", "key_azimuth_deg", "use_model_angle", "time_hours",
			"key_shadows"]:
		m.set(prop, clear.get(prop))
	m.weather = kind
	m.display_name = clear.display_name.replace("Clear", k["label"])
	# the sun or moon behind a lid of cloud: weak, without an edge to its shadows
	m.key_energy = clear.key_energy * sun
	m.outdoor_key_energy = clear.outdoor_key_energy * sun
	m.key_volumetric_fog_energy *= sun
	m.outdoor_key_volumetric_fog_energy *= sun
	m.key_angular_distance = maxf(clear.key_angular_distance * 6.0, 6.0)
	m.key_color = _grey(m.key_color, 0.5)
	m.sky_sun_disc = 0.0
	m.sky_moon_disc = 0.0
	m.sky_stars = 0.0
	# the cloud itself
	m.sky_gradient = true
	m.sky_clouds = 0.92 if kind == "windy" else 1.0
	m.sky_light_glow = lerpf(clear.sky_light_glow, foggy.sky_light_glow, 0.5) * (0.5 + 0.5 * sun)
	for prop: String in ["distance_fog_color", "outdoor_distance_fog_color", "volumetric_fog_emission", "outdoor_volumetric_fog_emission"]:
		m.set(prop, _shade(_grey(foggy.get(prop), 0.35), sky, tint))
	# by day an overcast sky is brighter than anything under it, and nearly even
	for prop: String in ["sky_top_color", "sky_horizon_color", "sky_cloud_lit", "sky_cloud_shade", "background_color"]:
		m.set(prop, _shade(_grey(foggy.get(prop), 0.35), sky * (1.7 if day else 1.0), tint))
	if day:
		m.sky_cloud_shade = m.sky_cloud_shade.lerp(m.sky_cloud_lit, 0.15 if kind == "storm" or kind == "windy" else 0.4)
	if not day:
		# at night the fog glows with the street lights; thin rain does not carry that far
		m.outdoor_distance_fog_color = clear.outdoor_distance_fog_color.lerp(foggy.outdoor_distance_fog_color, 0.35) * (0.6 + 0.4 * sky)
		m.outdoor_distance_fog_color.a = 1.0
	m.ambient_color = _shade(_grey(m.ambient_color, 0.4), 1.0, tint)
	m.ambient_energy = lerpf(clear.ambient_energy, foggy.ambient_energy, 0.6) * shade
	m.outdoor_ambient_energy = lerpf(clear.outdoor_ambient_energy, foggy.outdoor_ambient_energy, 0.6) * shade
	m.probe_ambient_energy *= shade
	for prop: String in ["distance_fog_density", "outdoor_distance_fog_density", "volumetric_fog_density", "outdoor_volumetric_fog_density"]:
		m.set(prop, lerpf(clear.get(prop), foggy.get(prop), k["fog"]))
	m.outdoor_sky_fog = lerpf(clear.outdoor_sky_fog, foggy.outdoor_sky_fog, 0.3 if kind == "windy" else 0.7)
	# dark enough in daytime for the street lights' cells and for people to put a lamp on
	if not clear.street_lights_on and float(k["lamps"]) > 0.0:
		m.street_lights_on = true
		m.street_energy_scale = 0.6 * float(k["lamps"])
		m.porch_lights_on = true
		m.porch_energy_scale = 0.5 * float(k["lamps"])
		m.window_glow_scale = maxf(clear.window_glow_scale, 0.75 * float(k["lamps"]))
	m.saturation = minf(clear.saturation, foggy.saturation) * float(k["colour"]) / 0.86
	m.contrast = lerpf(clear.contrast, foggy.contrast, 0.5)
	return m


static func _grey(c: Color, share: float) -> Color:
	var g := c.get_luminance()
	return Color(g, g, g, c.a).lerp(c, 1.0 - share)


static func _shade(c: Color, bright: float, tint: Color) -> Color:
	var l := c.srgb_to_linear()
	var a := c.a
	l = Color(minf(l.r * bright * tint.r, 1.0), minf(l.g * bright * tint.g, 1.0), minf(l.b * bright * tint.b, 1.0)).linear_to_srgb()
	l.a = a
	return l
