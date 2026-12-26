class_name Climate
extends Node
## The weather over Chernobyl: what falls, how it blows, how cold it is, and
## how that changes by itself (docs/CLIMATE.md).
##
## LightingPresets lights the town and knows Sunny, Normal, Hazy and Foggy.
## This adds Windy, Drizzle, Rain, Storm and Snow to its looks
## (climate_looks.gd) and everything a look cannot show: rain that stops at the
## roofs, wet streets, water off the eaves, thunder, snow that settles and
## melts, wind in the trees and the leaves, and their sounds.
##
## Weather changes by itself every few minutes, unless a kind has been picked
## in the menu (F4, or F5 for the next one). Self-tests and screenshot tools
## get the old, still air: nothing changes there unless `-- --climate=storm` or
## another kind is given.
##
## Others ask `Climate.current` (null in the house world): `rain`, `snowing`,
## `strength`, `temperature`, `sheltered(at)`.

## rain, snow  how hard it comes down, 0..1
## wind        1 = the light air of a still day, 3 = a storm
## gust        how uneven it blows
## warm        degrees more or less than the hour's usual
## lasts       minutes before it changes by itself
## next        what it can turn into, and how likely
const KINDS := {
	"clear": {"label": "Sunny", "rain": 0.0, "snow": 0.0, "wind": 1.0, "gust": 0.35, "warm": 1.5, "lasts": Vector2(2.5, 4.5),
		"next": {"normal": 4.0, "windy": 2.0, "hazy": 1.0}},
	"normal": {"label": "Normal", "rain": 0.0, "snow": 0.0, "wind": 1.15, "gust": 0.4, "warm": 0.0, "lasts": Vector2(2.0, 4.0),
		"next": {"windy": 3.0, "drizzle": 2.5, "clear": 2.0, "foggy": 1.0, "snow": 0.6}},
	"hazy": {"label": "Hazy", "rain": 0.0, "snow": 0.0, "wind": 0.7, "gust": 0.2, "warm": 0.5, "lasts": Vector2(2.0, 3.5),
		"next": {"normal": 3.0, "clear": 2.0, "foggy": 1.0}},
	"foggy": {"label": "Foggy", "rain": 0.0, "snow": 0.0, "wind": 0.55, "gust": 0.2, "warm": -1.0, "lasts": Vector2(2.0, 4.0),
		"next": {"normal": 2.0, "drizzle": 2.5, "windy": 1.0, "snow": 0.6}},
	"windy": {"label": "Windy", "rain": 0.0, "snow": 0.0, "wind": 2.7, "gust": 0.9, "warm": -0.5, "lasts": Vector2(1.6, 3.0),
		"next": {"rain": 3.0, "storm": 1.5, "drizzle": 1.0, "normal": 1.5}},
	"drizzle": {"label": "Drizzle", "rain": 0.26, "snow": 0.0, "wind": 1.1, "gust": 0.4, "warm": -1.0, "lasts": Vector2(1.6, 3.0),
		"next": {"rain": 3.5, "normal": 1.5, "foggy": 1.5}},
	"rain": {"label": "Rain", "rain": 0.66, "snow": 0.0, "wind": 1.7, "gust": 0.6, "warm": -2.0, "lasts": Vector2(2.0, 3.6),
		"next": {"storm": 2.5, "drizzle": 2.5, "normal": 1.0}},
	"storm": {"label": "Storm", "rain": 1.0, "snow": 0.0, "wind": 3.1, "gust": 1.0, "warm": -2.5, "lasts": Vector2(2.0, 3.2),
		"next": {"rain": 3.0, "drizzle": 1.0}},
	"snow": {"label": "Snow", "rain": 0.0, "snow": 0.75, "wind": 0.95, "gust": 0.45, "warm": -8.0, "lasts": Vector2(2.6, 4.0),
		"next": {"normal": 2.0, "foggy": 1.0, "clear": 1.0}},
}
## In this order on F5 and in the menus.
const ORDER := ["clear", "normal", "hazy", "foggy", "windy", "drizzle", "rain", "storm", "snow"]
const SECTION := "climate"
const FIRST_CHANGE := 70.0             # seconds into a game before the weather first turns
const TURN_SECONDS := 22.0             # the light takes this long to follow weather that changes by itself

