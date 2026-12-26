class_name SnowTracks
extends Node
## Footprints, paw marks and tyre tracks in the snow (climate.gd owns it).
##
## snow_cover.gdshader lays the snow over the finished picture, so a track is a
## mark on a map which that shader reads: where something has trodden, the snow
## is thinner and the edges of the print catch the light. The map is in sheets
## of 10.24 m, 2 cm to the pixel, made where something treads first; the sixteen
## round the camera are with the graphics card. Snow that goes on falling fills
## the tracks again, and they go when the snow goes.

const SHEET := 10.24                 # metres, as in snow_cover.gdshader
const WIDE := 512                    # pixels
const PIXEL := SHEET / WIDE
const AROUND := 4                    # sheets each way with the card, as in snow_cover.gdshader
const MOST := 170                    # sheets in all: half a megabyte each
const LIES := 0.28                   # so much snow takes a print
const TURNS := 48                    # ways a stamp can point
const UPLOADS := 12.0                # sheets a second that go to the card
const BAND := 64                     # rows of a sheet that fill up in one frame
const FILLS := 300.0                 # seconds of the thickest snowfall that leave a third of a track
const WARM := 16                     # as many as snow_cover.gdshader asks about
const FURRY := {"dog": 0.75, "cat": 0.45, "rabbit": 0.35, "squirrel": 0.3}      # how far round them no snow stays

## What a mark looks like: ovals as [to the right, ahead, half its width, half its length] in metres.
const MARKS := {
	"boot": [[0.0, 0.066, 0.060, 0.094], [0.0, -0.022, 0.040, 0.086], [0.0, -0.104, 0.047, 0.056]],
	"shoe": [[0.0, 0.060, 0.051, 0.082], [0.0, -0.018, 0.030, 0.076], [0.0, -0.094, 0.039, 0.046]],
	"paw": [[0.0, -0.010, 0.030, 0.026], [-0.020, 0.024, 0.014, 0.016], [0.020, 0.024, 0.014, 0.016]],
	"cat": [[0.0, 0.0, 0.022, 0.024]],
	"hoof": [[-0.014, 0.0, 0.014, 0.036], [0.014, 0.0, 0.014, 0.036]],
	"hop": [[-0.045, 0.10, 0.018, 0.050], [0.045, 0.10, 0.018, 0.050], [0.012, -0.06, 0.016, 0.020], [-0.010, -0.15, 0.016, 0.020]],
	"tyre": [],                      # half its width is in TYRES
	"wide tyre": [],
}
const TYRES := {"tyre": 0.095, "wide tyre": 0.14}
const TYRE_LONG := 0.15
## How the animals go: mark, metres from one to the next, and off the middle to either side.
const GAITS := {
	"deer": ["hoof", 0.46, 0.07], "dog": ["paw", 0.27, 0.07], "cat": ["cat", 0.17, 0.03],
	"rabbit": ["hop", 0.55, 0.0], "squirrel": ["cat", 0.22, 0.05],
}

static var _stamps := {}             # "kind turn" -> Image

var climate: Climate
var cover: ShaderMaterial
var prints := 0                      # made so far, for the tests

var _sheets := {}                    # Vector2i -> Image
var _dirty := {}                     # Vector2i -> true
var _card: ImageTextureLayered
var _shown: Array[Vector2i] = []     # what each layer is meant to show
var _layers := PackedVector4Array()  # x, z of the sheet, 1 if there is something on it
var _last := {}                      # instance id -> where it trod last
var _folk: Townsfolk
var _traffic: StreetTraffic
var _wild: Wildlife
var _look := 0.0
var _upload_in := 0.0
var _filling: Array = []             # sheets still to be filled this time round
var _row := 0
var _round := 0.0                    # seconds since the last time round
var _fresh: Image


func setup(owner_: Climate, material: ShaderMaterial) -> void:
	name = "SnowTracks"
	climate = owner_
	cover = material
	process_priority = 30                  # when everybody has moved
	_shown.resize(AROUND * AROUND)
	_shown.fill(Vector2i(9999, 9999))
	_layers.resize(AROUND * AROUND)
	cover.set_shader_parameter("sheets", _layers)


static func forget() -> void:
	_stamps.clear()


