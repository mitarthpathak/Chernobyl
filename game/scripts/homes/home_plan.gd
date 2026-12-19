class_name HomePlan
extends RefCounted
## Local floor coordinates are (right, into the house) in metres. All openings
## and dimensions come from the closed Blender leaf, including mirrored porches.

const PLASTER := 0.055
const LINING := 0.167
const ROOMS := ["Hall", "Living", "Kitchen", "Bedroom", "Bath"]
const FACES := ["front", "right", "back", "left"]
const ALONG := [Vector2.RIGHT, Vector2.DOWN, Vector2.LEFT, Vector2.UP]

var lot: String
var address: String
var width: float
var depth: float
var height: float
var entry: Vector2
var serial: int
var frame: Transform3D
var bounds: Rect2
var rooms: Dictionary[String, Rect2] = {}
var openings: Array[Dictionary] = []
var portals: Dictionary[String, Vector2] = {}
var into_room: Dictionary[String, Vector2] = {}
var side_entry: bool
var mirrored: bool


func _init(leaf: MeshInstance3D) -> void:
	var spec: Dictionary = leaf.get_meta("extras")
	lot = spec.lot
	address = spec.address
	serial = hash(address)
	width = float(spec.frontage)
	depth = float(spec.depth)
	height = float(spec.ceiling)
	bounds = Rect2(0, 0, width, depth)
	var offset := Vector3(-float(spec.hinge), 0, float(spec.setback))
	frame = leaf.global_transform * Transform3D(Basis(), offset)
	var rng := RandomNumberGenerator.new()
	rng.seed = serial
	entry = Vector2(float(spec.door_at) + float(spec.opening) / 2, 0)
	_passage("Hall", entry, Vector2.DOWN, spec.opening, spec.leaf_height)
	for window: Array in JSON.parse_string(spec.windows):
		var wall := FACES.find(window[0])
		var axis: Vector2 = ALONG[wall]
		var at := corner(bounds, wall) + axis * (float(window[1]) + float(window[2]) / 2)
		(
			openings
			. append(
				{
					"centre": at,
					"axis": axis,
					"span": float(window[2]),
					"sill": float(window[3]),
					"top": float(window[4]),
					"state": window[5],
					"inward": Vector2(-axis.y, axis.x),
				}
			)
		)
	mirrored = entry.x > width * 0.63
	side_entry = mirrored or entry.x < width * 0.37
	if side_entry:
		_return_hall(rng)
	else:
		_central_hall(rng)


static func corner(rect: Rect2, face: int) -> Vector2:
	match face % 4:
		1:
			return Vector2(rect.end.x, rect.position.y)
		2:
			return rect.end
		3:
			return Vector2(rect.position.x, rect.end.y)
		_:
			return rect.position


static func xyz(xd: Vector2, y := 0.0) -> Vector3:
	return Vector3(xd.x, y, -xd.y)


func world(xd: Vector2, y := 0.0) -> Vector3:
	return frame * xyz(xd, y)


func contains(local: Vector3) -> bool:
	return local.y > -0.21 and local.y < height and bounds.has_point(Vector2(local.x, -local.z))


func nearest_edge(local: Vector3) -> float:
	var at := Vector2(local.x, -local.z)
	var ground := at.distance_to(at.clamp(Vector2.ZERO, bounds.size))
	return maxf(ground, maxf(-local.y, local.y - height))


func room_at(point: Vector2) -> String:
	for key: String in rooms:
		if rooms[key].has_point(point):
			return key
	return ""


func clear_room(key: String) -> Rect2:
	var r := rooms[key]
	var a := r.position
	var b := r.end
	a.x += LINING if a.x < 0.01 else PLASTER
	a.y += LINING if a.y < 0.01 else PLASTER
	b.x -= LINING if b.x > width - 0.01 else PLASTER
	b.y -= LINING if b.y > depth - 0.01 else PLASTER
	return Rect2(a, b - a)