## What gets darker and shinier in the rain, by the name of its material: how
## much is left of its roughness and of its colour, and its shine when wet.
const WETTABLE := {
	"road": [0.40, 0.66, 0.62], "road_patch": [0.40, 0.66, 0.62], "paint_marking": [0.5, 0.8, 0.6], "paint_white": [0.5, 0.8, 0.6],
	"sidewalk": [0.46, 0.68, 0.58], "concrete": [0.50, 0.70, 0.55], "concrete_yard": [0.50, 0.70, 0.55],
	"photo_mill_yard_concrete": [0.50, 0.70, 0.55], "barrier_concrete": [0.6, 0.74, 0.5], "manhole": [0.5, 0.75, 0.6],
	"roof_shingle": [0.50, 0.72, 0.55], "roof_slate": [0.42, 0.70, 0.6], "roof_tin": [0.55, 0.82, 0.6],
	"wood_weathered": [0.72, 0.72, 0.45], "porch_deck": [0.62, 0.78, 0.5], "plywood": [0.75, 0.75, 0.45],
	"brick": [0.72, 0.80, 0.45], "siding": [0.78, 0.88, 0.45], "leaves": [0.55, 0.72, 0.5], "decal_leaves": [0.55, 0.72, 0.5],
	"m_ground_dirt": [0.6, 0.7, 0.5], "lawn_dead": [0.75, 0.75, 0.45], "lawn_leafy": [0.7, 0.75, 0.45], "grass_card": [0.8, 0.8, 0.45],
	"metal_painted": [0.8, 0.95, 0.5], "metal_rust": [0.7, 0.82, 0.5],
}

static var current: Climate

var main: Node
var presets: LightingPresets
var heights: SkyHeights
var falling: Precipitation
var lightning: Lightning
var sound: ClimateSound
var tracks: SnowTracks

var kind := "normal"
var auto := true
var rain := 0.0                        # what is coming down now, eased
var snowing := 0.0
var wet := 0.0                         # how wet the streets are
var snow := 0.0                        # how much of it lies
var strength := 1.0                    # the wind now, gusts included
var gust := 0.0
var wind := Vector2(0.87, 0.49)        # the way it blows: x east, y south
var temperature := 8.0                 # degrees Celsius
var cabin := 0.0                       # the camera is in a car: metres round it where nothing falls (life/my_car.gd)

var _still := false                    # a test or a camera run: the old air, nothing changes
var _no_save := false
var _blow := 1.0                       # the wind without its gusts
var _until := 0.0                      # seconds to the next change
var _since := 0.0                      # seconds of this weather
var _time := 0.0
var _drift := Vector2.ZERO
var _clouds := Vector2.ZERO
var _bolt_in := 6.0
var _noise := FastNoiseLite.new()
var _rng := RandomNumberGenerator.new()
var _wettable: Array = []              # [material, roughness, colour, specular, how it changes]
var _wet_shown := -1.0
var _given := {}                       # shader value -> last number sent
var _flash_base := [0.0, Color.WHITE, 0.0]
var _flash_shown := [INF, INF]
var _quality := ""
var _buttons: Array[Button] = []
var _auto_box: CheckBox
var _status: Label
var _status_timer := 0.0


## In the town only; `null` in the house world. Call after LightingPresets.attach.
static func attach(main_node: Node) -> Climate:
	var town := main_node.get_tree().get_first_node_in_group("outdoor_world") as Node3D
	var looks := main_node.get_node_or_null("LightingPresets") as LightingPresets
	if town == null or looks == null:
		return null
	var c := Climate.new()
	c.name = "Climate"
	c.main = main_node
	c.presets = looks
	c.heights = SkyHeights.read(town)
	main_node.add_child(c)
	return c


func _enter_tree() -> void:
	current = self


func _exit_tree() -> void:
	if current == self:
		current = null