func _process(delta: float) -> void:
	if climate.snow < 0.04:
		if not _sheets.is_empty():
			wipe()
		return
	_look -= delta
	if _look <= 0.0:
		_look = 1.0
		_find()
	if climate.snow > LIES:
		_everyone()
	_fill_up(delta)
	var cam := get_viewport().get_camera_3d()
	if cam:
		_warm_ones(cam.global_position)
		if not _sheets.is_empty():
			_give(cam.global_position, delta)


func wipe() -> void:
	_sheets.clear()
	_dirty.clear()
	_last.clear()
	_filling.clear()
	_shown.fill(Vector2i(9999, 9999))
	_layers.fill(Vector4.ZERO)
	cover.set_shader_parameter("sheets", _layers)


# --- Who treads where --------------------------------------------------------------------

func _find() -> void:
	var main := climate.main
	if _folk == null:
		_folk = main.find_child("Townsfolk", true, false) as Townsfolk
	if _traffic == null:
		_traffic = main.find_child("StreetTraffic", true, false) as StreetTraffic
	if _wild == null:
		_wild = main.find_child("Wildlife", true, false) as Wildlife


func _everyone() -> void:
	var player := climate.main.get("player") as CharacterBody3D
	if player and player.visible and player.is_on_floor():
		var pace := Vector2(player.velocity.x, player.velocity.z).length()
		_walk(player, "boot", lerpf(0.66, 1.25, smoothstep(1.4, 5.0, pace)), 0.10)
	if _folk:
		for p in _folk.people:
			if p.is_visible_in_tree() and p.state in ["walk", "run"]:
				_walk(p, "boot" if p.spec["sex"] == "m" else "shoe", 1.0 if p.state == "run" else 0.64, 0.085)
	if _wild:
		for a in _wild.animals:
			if GAITS.has(a.kind) and a.visible and not a.held:
				var how: Array = GAITS[a.kind]
				_walk(a, how[0], how[1], how[2])
	if _traffic:
		for d in _traffic.everyone:
			_roll(d.car)
		if _traffic.line_four.bus:
			_roll(_traffic.line_four.bus)


## The snow melts on who is warm: tells the shader where they are, the nearest first.
func _warm_ones(eye: Vector3) -> void:
	var near := []
	var player := climate.main.get("player") as CharacterBody3D
	if player and player.visible:
		var at := player.global_position
		near.append([0.0, Vector4(at.x, at.z, at.y + 1.35, 0.55)])
	if _folk:
		for p in _folk.people:
			var gap := eye.distance_squared_to(p.global_position)
			if gap < 1600.0 and p.is_visible_in_tree():
				var sits := p.state.begins_with("sit")
				near.append([gap, Vector4(p.global_position.x, p.global_position.z, p.ground_level() + (0.92 if sits else 1.35), 0.8 if sits else 0.55)])
	if _wild:
		for a in _wild.animals:
			var gap := eye.distance_squared_to(a.global_position)
			if gap < 1600.0 and FURRY.has(a.kind) and a.is_visible_in_tree():
				near.append([gap, Vector4(a.global_position.x, a.global_position.z, 1000.0, FURRY[a.kind])])
	near.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var out := PackedVector4Array()
	out.resize(WARM)
	for i in mini(near.size(), WARM):
		out[i] = near[i][1]
	cover.set_shader_parameter("warm", out)
	cover.set_shader_parameter("warm_count", mini(near.size(), WARM))


## Somebody on foot: one mark for every step, left and right by turns.
func _walk(who: Node3D, kind: String, stride: float, off: float) -> void:
	var id := who.get_instance_id()
	var at := who.global_position
	if not _last.has(id):
		_last[id] = [at, false]
		return
	var was: Array = _last[id]
	var gone := Vector2(at.x - was[0].x, at.z - was[0].z)
	var far := gone.length()
	if far > 3.0:
		_last[id] = [at, was[1]]
		return
	if far < stride:
		return
	var yaw := atan2(gone.x, gone.y)
	var ahead := gone / far
	var right := Vector2(-ahead.y, ahead.x)
	var foot := Vector2(was[0].x, was[0].z)
	var left: bool = was[1]
	for i in int(far / stride):
		foot += ahead * stride
		if _open(foot, at.y):
			mark(kind, foot + right * (-off if left else off), yaw)
		left = not left
	_last[id] = [Vector3(foot.x, at.y, foot.y), left]


