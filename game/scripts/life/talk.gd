class_name Talk
extends CanvasLayer
## What the people say, and what they have been told.
##
## assets/life/talk.json holds the lines. For each of the people: what they say
## first, what they make of the night, the day and the weather, their story bit
## by bit, how they greet and take leave; and what they have to say once the
## player has found something out (`learn`). A "|" splits a line into breaths.
## "pairs" is what two of them can be overheard saying, "any" is for everybody.
##
##   E in front of somebody   they stop and talk; E again hurries them on
##   walking away             ends it
##
## Nothing here is voiced: the lines stand at the foot of the picture, the
## mouth and the hands move with them.

const FILE := "res://assets/life/talk.json"
const EAR := 8.5                     # metres from which talk can be made out
const LEFT := 4.8                    # farther than that from a talk the player has walked off
const GREET_AGAIN := 240.0           # seconds
const LEAN := 0.46                   # metres the camera moves aside during a talk
## What can be found out, and what E says then to those who want to know.
const NEWS := {
	"toby": "tell %s about the grey cat",
	"biscuit": "tell %s about the dog",
	"log": "tell %s about the foreman's log",
	"tone": "ask %s about the horn",
	"bus": "tell %s about the bus",
	"children": "tell %s about the school bus",
	"pumpkin": "talk to %s",
}

static var current: Talk
static var known := {}               # what the player has found out
static var told := {}                # who -> {key: how much of it}

var lines := {}
var talker: Townsperson              # whom the player talks to
var aside: Array[Townsperson] = []   # two who are overheard
var _queue: Array = []               # [person, words] still to come
var _now: Townsperson                # whose words stand there
var _left := 0.0
var _pause := 0.0
var _next_aside := 6.0
var _greeted := {}                   # who -> when
var _last := {}                      # who + key -> index of the line said last
var _box: VBoxContainer
var _name: Label
var _line: Label
var _shown := 0.0
var _rng := RandomNumberGenerator.new()


static func forget() -> void:
	known.clear()
	told.clear()
	current = null


## The player has found something out.
static func learn(key: String) -> void:
	known[key] = true


static func has_told(who: String, key: String) -> bool:
	return told.get(who, {}).has(key)


## Something short, said in passing, if nobody else is speaking.
static func remark(p: Townsperson, key: String) -> void:
	if current:
		current._remark(p, key)


static func stop_with(p: Townsperson) -> void:
	if current and (current.talker == p or p in current.aside or current._now == p):
		current._end()


func _init() -> void:
	name = "Talk"
	layer = 5
	current = self
	_rng.randomize()
	lines = (load(FILE) as JSON).data


func _exit_tree() -> void:
	if current == self:
		current = null


func _ready() -> void:
	_box = VBoxContainer.new()
	_box.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_box.offset_left = 0.0
	_box.offset_right = 0.0
	_box.offset_top = -236.0
	_box.offset_bottom = -138.0                       # clear of the line that says what E does
	_box.alignment = BoxContainer.ALIGNMENT_END
	_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_box.add_theme_constant_override("separation", 2)
	_box.modulate.a = 0.0
	add_child(_box)
	_name = _label(15, Color(0.93, 0.76, 0.49))
	_line = _label(22, Color(0.96, 0.95, 0.92))
	_line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_line.custom_minimum_size.x = 820.0


func _label(size: int, colour: Color) -> Label:
	var l := Label.new()
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", colour)
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.85))
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.55))
	l.add_theme_constant_override("outline_size", 5)
	l.add_theme_constant_override("shadow_offset_x", 1)
	l.add_theme_constant_override("shadow_offset_y", 1)
	_box.add_child(l)
	return l


# --- What there is to say ---------------------------------------------------------

func _of(who: String) -> Dictionary:
	return lines["people"].get(who, {})


func title(who: String) -> String:
	return _of(who).get("name", who.capitalize())


func _first_name(who: String) -> String:
	var full := title(who)
	if full.begins_with("Officer "):
		return full
	return full.get_slice(" ", 0)


func _memory(who: String) -> Dictionary:
	if not told.has(who):
		told[who] = {}
	return told[who]


## The news they have not heard yet, "" if there is none for them.
func news(who: String) -> String:
	var mine := _of(who)
	for key: String in NEWS:
		if known.has(key) and mine.has(key) and not _memory(who).has(key):
			return key
	return ""