func _ready() -> void:
	process_priority = 20                  # after LightingPresets and the town: the flash goes on top of their light
	_rng.randomize()
	_noise.frequency = 1.0
	ClimateLooks.add_to(presets)
	falling = Precipitation.new()
	falling.setup(heights)
	add_child(falling)
	tracks = SnowTracks.new()
	tracks.setup(self, falling.lying)
	add_child(tracks)
	lightning = Lightning.new()
	add_child(lightning)
	sound = ClimateSound.new()
	add_child(sound)
	lightning.struck.connect(sound.roll)
	var town := get_tree().get_first_node_in_group("outdoor_world")
	var leaves := town.get_node_or_null("FallingLeaves") as FallingLeaves
	if leaves:
		leaves.know(heights)
	if town.has_node("Town"):
		GrassField.sow(get_parent(), town.get_node("Town"), heights)      # blades of grass on the lawns (scripts/nature/)
	_find_wettable(town)
	_load_settings()
	_build_menu()
	_setup_input()
	temperature = _usual_temperature()
	_until = FIRST_CHANGE
	settle()
	if "--climate-selftest" in OS.get_cmdline_user_args():
		ClimateTest.run.call_deferred(self)


## Everything as it would be had this weather gone on for a while: streets wet, snow lying.
func settle() -> void:
	var k: Dictionary = KINDS[kind]
	rain = k["rain"]
	snowing = k["snow"]
	wet = smoothstep(0.0, 0.3, rain)
	snow = 1.0 if snowing > 0.0 else 0.0
	_blow = 1.0 if _still else k["wind"]
	falling.flow = rain
	temperature = _usual_temperature()
	_since = 60.0
	_wet_shown = -1.0


# --- Which weather ---------------------------------------------------------------

## Change the weather. By hand it stays; by itself (`turn`) the light follows slowly.
func choose(which: String, by_hand := true, save := true) -> void:
	if not KINDS.has(which):
		return
	kind = which
	_since = 0.0
	if by_hand:
		auto = false
	_until = _minutes(which)
	presets._start_fade()
	presets.weather = which
	if by_hand:
		presets._toast_look()
	else:
		presets.fade_seconds = TURN_SECONDS
	presets._sync_ui()
	_sync()
	if save:
		_save_settings()


func next_kind() -> void:
	choose(ORDER[(ORDER.find(kind) + 1) % ORDER.size()])


func set_auto(on: bool, save := true) -> void:
	auto = on
	if on:
		_until = minf(_until, 45.0)
	_sync()
	if save:
		_save_settings()


func _minutes(which: String) -> float:
	var span: Vector2 = KINDS[which]["lasts"]
	return _rng.randf_range(span.x, span.y) * 60.0


## What this weather turns into. Snow only comes when it is cold enough for it, fog when it is not blowing.
func pick_next(from: String, roll: float) -> String:
	var choices: Dictionary = (KINDS[from]["next"] as Dictionary).duplicate()
	if choices.has("snow"):
		choices["snow"] = float(choices["snow"]) * (2.5 if _hour_temperature() < 5.0 else 0.6)
	var sum := 0.0
	for w in choices:
		sum += choices[w]
	var at := roll * sum
	for w: String in choices:
		at -= choices[w]
		if at <= 0.0:
			return w
	return choices.keys()[-1]


func _process(delta: float) -> void:
	_time += delta
	if presets.weather != kind:
		# picked in one of the older menus
		if KINDS.has(presets.weather):
			kind = presets.weather
			auto = false
			_since = 0.0
			_until = _minutes(kind)
			_sync()
			_save_settings()
	if auto and not _still:
		_until -= delta
		if _until <= 0.0:
			choose(pick_next(kind, _rng.randf()), false)
	_ease(delta)
	_blow_about(delta)
	_send()
	var cam := get_viewport().get_camera_3d()
	if cam:
		_show(cam, delta)
	_storm(delta, cam)
	_flash()
	_status_timer -= delta
	if _status_timer <= 0.0 and presets._panel and presets._panel.visible:
		_status_timer = 0.5
		_status.text = describe()


# --- Slow changes ------------------------------------------------------------------