## A car: its hind wheels, and the front ones where they do not run in the same track.
func _roll(car: StreetCar) -> void:
	if not is_instance_valid(car) or not car.is_visible_in_tree():
		return
	var id := car.get_instance_id()
	var place := car.global_transform
	if not _last.has(id):
		_last[id] = place
		return
	var was: Transform3D = _last[id]
	var far := was.origin.distance_to(place.origin)
	if far < 0.12:
		return
	_last[id] = place
	if far > 6.0:
		return
	var kind := "wide tyre" if car.kind in ["bus", "van", "tow"] else "tyre"
	var wheels := [Vector3(car.track, 0, 0), Vector3(-car.track, 0, 0)]
	if absf(car.steer) > 0.03:
		wheels += [Vector3(car.track, 0, car.wheelbase), Vector3(-car.track, 0, car.wheelbase)]
	for w: Vector3 in wheels:
		var from := was * w
		var to := place * w
		var way := Vector2(to.x - from.x, to.z - from.z)
		if way.length() < 0.02 or not _open(Vector2(to.x, to.z), to.y):
			continue
		var yaw := atan2(way.x, way.y)
		var steps := ceili(way.length() / (TYRE_LONG * 0.8))
		for i in steps:
			mark(kind, Vector2(from.x, from.z) + way * (float(i) / steps), yaw)


## Does snow lie here: is this the topmost thing, and out in the open?
func _open(at: Vector2, y: float) -> bool:
	return absf(climate.heights.at(at.x, at.y) - y) < 0.4


# --- The map -----------------------------------------------------------------------------------

## Press a mark into the snow. `yaw` as a node's: 0 looks down +z.
func mark(kind: String, at: Vector2, yaw: float) -> void:
	var stamp := _stamp(kind, posmod(roundi(yaw / TAU * TURNS), TURNS))
	var size := stamp.get_width()
	var low := at - Vector2.ONE * size * PIXEL * 0.5
	var first := Vector2i((low / SHEET).floor())
	var last := Vector2i(((low + Vector2.ONE * size * PIXEL) / SHEET).floor())
	for z in range(first.y, last.y + 1):
		for x in range(first.x, last.x + 1):
			var cell := Vector2i(x, z)
			var sheet: Image = _sheets.get(cell)
			if sheet == null:
				if _sheets.size() >= MOST:
					continue
				sheet = _empty()
				_sheets[cell] = sheet
			sheet.blend_rect(stamp, Rect2i(0, 0, size, size), Vector2i(((low - Vector2(cell) * SHEET) / PIXEL).round()))
			_dirty[cell] = true
	prints += 1


## How deep the snow is trodden at a point, 0..1 (for the tests).
func depth(at: Vector2) -> float:
	var cell := Vector2i((at / SHEET).floor())
	if not _sheets.has(cell):
		return 0.0
	var p := Vector2i(((at - Vector2(cell) * SHEET) / PIXEL).floor())
	return (_sheets[cell] as Image).get_pixelv(p.clampi(0, WIDE - 1)).r


static func _empty() -> Image:
	var sheet := Image.create_empty(WIDE, WIDE, false, Image.FORMAT_LA8)
	sheet.fill(Color(0, 0, 0, 1))
	return sheet


## A mark pointing one of TURNS ways: white where it is pressed in, as see-through as it is shallow.
static func _stamp(kind: String, turn: int) -> Image:
	var key := "%s %d" % [kind, turn]
	if _stamps.has(key):
		return _stamps[key]
	var reach: float = Vector2(TYRES[kind], TYRE_LONG * 0.5).length() if TYRES.has(kind) else 0.0
	for o: Array in MARKS[kind]:
		reach = maxf(reach, Vector2(absf(o[0]) + o[2], absf(o[1]) + o[3]).length())
	var size := 2 * ceili(reach / PIXEL) + 2
	var out := Image.create_empty(size, size, false, Image.FORMAT_LA8)
	var yaw := turn * TAU / TURNS
	var ahead := Vector2(sin(yaw), cos(yaw))
	var right := Vector2(-ahead.y, ahead.x)
	for y in size:
		for x in size:
			var deep := 0.0
			for part in 4:                                      # four looks into every pixel
				var d := (Vector2(x + 0.25 + 0.5 * (part & 1), y + 0.25 + 0.5 * (part >> 1)) - Vector2.ONE * size * 0.5) * PIXEL
				deep += _pressed(kind, d.dot(right), d.dot(ahead)) * 0.25
			out.set_pixel(x, y, Color(1, 1, 1, deep))
	_stamps[key] = out
	return out


