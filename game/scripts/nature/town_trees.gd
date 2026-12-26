class_name TownTrees
extends RefCounted
## Some of the town's own trees change from bare ones into pines, oaks,
## maples and birches, on the same roots (town.gd offers each tree with `takes`
## while it builds its batches, and calls `plant` at the end).
##
## The ones in the gardens are chosen by hand below; along the west edge, the
## high path and Mill Road the choice is WoodKinds', so the mixture carries on
## from the wood beyond. A tree's collision is added by town.gd as before.

## name -> [kind, size]
const GARDENS := {
	"tree_0": ["maple_red", 0.74], "tree_2": ["oak_a", 0.74], "tree_3": ["hemlock_a", 1.0],
	"tree_4": ["maple_gold", 0.70], "tree_5": ["birch_a", 0.95], "tree_6": ["pine_b", 0.95],
	"tree_8": ["maple_red", 0.62], "tree_9": ["birch_a", 0.88], "tree_11": ["pine_a", 0.90],
	"tree_12": ["oak_b", 0.62], "tree_13": ["hemlock_b", 1.15],
	"tree_y0": ["birch_b", 0.72], "tree_y1": ["hemlock_b", 0.62], "tree_y2": ["maple_gold", 0.42],
	"tree_y3": ["birch_b", 0.78], "tree_y5": ["hemlock_b", 0.55],
	"edgetree_0": ["oak_a", 0.86], "edgetree_1": ["pine_a", 1.05], "edgetree_2": ["maple_gold", 0.78],
	"edgetree_3": ["pine_c", 1.08], "edgetree_4": ["birch_a", 1.05], "edgetree_5": ["pine_b", 1.20],
	"edgetree_6": ["oak_b", 0.76], "edgetree_7": ["maple_red", 0.85], "edgetree_8": ["hemlock_a", 1.05],
	"edgetree_9": ["pine_c", 1.12], "edgetree_10": ["birch_a", 1.08], "edgetree_11": ["pine_a", 1.16],
	"edgetree_12": ["oak_a", 0.82], "edgetree_13": ["maple_gold", 0.76], "edgetree_14": ["pine_b", 1.15],
}
## Rows and copses whose trees follow the wood; the bare ones among them stay town.gd's.
const WILD := ["copse_", "milltree_"]
const PATCH := 16.0
## Metres: how far off the leaves themselves are drawn, before the picture takes over.
const NEAR := 72.0
## What lies under a tree: colour of the carpet of leaves.
const FALLEN := {"maple_red": Color(1.15, 0.62, 0.42), "maple_gold": Color(1.25, 0.98, 0.50),
	"oak": Color(0.92, 0.72, 0.52), "birch": Color(1.20, 1.05, 0.55)}

## The trees of the gardens as they stand: [kind, Transform3D, name] (Wildlife looks for branches and trunks).
static var standing: Array = []

var stats := {"garden": 0, "wild": 0}
var _kinds := WoodKinds.new()
var _taken: Array = []          # [kind, Transform3D]
var _under: Array = []          # [foot, radius, colour]


func takes(mi: MeshInstance3D) -> bool:
	if "--no-nature" in OS.get_cmdline_user_args():       # for comparing
		return false
	var n := String(mi.name)
	var kind := ""
	var size := 1.0
	if GARDENS.has(n):
		kind = GARDENS[n][0]
		size = GARDENS[n][1]
		stats["garden"] += 1
	else:
		if not WILD.any(func(w: String) -> bool: return n.begins_with(w)):
			return false
		var o := mi.position
		var dice := fposmod(sin(o.x * 12.9898 + o.z * 78.233) * 43758.5453, 1.0)
		kind = _kinds.at(Vector2(o.x, o.z), dice, PATCH)
		if kind == WoodKinds.BARE:
			return false
		size = mi.scale.x * WoodKinds.fit(kind) * 0.92
		stats["wild"] += 1
	var turn := mi.rotation.y
	_taken.append([kind, Transform3D(Basis(Vector3.UP, turn).scaled(Vector3.ONE * size), mi.position)])
	if GARDENS.has(n):
		standing.append([kind, _taken[-1][1], n])
	mi.queue_free()
	return true


## Put them in. `chunks` and `horizon` are town.gd's lists of what is drawn
## near and what is drawn far; it applies the quality setting to both.
func plant(town: Node3D, chunks: Array, horizon: Array[MultiMeshInstance3D]) -> void:
	var near := {}
	var far := {}
	for t: Array in _taken:
		var o := (t[1] as Transform3D).origin
		var square := Vector2i(floori(o.x / PATCH), floori(o.z / PATCH))
		var key := [square, t[0]]
		if not near.has(key):
			near[key] = []
		near[key].append(t[1])
		if not far.has(square):
			far[square] = []
		far[square].append(t)
		for k: String in FALLEN:
			if (t[0] as String).begins_with(k) and o.x > -44.0 and o.z < 58.0:
				_under.append([o, float(NatureKit.info(t[0])["radius"]) * (t[1] as Transform3D).basis.get_scale().x, FALLEN[k]])
	for key: Array in near:
		var node := NatureKit.batch(key[1], near[key])
		node.visibility_range_end_margin = 2.0
		town.add_child(node)
		chunks.append([node, NEAR, false])
	for square: Vector2i in far:
		var node := NatureKit.far_batch(far[square])
		node.visibility_range_begin_margin = 2.0
		town.add_child(node)
		horizon.append(node)
	stats["batches"] = near.size() + far.size()


## The carpet of leaves each garden tree has dropped (WorldPass's decals).
func carpets(wp: WorldPass) -> void:
	for u: Array in _under:
		var r: float = u[1]
		for k in 2:
			var a := (u[0] as Vector3).x * 1.7 + k * 2.4
			var off := Vector3(cos(a), 0, sin(a)) * r * 0.35
			wp.decal(PhotoTextures.GEN + "fallen_leaves_ground.png", (u[0] as Vector3) + off + Vector3(0, 0.25, 0), Vector3.DOWN,
				r * 1.5, r * 1.5, 1.1, u[2], Vector3(cos(a * 1.9), 0, sin(a * 1.9)), 55.0)