func _passage(key: String, at: Vector2, normal: Vector2, span: float, top := 2.107) -> void:
	portals[key] = at
	into_room[key] = normal
	(
		openings
		. append(
			{
				"centre": at,
				"axis": Vector2(normal.y, -normal.x),
				"span": span,
				"sill": 0.0,
				"top": top,
				"state": "door",
				"key": key,
			}
		)
	)


func _central_hall(rng: RandomNumberGenerator) -> void:
	var half := 1.03 if width > 10.0 else rng.randf_range(0.686, 0.788)
	var left := entry.x - half
	var right := entry.x + half
	rooms["Hall"] = Rect2(left, 0, 2 * half, depth)
	var kitchen_left := serial % 3 != 0
	for side in [-1, 1]:
		var x := left if side < 0 else right
		var x0 := 0.0 if side < 0 else right
		var span := left if side < 0 else width - right
		var cook: bool = kitchen_left == (side < 0)
		var fore := "Kitchen" if cook else "Living"
		var back := "Bath" if cook else "Bedroom"
		var share := rng.randf_range(0.52, 0.574) if cook else rng.randf_range(0.46, 0.518)
		var split := _between_windows(side, depth * share)
		rooms[fore] = Rect2(x0, 0, span, split)
		rooms[back] = Rect2(x0, split, span, depth - split)
		var along := Vector2.RIGHT * float(side)
		_passage(fore, Vector2(x, maxf(1.856, split * 0.537)), along, 1.135 if cook else 1.31)
		_passage(back, Vector2(x, lerpf(split, depth, 0.545)), along, 1.018)


## Keep a partition off the glazed part of a side window, including its casing.
func _between_windows(side: int, split: float) -> float:
	for cut in openings:
		if cut.state == "door" or cut.inward.x != -side:
			continue
		var middle: Vector2 = cut.centre
		var delta := split - middle.y
		var stop := float(cut.span) * 0.5 + 0.159
		if absf(delta) < stop:
			split = middle.y + (stop if delta > 0 else -stop)
	return split


## A side porch leads into a vestibule, then turns across the middle of
## the house. The bathroom fits at the end of the passage. The two rear
## rooms have independent doors. Reflect the entire plan for a right entry.
func _return_hall(rng: RandomNumberGenerator) -> void:
	var front := depth * 0.393
	var rear := front + 1.854
	var elbow := (width - entry.x if mirrored else entry.x) + 0.807
	var tub := width - clampf(width * 0.282, 2.04, 2.38)
	var split := width * rng.randf_range(0.445, 0.483)
	var cook_left := serial % 5 == 4
	var left := "Kitchen" if cook_left else "Bedroom"
	var right := "Bedroom" if cook_left else "Kitchen"
	rooms["Hall"] = Rect2(0, 0, elbow, front)
	rooms["Passage"] = Rect2(0, front, tub, rear - front)
	rooms["Living"] = Rect2(elbow, 0, width - elbow, front)
	rooms["Bath"] = Rect2(tub, front, width - tub, rear - front)
	rooms[left] = Rect2(0, rear, split, depth - rear)
	rooms[right] = Rect2(split, rear, width - split, depth - rear)
	_passage("Living", Vector2(elbow, front * 0.595), Vector2.RIGHT, 1.197)
	_passage("Passage", Vector2(elbow * 0.5, front), Vector2.DOWN, elbow - 0.53, height - 0.18)
	_passage("Bath", Vector2(tub, (front + rear) * 0.5), Vector2.RIGHT, 0.933)
	_passage(left, Vector2(split * 0.577, rear), Vector2.DOWN, 1.062)
	_passage(right, Vector2(minf(split + 1.081, tub - 0.67), rear), Vector2.DOWN, 1.038)
	if mirrored:
		for key: String in rooms:
			var room := rooms[key]
			room.position.x = width - room.end.x
			rooms[key] = room
		for cut in openings:
			if cut.state == "door" and cut.key != "Hall":
				var at: Vector2 = cut.centre
				cut.centre = Vector2(width - at.x, at.y)
				portals[cut.key] = cut.centre
				into_room[cut.key] *= Vector2(-1, 1)