static func _pressed(kind: String, u: float, v: float) -> float:
	if TYRES.has(kind):
		var wide: float = TYRES[kind]
		if absf(u) > wide or absf(v) > TYRE_LONG * 0.5:
			return 0.0
		return 0.62 + 0.38 * smoothstep(-0.3, 0.3, cos(u / wide * TAU * 1.5))           # three ribs
	var deep := 0.0
	for o: Array in MARKS[kind]:
		var r := Vector2((u - o[0]) / o[2], (v - o[1]) / o[3]).length()
		deep = maxf(deep, 1.0 - smoothstep(0.72, 1.12, r))
	return deep


## Falling snow fills the tracks, a band of one sheet in every frame.
func _fill_up(delta: float) -> void:
	_round += delta
	if climate.snowing < 0.05 or _sheets.is_empty():
		_filling.clear()
		_round = 0.0
		return
	if _filling.is_empty():
		if _round < 8.0:
			return
		_filling = _sheets.keys()
		_fresh = Image.create_empty(WIDE, BAND, false, Image.FORMAT_LA8)
		_fresh.fill(Color(0, 0, 0, clampf(_round * climate.snowing / FILLS, 0.01, 0.5)))
		_round = 0.0
		_row = 0
	var cell: Vector2i = _filling[-1]
	if _sheets.has(cell):
		(_sheets[cell] as Image).blend_rect(_fresh, Rect2i(0, 0, WIDE, BAND), Vector2i(0, _row))
	_row += BAND
	if _row >= WIDE:
		_row = 0
		_dirty[cell] = true
		_filling.pop_back()


## The sheets round the camera, to the graphics card: a few a second, the nearest first.
func _give(eye: Vector3, delta: float) -> void:
	_upload_in -= delta
	var first := Vector2i(roundi(eye.x / SHEET), roundi(eye.z / SHEET)) - Vector2i.ONE * (AROUND / 2)
	var best := Vector2i.ZERO
	var near := INF
	var changed := false
	for z in range(first.y, first.y + AROUND):
		for x in range(first.x, first.x + AROUND):
			var cell := Vector2i(x, z)
			var layer := posmod(x, AROUND) + AROUND * posmod(z, AROUND)
			if _shown[layer] != cell:
				_shown[layer] = cell
				_layers[layer] = Vector4.ZERO
				changed = true
				if _sheets.has(cell):
					_dirty[cell] = true
			if _dirty.has(cell):
				var gap := Vector2(eye.x, eye.z).distance_squared_to((Vector2(cell) + Vector2(0.5, 0.5)) * SHEET)
				gap *= 1.0 if _layers[layer].z > 0.0 else 0.2         # what is not there at all comes first
				if gap < near:
					near = gap
					best = cell
	if near < INF and _upload_in <= 0.0:
		_upload_in = 1.0 / UPLOADS
		_dirty.erase(best)
		_upload(best)
		changed = true
	if changed:
		cover.set_shader_parameter("sheets", _layers)


func _upload(cell: Vector2i) -> void:
	var layer := posmod(cell.x, AROUND) + AROUND * posmod(cell.y, AROUND)
	if _card == null:
		var blank := _empty()
		blank.generate_mipmaps()
		var all: Array[Image] = []
		for i in AROUND * AROUND:
			all.append(blank)
		_card = Texture2DArray.new()
		_card.create_from_images(all)
		cover.set_shader_parameter("tracks", _card)
	var picture := (_sheets[cell] as Image).duplicate() as Image
	picture.generate_mipmaps()
	_card.update_layer(picture, layer)
	_layers[layer] = Vector4(cell.x, cell.y, 1.0, 0.0)