func _ease(delta: float) -> void:
	var k: Dictionary = KINDS[kind]
	_since += delta
	# the sky darkens and the wind gets up before the first drops
	var falls: bool = _since > 5.0
	rain = move_toward(rain, float(k["rain"]) if falls or float(k["rain"]) < rain else rain, delta / 14.0)
	snowing = move_toward(snowing, float(k["snow"]) if falls or float(k["snow"]) < snowing else snowing, delta / 14.0)
	if not _still:
		_blow = move_toward(_blow, k["wind"], delta * 0.16)
	if rain > 0.02:
		wet = move_toward(wet, smoothstep(0.0, 0.3, rain), delta / 22.0)
	else:
		wet = move_toward(wet, 0.35 if snow > 0.05 and snowing < 0.02 else 0.0, delta / 150.0)
	falling.flow = move_toward(falling.flow, rain, delta / (10.0 if rain > falling.flow else 55.0))
	if snowing > 0.05:
		snow = move_toward(snow, 1.0, delta * snowing / 60.0)
	else:
		snow = move_toward(snow, 0.0, delta / (45.0 if rain > 0.1 else 110.0))
	temperature = move_toward(temperature, _usual_temperature(), delta * 0.12)


## Late autumn, 42 degrees north: 2 at dawn, 11 in the early afternoon.
func _hour_temperature() -> float:
	return 6.5 + 4.5 * cos((presets.time_hours - 14.5) / 24.0 * TAU)


func _usual_temperature() -> float:
	var t := _hour_temperature() + float(KINDS[kind]["warm"])
	return minf(t, 0.5) if float(KINDS[kind]["snow"]) > 0.0 else t


## What it is like to stand about in: wind and rain make it colder than the thermometer says.
func feels_like() -> float:
	return temperature - float(KINDS[kind]["wind"]) * 1.2 - rain * 1.5


func _blow_about(delta: float) -> void:
	var uneven := 0.35 if _still else float(KINDS[kind]["gust"])
	if _still:
		strength = 1.0
		gust = 0.3
	else:
		gust = clampf(0.5 + 0.75 * _noise.get_noise_2d(_time * 0.16, 7.0) + 0.45 * _noise.get_noise_2d(_time * 0.55, 31.0), 0.0, 1.0)
		strength = _blow * lerpf(1.0, 0.62 + 0.76 * gust, uneven)
		var way := 0.51 + 0.5 * _noise.get_noise_2d(_time * 0.021, 77.0)
		wind = Vector2(cos(way), sin(way))
	_drift += wind * strength * 2.6 * delta              # BLOW in climate.gdshaderinc
	_drift = Vector2(fposmod(_drift.x, 7200.0), fposmod(_drift.y, 7200.0))        # a whole number of every box that wraps


## The wind and the wet for every shader that asks (project.godot, [shader_globals]).
func _send() -> void:
	RenderingServer.global_shader_parameter_set("climate_wind", Vector4(wind.x, wind.y, strength, gust))
	RenderingServer.global_shader_parameter_set("climate_drift", _drift)
	for pair: Array in [["climate_rain", rain], ["climate_wet", wet], ["climate_snowing", snowing], ["climate_snow", snow]]:
		if absf(float(_given.get(pair[0], -1.0)) - float(pair[1])) > 0.002:
			_given[pair[0]] = pair[1]
			RenderingServer.global_shader_parameter_set(pair[0], pair[1])


func _show(cam: Camera3D, delta: float) -> void:
	if main.quality != _quality:
		_quality = main.quality
		falling.set_quality(_quality)
	var p := presets.preset()
	var sky := p.ambient_color.srgb_to_linear() * p.outdoor_ambient_energy * 0.95
	falling.update(cam, rain, snowing, snow, Vector3(sky.r, sky.g, sky.b) + Vector3.ONE * lightning.glow * 0.5)
	var at := cam.global_position
	var covered := maxf(heights.shelter(at), 1.0 if cabin > 0.0 else 0.0)
	falling.keep_out(cabin)
	sound.in_car = cabin > 0.0
	sound.update(delta, covered, rain, snowing, falling.flow, strength, gust, 1.0 - wet)
	if absf(wet - _wet_shown) > 0.01:
		_wet_shown = wet
		_wet_everything()
	# faster clouds in a stronger wind
	if presets._town_sky_material and not _still:
		_clouds += Vector2(wind.x, wind.y) * 0.0036 * (0.6 + strength * strength * 0.9) * delta
		presets._town_sky_material.set_shader_parameter("drift", _clouds)


# --- Lightning ------------------------------------------------------------------------

func _storm(delta: float, cam: Camera3D) -> void:
	if kind != "storm" or rain < 0.55 or _still or cam == null:
		return
	_bolt_in -= delta
	if _bolt_in <= 0.0:
		_bolt_in = _rng.randf_range(6.0, 19.0)
		lightning.strike(cam.global_position, 330.0 * exp(_rng.randf_range(0.0, 2.2)))


