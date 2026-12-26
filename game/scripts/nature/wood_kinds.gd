class_name WoodKinds
extends RefCounted
## Which tree stands where. The wood round the town is a mixed one, as they
## are in that country: pines and hemlocks in dark groves, oaks that keep their
## brown leaves into the winter, a maple still burning here and there, birches
## where the light comes in. The rest have dropped everything already.
##
## Slow noise makes the groves, so a kind keeps company with its own; the place
## of every tree, its size and its lean stay what they were.

const BARE := ""
## Beside the bare tree the size was rolled for (9.3 m), how big each kind grows.
const FIT := {"pine": 0.98, "hemlock": 0.95, "wood_oak": 0.86, "wood_maple": 0.84, "wood_red": 0.86, "birch": 0.98}

var _dark := _noise(311, 0.0155)
var _leaf := _noise(1207, 0.0190)
var _light := _noise(2203, 0.0300)


static func _noise(seed_: int, frequency: float) -> FastNoiseLite:
	var n := FastNoiseLite.new()
	n.seed = seed_
	n.frequency = frequency
	n.fractal_octaves = 2
	return n


## The tree at p; `dice` (0..1) decides within the mixture of the place. The
## picture of a kind changes from one square of `patch` metres to the next, so
## a patch of wood is a handful of batches and not one for each tree.
func at(p: Vector2, dice: float, patch := 48.0) -> String:
	var conifer := lerpf(0.09, 0.80, smoothstep(0.02, 0.34, _dark.get_noise_2d(p.x, p.y)))
	var birch := lerpf(0.04, 0.55, smoothstep(0.12, 0.40, _light.get_noise_2d(p.x, p.y))) * (1.0 - conifer)
	var leafy := lerpf(0.12, 0.72, smoothstep(-0.02, 0.32, _leaf.get_noise_2d(p.x, p.y))) * (1.0 - conifer - birch)
	var square := Vector2i(floori(p.x / patch), floori(p.y / patch))
	var turn := posmod(square.x * 5 + square.y * 11, 12)
	if dice < conifer:
		# hemlocks like the shade of the pines and the damp ground to the north
		if dice < conifer * (0.62 if turn % 3 else 0.35):
			return ["pine_a", "pine_b", "pine_c"][turn % 3]
		return "hemlock_a" if turn % 2 else "hemlock_b"
	dice -= conifer
	if dice < birch:
		return "birch_a" if turn % 4 < 2 else "birch_b"
	dice -= birch
	if dice < leafy:
		return ["wood_oak", "wood_oak", "wood_maple", "wood_oak", "wood_red", "wood_maple"][turn % 6]
	return BARE


static func fit(kind: String) -> float:
	for k: String in FIT:
		if kind.begins_with(k):
			return FIT[k]
	return 1.0


## Can something be nailed to its trunk or built in its fork?
static func plain_trunk(kind: String) -> bool:
	return kind == BARE or kind.begins_with("wood_") or kind.begins_with("pine")
