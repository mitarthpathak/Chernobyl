class_name ClimateSound
extends Node
## What the weather sounds like where the camera is (climate.gd owns it): rain
## in the open or drumming on the roof, drips after it, wind low and high,
## leaves on the tarmac, thunder. Indoors everything is quieter and dull.
## The sounds are made by projects/08-climate/make_audio.py.

const DIR := "res://assets/climate/"
const LOOPS := ["rain_light", "rain_heavy", "rain_roof", "drips", "wind_low", "wind_high", "leaves_blow"]
const SILENT := -60.0

var shelter := 0.0                   # 0 in the open .. 1 indoors, eased
var in_car := false                  # a car's roof sounds of itself (life/my_car.gd), not like a house

var _loops := {}
var _bus := -1
var _muffle: AudioEffectLowPassFilter
var _thunder: AudioStreamPlayer
var _due: Array[Dictionary] = []     # thunder on its way
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	name = "ClimateSound"
	_bus = AudioServer.get_bus_index("Weather")
	if _bus == -1:
		AudioServer.add_bus()
		_bus = AudioServer.bus_count - 1
		AudioServer.set_bus_name(_bus, "Weather")
		AudioServer.set_bus_send(_bus, "Master")
		_muffle = AudioEffectLowPassFilter.new()
		_muffle.cutoff_hz = 20000.0
		AudioServer.add_bus_effect(_bus, _muffle)
	else:
		_muffle = AudioServer.get_bus_effect(_bus, 0) as AudioEffectLowPassFilter
	for label: String in LOOPS:
		var p := AudioStreamPlayer.new()
		var s := (load(DIR + label + ".ogg") as AudioStreamOggVorbis).duplicate() as AudioStreamOggVorbis
		s.loop = true
		p.stream = s
		p.volume_db = SILENT
		p.bus = "Weather" if label != "rain_roof" else "Master"
		add_child(p)
		_loops[label] = p
	_thunder = AudioStreamPlayer.new()
	_thunder.max_polyphony = 4
	_thunder.bus = "Weather"
	add_child(_thunder)


## Thunder from a stroke `metres` away: later and duller the further it is.
func roll(metres: float) -> void:
	_due.append({"in": metres / Lightning.SOUND, "metres": metres})


func update(delta: float, covered: float, rain: float, snowing: float, flow: float, strength: float, gust: float, dry: float) -> void:
	shelter = move_toward(shelter, covered, delta * 1.4)
	var out := 1.0 - 0.72 * shelter
	_muffle.cutoff_hz = lerpf(20000.0, 1100.0, sqrt(shelter))
	var hush := 1.0 - 0.45 * clampf(snowing, 0.0, 1.0)                  # snow swallows sound
	var blow := clampf((strength - 0.7) / 2.3, 0.0, 1.0)
	_level(delta, "rain_light", 0.55 * smoothstep(0.02, 0.35, rain) * (1.0 - 0.6 * smoothstep(0.5, 1.0, rain)) * out)
	_level(delta, "rain_heavy", 0.85 * smoothstep(0.30, 1.0, rain) * out)
	_level(delta, "rain_roof", 0.0 if in_car else 0.60 * smoothstep(0.05, 1.0, rain) * smoothstep(0.35, 1.0, shelter))
	_level(delta, "drips", 0.50 * smoothstep(0.02, 0.5, flow) * (1.0 - 0.7 * smoothstep(0.4, 0.9, rain)) * (0.45 + 0.55 * out))
	_level(delta, "wind_low", (0.10 * strength + 0.75 * blow * (0.45 + 0.75 * gust)) * out * hush)
	_level(delta, "wind_high", 0.65 * blow * blow * (0.25 + 1.1 * gust) * out)
	_level(delta, "leaves_blow", 0.35 * smoothstep(1.4, 3.0, strength * (0.55 + 0.75 * gust)) * dry * out)
	for d in _due:
		d["in"] -= delta
	while not _due.is_empty() and _due[0]["in"] <= 0.0:
		_play_thunder(_due.pop_front()["metres"])


func _play_thunder(metres: float) -> void:
	var near := metres < 1100.0
	var s := load(DIR + "thunder_%s_%d.ogg" % ["near" if near else "far", _rng.randi() % 3]) as AudioStream
	var p := AudioStreamPlayer.new()
	p.stream = s
	p.bus = "Weather"
	p.pitch_scale = _rng.randf_range(0.88, 1.06)
	p.volume_db = lerpf(1.0, -6.0, clampf(metres / 1100.0, 0.0, 1.0)) if near else lerpf(-3.0, -14.0, clampf((metres - 1100.0) / 3000.0, 0.0, 1.0))
	add_child(p)
	p.play()
	p.finished.connect(p.queue_free)


func _level(delta: float, label: String, level: float) -> void:
	var p: AudioStreamPlayer = _loops[label]
	var want := linear_to_db(maxf(level, 0.0005))
	p.volume_db = lerpf(p.volume_db, maxf(want, SILENT), 1.0 - exp(-delta * 3.0))
	if p.volume_db > SILENT + 4.0:
		if not p.playing:
			p.play(_rng.randf() * p.stream.get_length())
	elif p.playing and want <= SILENT + 1.0:
		p.stop()


func level_of(label: String) -> float:
	return (_loops[label] as AudioStreamPlayer).volume_db
