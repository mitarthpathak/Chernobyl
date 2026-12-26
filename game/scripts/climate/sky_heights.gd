class_name SkyHeights
extends RefCounted
## What the sky can see: for every spot in the town, how high the topmost
## surface is. Rain and snow stop there, so none falls through a roof, and
## splashes, drips and blown leaves know where the ground is.
##
## Read once with rays from above when the town has been built (0.4 m apart,
## 174 000 of them in about half a second). Scripts read the array; the
## weather's shaders read the texture: metres in red, and in green 1 where
## the surface is hard (road, pavement, roof), 0 where it is grass or earth.
##
## Trunks, poles and people are looked through: they are thin, and a drop that
## stopped on top of a trunk's collision shape would hang in the air.

const X0 := -99.0
const Z0 := -49.0
const STEP := 0.4
const WIDE := 362                    # x: -99 .. 45.8
const DEEP := 480                    # z: -49 .. 143
const TOP := 34.0
const NOTHING := -60.0               # no ground at all: outside the town
const SOFT := ["lawn", "grass", "dirt", "yard", "leaf", "bank", "beyond", "land", "wood_floor", "terrain"]
const HARD_YARDS := ["yard_concrete", "mill_yard"]

var heights := PackedFloat32Array()
var hard := PackedByteArray()
var texture: ImageTexture
var rect := Vector4(X0, Z0, 1.0 / (WIDE * STEP), 1.0 / (DEEP * STEP))
var _space: PhysicsDirectSpaceState3D
var _ray := PhysicsRayQueryParameters3D.new()


## `world` is any node in the town's world. Takes about half a second: call it behind the loading screen.
static func read(world: Node3D) -> SkyHeights:
	var h := SkyHeights.new()
	h._read(world)
	return h


func _read(world: Node3D) -> void:
	heights.resize(WIDE * DEEP)
	hard.resize(WIDE * DEEP)
	_space = world.get_world_3d().direct_space_state
	_ray.collision_mask = 1
	var skip: Array[RID] = []
	for body in world.get_tree().get_nodes_in_group("street_cars"):
		if not body.get("stays"):                                      # it rains on the roof of a car that never moves
			skip.append((body as CollisionObject3D).get_rid())
	for body: Node in world.find_children("*", "StaticBody3D", true, false):
		if body.name.begins_with("col_") or body.name.begins_with("edge_wall"):
			skip.append((body as CollisionObject3D).get_rid())         # trunks, poles, bins; the unseen walls round the map
	_ray.exclude = skip
	var kinds := {}                                                    # body -> hard or not
	var pairs := PackedFloat32Array()
	pairs.resize(WIDE * DEEP * 2)
	for j in DEEP:
		var z := Z0 + (j + 0.5) * STEP
		for i in WIDE:
			var hit := _down(X0 + (i + 0.5) * STEP, z)
			var k := j * WIDE + i
			var y := NOTHING
			var firm := 0
			if hit:
				y = hit["position"].y
				var id: int = hit["collider_id"]
				if not kinds.has(id):
					kinds[id] = _is_hard(hit["collider"])
				firm = kinds[id]
			heights[k] = y
			hard[k] = firm
			pairs[k * 2] = y
			pairs[k * 2 + 1] = firm
	var image := Image.create_from_data(WIDE, DEEP, false, Image.FORMAT_RGF, pairs.to_byte_array())
	image.convert(Image.FORMAT_RGH)                                    # half floats: every card can filter them
	texture = ImageTexture.create_from_image(image)


func _down(x: float, z: float) -> Dictionary:
	_ray.from = Vector3(x, TOP, z)
	_ray.to = Vector3(x, -30.0, z)
	return _space.intersect_ray(_ray)


func _is_hard(body: Node) -> int:
	var n := (String(body.name) + " " + String(body.get_parent().name if body.get_parent() else &"")).to_lower()
	for word: String in HARD_YARDS:
		if n.contains(word):
			return 1
	for word: String in SOFT:
		if n.contains(word):
			return 0
	return 1


## The topmost surface at x, z (the nearest reading).
func at(x: float, z: float) -> float:
	if x < X0 or z < Z0:
		return NOTHING
	var i := int((x - X0) / STEP)
	var j := int((z - Z0) / STEP)
	if i >= WIDE or j >= DEEP:
		return NOTHING
	return heights[j * WIDE + i]


## Is the topmost surface at x, z road, pavement or a roof, not grass or earth?
func is_hard(x: float, z: float) -> bool:
	var i := int((x - X0) / STEP)
	var j := int((z - Z0) / STEP)
	return x >= X0 and z >= Z0 and i < WIDE and j < DEEP and hard[j * WIDE + i] == 1


## Is there a roof over this point?
func covered(p: Vector3) -> bool:
	return at(p.x, p.z) > p.y + 0.6


## How far this point is under cover: 0 in the open, 1 well inside, a porch in between.
func shelter(p: Vector3) -> float:
	var over := 0
	for d: Vector2 in [Vector2.ZERO, Vector2(1.2, 0), Vector2(-1.2, 0), Vector2(0, 1.2), Vector2(0, -1.2),
			Vector2(2.6, 0), Vector2(-2.6, 0), Vector2(0, 2.6), Vector2(0, -2.6)]:
		if at(p.x + d.x, p.z + d.y) > p.y + 0.6:
			over += 1
	return over / 9.0


## Tell a weather shader where the surfaces are.
func give_to(m: ShaderMaterial) -> void:
	m.set_shader_parameter("heights", texture)
	m.set_shader_parameter("heights_rect", rect)


## The edges of the roofs, where the rain runs off: x, y, z of the edge and in w the ground below it.
func eaves() -> PackedVector4Array:
	var out := PackedVector4Array()
	for j in range(1, DEEP - 1):
		for i in range(1, WIDE - 1):
			var k := j * WIDE + i
			var top := heights[k]
			if top < 1.6 or hard[k] == 0:
				continue
			for d: Array in [[1, 1.0, 0.0], [-1, -1.0, 0.0], [WIDE, 0.0, 1.0], [-WIDE, 0.0, -1.0]]:
				var below := heights[k + int(d[0])]
				if below < NOTHING + 1.0 or top - below < 2.0:
					continue
				var from := Vector2(X0 + (i + 0.5) * STEP, Z0 + (j + 0.5) * STEP)
				var way := Vector2(d[1], d[2])
				var near := 0.0                                         # still on the roof
				var far := STEP                                         # already past it
				var edge := top
				for n in 5:
					var mid := (near + far) * 0.5
					var hit := _down(from.x + way.x * mid, from.y + way.y * mid)
					if hit and hit["position"].y > top - 1.2:
						near = mid
						edge = hit["position"].y
					else:
						far = mid
				var side := Vector2(-way.y, way.x)
				for along: float in [-0.12, 0.13]:
					var p := from + way * (far + 0.015) + side * along
					out.append(Vector4(p.x, edge - 0.06, p.y, below))
	return out
