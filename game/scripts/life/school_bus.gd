class_name SchoolBus
extends StreetCar
## Number 12 of the Chernobyl Consolidated Schools, at the kerb before the
## school since the last afternoon it ran. Its door stands open: one can go in
## and sit down in the dry.
##
## Nobody rides it. But at night, to somebody who has walked through to the
## back, there are children a long way off, on their way home; it swells, and
## stops at once, and the lamps that say STOP come on.

const BACK := 1.2                    # metres ahead of the rear axle: behind this the voices are
const AGAIN := 260.0                 # seconds until they may come back

var heard := 0                       # how many times (the life test asks)
var _voices: AudioStreamPlayer3D
var _in := 0.0                       # seconds somebody has been at the back
var _quiet := 0.0
var _flash := 0.0                    # seconds the lamps still go
var _red: OmniLight3D
var _tock := 0


func _ready() -> void:
	super()
	open_door(1.0)
	set_process(true)


## Is this point inside, between the floor and the roof?
func inside(at: Vector3) -> bool:
	var p := to_local(at)
	return absf(p.x) < 1.12 and p.y > 0.7 and p.y < 2.8 and p.z > -back + 0.1 and p.z < 4.75


func _process(delta: float) -> void:
	super(delta)
	_quiet -= delta
	var main := get_tree().current_scene
	var player: Node3D = main.get("player") if main and "player" in main else null
	var at_the_back := player != null and player.visible and _camera_far < 14.0 and inside(player.global_position + Vector3.UP * 0.4) \
			and to_local(player.global_position).z < BACK
	_in = _in + delta if at_the_back else 0.0
	if _in > 5.0 and _quiet <= 0.0 and _night(main):
		ride()
	if _flash > 0.0:
		_flash -= delta
		var beat := int(_flash / 0.55)
		if beat != _tock:
			_tock = beat
			var on := beat % 2 == 0 and _flash > 0.0
			_glow("red", 5.0 if on else 0.0)
			_red.visible = on
			hear("tick" if on else "tock", -8.0, Vector3(0.5, 1.4, 4.4), 0.7)


func _night(main: Node) -> bool:
	var presets := main.get_node_or_null("LightingPresets")
	var h: float = presets.get("time_hours") if presets else 12.0
	return h > 20.0 or h < 5.5


## Children, far away, and then not. The recording rises for twenty seconds and is cut off.
func ride() -> void:
	heard += 1
	_quiet = AGAIN
	Talk.learn("children")
	if _voices == null:
		_voices = _sound("children", 2.6, 16.0, -11.0, false)
		_voices.position = Vector3(0.0, 1.35, 3.6)              # in front, where nobody is
		_red = _omni(Color(1.0, 0.04, 0.03), 11.0, Vector3(0, 2.95, 5.4))
		_red.light_energy = 2.2
		_voices.finished.connect(func() -> void:
			_flash = 0.55 * 7.0
			_tock = 0)
	_voices.play()
