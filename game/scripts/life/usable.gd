class_name Usable
extends RefCounted
## Things in the street that E does something with: an animal to stroke, a
## person to talk to, a car to get into.
##
## Such a node joins the group "usable" and has
##   use_hint() -> String      what E would do, "" when nothing now
##   use(player)               do it
##   use_reach() -> float      metres
##   use_at() -> Vector3       the place to look at
## main.gd asks here after its doors and what the homes have to touch.

const GROUP := "usable"


static func nearest(player: Node3D) -> Node3D:
	var best: Node3D = null
	var best_score := INF
	var ahead := Basis(Vector3.UP, player.view_yaw()) * Vector3.FORWARD
	var here := player.global_position
	for n: Node3D in player.get_tree().get_nodes_in_group(GROUP):
		if not n.is_visible_in_tree():
			continue
		var at: Vector3 = n.use_at()
		var to := Vector2(at.x - here.x, at.z - here.z)
		var gap := to.length()
		if gap > float(n.use_reach()) or absf(at.y - here.y - 0.9) > 1.7:
			continue
		var facing := Vector2(ahead.x, ahead.z).dot(to / maxf(gap, 0.01))
		if facing < 0.35 and gap > 0.6:
			continue
		var score := gap - facing + (1.0 if n is StreetCar and n.get("locked") else 0.0)       # rather the neighbour than the car they stand by
		if score < best_score and not String(n.use_hint()).is_empty():
			best_score = score
			best = n
	return best


static func hint(player: Node3D, key: String) -> String:
	var n := nearest(player)
	return "%s  %s" % [key, n.use_hint()] if n else ""


static func use(player: Node3D) -> bool:
	var n := nearest(player)
	if n:
		n.use(player)
	return n != null
