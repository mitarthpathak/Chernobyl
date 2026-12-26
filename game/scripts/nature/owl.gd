class_name Owl
extends Animal
## An owl on its branch after dark. Only the head moves, all the way round if
## need be. It looks at whoever is below, and calls.

var calls: Array = []
var pause := Vector2(20.0, 50.0)
var _t := 0.0
var _glance := 0.0


func ready_to_go(manager: Wildlife, which: String, at: Vector3, way: float, says: Array, every: Vector2) -> void:
	drawn = 60.0
	setup(which, manager)
	held = true
	rest = "sit"
	calls = says
	pause = every
	position = at
	yaw = way
	basis = Basis(Vector3.UP, yaw)
	_t = rng.randf_range(3.0, 9.0)


func think(dt: float) -> void:
	_t -= dt
	_glance -= dt
	var out := not wild.day and wild.storm < 0.9
	if out != visible and (wild.eye.distance_to(position) > 25.0 or not wild.in_view(position)):
		visible = out
	if not visible:
		return
	if gap < 11.0:
		watch = wild.guest + Vector3(0, 1.5, 0)
	elif _glance <= 0.0:
		_glance = rng.randf_range(1.2, 6.0)
		var a := yaw + rng.randf_range(-2.3, 2.3)
		watch = position + Vector3(sin(a), rng.randf_range(-0.45, 0.10), cos(a)) * 8.0
	if _t <= 0.0:
		_t = rng.randf_range(pause.x, pause.y)
		cry(calls[rng.randi() % calls.size()], -2.0, 1.0, 11.0)


func far_round() -> float:
	return 2.5


func startle(at: Vector3) -> void:
	if at.distance_to(position) < 30.0:
		_t = rng.randf_range(40.0, 90.0)                 # quiet for a while