## One of several lines, never the same twice running.
func _pick(who: String, key: String, from: Array) -> String:
	var tag := who + key
	var i := _rng.randi() % from.size()
	if from.size() > 1 and i == _last.get(tag, -1):
		i = (i + 1) % from.size()
	_last[tag] = i
	return from[i]


## What there is to say about the sky, or the hour.
func _opener(who: String) -> String:
	var mine := _of(who)
	var climate := Climate.current
	var keys: Array[String] = []
	if climate:
		var wild := {
			"storm": climate.kind == "storm",
			"rain": climate.rain > 0.12,
			"snow": climate.snowing > 0.15 or climate.snow > 0.25,
			"fog": climate.kind == "foggy",
			"wind": climate.kind == "windy",
			"cold": climate.temperature < 3.0,
		}
		for key: String in wild:
			if wild[key] and mine.has(key):
				keys.append(key)
	for key: String in NEWS:                               # how it went on
		if mine.has(key + "_after") and _memory(who).has(key):
			keys.append(key + "_after")
			keys.append(key + "_after")
	var hour := "day" if _day() else "night"
	if mine.has(hour):
		keys.append(hour)
		keys.append(hour)
	if keys.is_empty():
		return ""
	var pick: String = keys[_rng.randi() % keys.size()]
	if pick == _last.get(who + "opener", "") and keys.size() > 1:
		pick = keys[(keys.find(pick) + 1) % keys.size()]
	_last[who + "opener"] = pick
	return _pick(who, pick, mine[pick])


func _day() -> bool:
	var folk := _folk()
	return folk == null or folk.is_day()


func _folk() -> Townsfolk:
	return get_parent() as Townsfolk


## Everything they say when the player stops them this time.
func compose(who: String) -> Array[String]:
	var mine := _of(who)
	var mind := _memory(who)
	var out: Array[String] = []
	if not mind.has("first") and mine.has("first"):
		mind["first"] = true
		out.append(mine["first"][0])
		return out
	var fresh := news(who)
	if fresh:
		mind[fresh] = true
		out.append(mine[fresh][0])
		return out
	var times: int = mind.get("times", 0)
	mind["times"] = times + 1
	var story: Array = mine.get("story", [])
	var part: int = mind.get("story", 0)
	if times % 2 == 0 or part >= story.size():
		var open := _opener(who)
		if open:
			out.append(open)
	if part < story.size():
		mind["story"] = part + 1
		out.append(story[part])
	elif story and _rng.randf() < 0.3:
		out.append(_pick(who, "story", story))
	if mine.has("bye"):
		out.append(_pick(who, "bye", mine["bye"]))
	return out


# --- Talking to somebody ------------------------------------------------------------

func hint(p: Townsperson) -> String:
	if talker == p:
		return "go on" if _queue else ""
	var fresh := news(p.who)
	if not has_told(p.who, "first"):
		return "talk"
	return (NEWS[fresh] if fresh else "talk to %s") % _first_name(p.who)


func answer(p: Townsperson) -> void:
	if talker == p:
		if _queue:
			_say_next()
		return
	_end()
	talker = p
	p.start_chat()
	for whole in compose(p.who):
		for part in whole.split("|"):
			_queue.append([p, part.strip_edges()])
	_say_next()


func _end() -> void:
	_queue.clear()
	if talker:
		var was := talker
		talker = null
		was.end_chat()
	for p in aside:
		p.body.hush()
	aside.clear()
	_now = null
	_left = 0.0


func _say_next() -> void:
	if _queue.is_empty():
		_end()
		return
	var next: Array = _queue.pop_front()
	_show(next[0], next[1])


## How long a line has to stand to be read.
static func seconds(words: String) -> float:
	return clampf(1.15 + words.length() * 0.053, 1.7, 8.5)


func _show(p: Townsperson, words: String) -> void:
	_now = p
	_left = seconds(words)
	_pause = 0.35
	_name.text = title(p.who).to_upper() if has_told(p.who, "first") else ("" if p != talker else title(p.who).to_upper())
	_name.visible = not _name.text.is_empty()
	_line.text = words
	p.say(words, _left * 0.82)