## A stroke lights the town for a moment. The key light, the sky and the light from it are
## LightingPresets' own: what it set is kept, and put back when the flash is over.
func _flash() -> void:
	var g := lightning.glow
	var key: DirectionalLight3D = main.moon
	var env: Environment = main.world_env.environment
	if g <= 0.004 and is_inf(_flash_shown[0]):
		return
	if is_inf(_flash_shown[0]) or not is_equal_approx(key.light_energy, _flash_shown[0]):
		_flash_base[0] = key.light_energy
		_flash_base[1] = key.light_color
	if is_inf(_flash_shown[1]) or not is_equal_approx(env.ambient_light_energy, _flash_shown[1]):
		_flash_base[2] = env.ambient_light_energy
	key.light_energy = _flash_base[0] + 3.2 * g
	key.light_color = (_flash_base[1] as Color).lerp(Color(0.78, 0.86, 1.0), clampf(g * 2.0, 0.0, 1.0))
	env.ambient_light_energy = _flash_base[2] + 1.1 * g
	_flash_shown = [key.light_energy, env.ambient_light_energy]
	if presets._town_sky_material:
		var p := presets.preset()
		var lift := Color(0.55, 0.62, 0.75) * g * 0.8
		presets._town_sky_material.set_shader_parameter("cloud_lit", p.sky_cloud_lit + lift)
		presets._town_sky_material.set_shader_parameter("cloud_shade", p.sky_cloud_shade + lift * 0.7)
	if g <= 0.004:
		key.light_energy = _flash_base[0]
		key.light_color = _flash_base[1]
		env.ambient_light_energy = _flash_base[2]
		_flash_shown = [INF, INF]


# --- Wet streets -------------------------------------------------------------------------

func _find_wettable(town: Node) -> void:
	var seen := {}
	for mi: MeshInstance3D in town.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh:
			for s in mi.mesh.get_surface_count():
				_note(mi.get_active_material(s), seen)
	for mm: MultiMeshInstance3D in town.find_children("*", "MultiMeshInstance3D", true, false):
		if mm.multimesh and mm.multimesh.mesh:
			_note(mm.material_override, seen)
			for s in mm.multimesh.mesh.get_surface_count():
				_note(mm.multimesh.mesh.surface_get_material(s), seen)


func _note(m: Material, seen: Dictionary) -> void:
	if m == null or seen.has(m):
		return
	seen[m] = true
	var b := m as BaseMaterial3D
	if b and WETTABLE.has(b.resource_name):
		_wettable.append([b, b.roughness, b.albedo_color, b.metallic_specular, WETTABLE[b.resource_name]])
	elif m is ShaderMaterial and (m as ShaderMaterial).get_shader_parameter("moisture") != null:
		_wettable.append([m, 0.0, Color.WHITE, 0.0, []])


func _wet_everything() -> void:
	for w: Array in _wettable:
		if w[0] is ShaderMaterial:
			# paving that has its own idea of how damp it is (it follows the look): never drier than the rain
			var m := w[0] as ShaderMaterial
			m.set_shader_parameter("moisture", lerpf(float(m.get_shader_parameter("moisture")), 1.0, wet))
			continue
		var b := w[0] as BaseMaterial3D
		var how: Array = w[4]
		b.roughness = float(w[1]) * lerpf(1.0, how[0], wet)
		var c: Color = (w[2] as Color) * lerpf(1.0, how[1], wet)
		c.a = (w[2] as Color).a
		b.albedo_color = c
		b.metallic_specular = lerpf(w[3], maxf(how[2], w[3]), wet)


# --- For the others ------------------------------------------------------------------------

## 0 in the open .. 1 indoors: how much cover there is over a point.
func sheltered(at: Vector3) -> float:
	return heights.shelter(at)


## Would somebody standing here get wet?
func rained_on(at: Vector3) -> bool:
	return rain > 0.08 and not heights.covered(at)


## What a foot comes down on out here: "snow", "wet" where water stands on something hard, or "" for neither.
func underfoot(at: Vector3) -> String:
	if (snow < 0.35 and wet < 0.6) or absf(heights.at(at.x, at.z) - at.y) > 0.4:
		return ""
	return "snow" if snow >= 0.35 else ("wet" if heights.is_hard(at.x, at.z) else "")