func _remark(p: Townsperson, key: String) -> void:
	if talker or aside or (_now and _left > 0.6) or not _can_hear(p):
		return
	var from: Array = _of(p.who).get(key, lines["any"].get(key, []))
	if from:
		_show(p, _pick(p.who, key, from).get_slice("|", 0))


func _can_hear(p: Townsperson) -> bool:
	var folk := _folk()
	return folk != null and folk.ear != Vector3.INF and folk.ear.distance_to(p.position) < (EAR if folk.guest != Vector3.INF else EAR + 5.0)


# --- Overhearing two ------------------------------------------------------------------

func runs_between(a: Townsperson, b: Townsperson) -> bool:
	return a in aside and b in aside


func _look_for_aside() -> void:
	var folk := _folk()
	if folk == null or folk.guest == Vector3.INF:
		return
	for key: String in lines["pairs"]:
		var a := folk.person(key.get_slice(" ", 0))
		var b := folk.person(key.get_slice(" ", 1))
		if a == null or b == null or not a.visible or not b.visible:
			continue
		if a.position.distance_to(b.position) > 7.5 or not a.state in ["stand", "sit"] or not b.state in ["stand", "sit"]:
			continue
		var middle := (a.position + b.position) / 2.0
		if folk.guest.distance_to(middle) > EAR - 1.0:
			continue
		var talks: Array = lines["pairs"][key]
		var n: int = _last.get(key, -1) + 1
		_last[key] = n
		aside = [a, b]
		for line: Array in talks[n % talks.size()]:
			_queue.append([a if line[0] == a.who else b, line[1]])
		_next_aside = _rng.randf_range(16.0, 32.0) if n < talks.size() else _rng.randf_range(60.0, 120.0)
		_say_next()
		return


# --- Every frame ------------------------------------------------------------------------

func _process(delta: float) -> void:
	var folk := _folk()
	var guest := folk.guest if folk else Vector3.INF
	if talker:
		if not is_instance_valid(talker) or not talker.visible or guest == Vector3.INF or guest.distance_to(talker.position) > LEFT:
			_end()
	elif aside and (guest == Vector3.INF or guest.distance_to(aside[0].position) > EAR + 3.0):
		_end()
	if _now:
		_left -= delta
		if _left <= 0.0:
			_pause -= delta
			if _pause <= 0.0:
				if _queue:
					_say_next()
				elif talker or aside:
					_end()
				else:
					_now = null
	elif guest != Vector3.INF:
		_next_aside -= delta
		if _next_aside <= 0.0:
			_next_aside = 1.5
			_look_for_aside()
	var want := 0.0
	if _now and _left > 0.0 and is_instance_valid(_now):
		want = 1.0 if talker else clampf((EAR + 2.0 - guest.distance_to(_now.position)) / 3.0, 0.0, 1.0)
	_shown = move_toward(_shown, want, delta * 5.0)
	_box.modulate.a = _shown
	_lean(delta)


## Over the shoulder one's own back hides whoever one talks to: the camera
## moves a little to the side while a talk lasts.
func _lean(delta: float) -> void:
	var main := get_tree().current_scene
	var player := main.get("player") as Node3D if main and "player" in main else null
	var camera := player.get("camera") as Camera3D if player else null
	if camera == null or not camera.is_current():
		return
	var rig: Object = player.get("rig")
	var want := LEAN if talker and not player.get("first_person") and not (rig and rig.get("aiming")) else 0.0
	if want > 0.0:
		var from := camera.global_position
		var q := PhysicsRayQueryParameters3D.create(from, from + camera.global_basis.x * (LEAN + 0.25), 1)
		if camera.get_world_3d().direct_space_state.intersect_ray(q):
			want = 0.0
	if not is_equal_approx(camera.h_offset, want):
		camera.h_offset = move_toward(lerpf(camera.h_offset, want, 1.0 - exp(-3.0 * delta)), want, 0.02 * delta)


## People say good evening. Townsfolk calls this when the player comes near one of them.
func greet(p: Townsperson) -> void:
	var now := Time.get_ticks_msec() / 1000.0
	if now - float(_greeted.get(p.who, -INF)) < GREET_AGAIN:
		return
	if talker or aside or _now:
		return
	_greeted[p.who] = now
	_remark(p, "greet_day" if _day() else "greet_night")
	if _now == p and _rng.randf() < 0.45:
		p.lift_hand()