## Is it dark enough under this sky for a driver to have the lamps on?
func gloomy() -> bool:
	return kind in ["hazy", "foggy", "rain", "storm", "snow", "drizzle"]


## Can you see your breath?
func breath() -> float:
	return clampf((9.0 - temperature) / 8.0, 0.0, 1.0)


func describe() -> String:
	var from := fposmod(rad_to_deg(atan2(-wind.x, wind.y)), 360.0)
	var names := ["N", "NE", "E", "SE", "S", "SW", "W", "NW"]
	return "%s   %d \u00b0C   wind %d km/h from %s%s" % [KINDS[kind]["label"], roundi(temperature),
		roundi(strength * strength * 3.2 + strength * 5.0), names[roundi(from / 45.0) % 8], "   changing" if auto else ""]


# --- Settings, keys, menu ---------------------------------------------------------------------

func _load_settings() -> void:
	kind = presets.weather if KINDS.has(presets.weather) else "normal"
	var config := ConfigFile.new()
	if config.load(BuildFlavor.settings_file()) == OK:
		var saved := str(config.get_value(SECTION, "kind", kind))
		if ClimateLooks.KINDS.has(saved):
			kind = saved                                   # the older kinds are kept by LightingPresets
		var on: Variant = config.get_value(SECTION, "auto", auto)
		if on is bool:
			auto = on
	var asked := ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--climate=") and KINDS.has(arg.get_slice("=", 1)):
			asked = arg.get_slice("=", 1)
		elif arg in GameFeel.TEST_ARGS or arg.ends_with("-selftest") \
				or arg.begins_with("--preset=") or arg.begins_with("--weather="):
			_still = true
			_no_save = true
	if asked:
		kind = asked
		auto = false
		_still = false
		_no_save = true
	elif _still:
		kind = presets.weather
		auto = false
	if kind != presets.weather:
		presets.weather = kind
		presets._show_target()
		presets._sync_ui()


func _save_settings() -> void:
	if _no_save:
		return
	var config := ConfigFile.new()
	config.load(BuildFlavor.settings_file())             # keep the other sections
	config.set_value(SECTION, "kind", kind)
	config.set_value(SECTION, "auto", auto)
	if not kind in LightingPresets.WEATHER_CHOICES:
		config.set_value(LightingPresets.SECTION, "weather", "normal")
	else:
		config.set_value(LightingPresets.SECTION, "weather", kind)
	config.save(BuildFlavor.settings_file())


func _setup_input() -> void:
	if not InputMap.has_action("next_weather"):
		InputMap.add_action("next_weather")
		var e := InputEventKey.new()
		e.physical_keycode = KEY_F5
		InputMap.action_add_event("next_weather", e)
	var hud: Label = main.get("_hud")
	if hud and not hud.text.contains("F5"):
		hud.text += "   F5 weather"


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("next_weather"):
		next_kind()
		get_viewport().set_input_as_handled()


## Two more rows in the World menu (F4), under its own weather buttons.
func _build_menu() -> void:
	if presets._panel == null:
		return
	var box := presets._panel.get_child(0).get_child(0) as VBoxContainer
	var row := presets._row(box, "")
	for w: String in ClimateLooks.KINDS:
		var b := presets._toggle_button(row, ClimateLooks.KINDS[w]["label"], choose.bind(w))
		b.set_meta("weather", w)
		_buttons.append(b)
	box.move_child(row, 3)
	row = presets._row(box, "Climate")
	_auto_box = CheckBox.new()
	_auto_box.text = "CHANGES BY ITSELF"
	_auto_box.toggled.connect(func(on: bool) -> void: set_auto(on))
	row.add_child(_auto_box)
	box.move_child(row, 4)
	row = presets._row(box, "Outside")
	_status = Label.new()
	_status.modulate = Color(1, 1, 1, 0.75)
	row.add_child(_status)
	box.move_child(row, 5)
	presets._panel.position.y -= 50.0
	_sync()


func _sync() -> void:
	if _auto_box == null:
		return
	for b in _buttons:
		b.set_pressed_no_signal(b.get_meta("weather") == kind)
	_auto_box.set_pressed_no_signal(auto)
	_status.text = describe()
