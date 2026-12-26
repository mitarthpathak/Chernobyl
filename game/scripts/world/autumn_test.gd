class_name AutumnTest
extends RefCounted
## `-- --world=town --autumn-selftest`: the harvest things stand on the ground
## and stay where they are, the lanterns burn by night and not by day, a shot
## breaks a pumpkin, and the walk map knows about the hay.

static func run(a: Autumn) -> void:
	var ok := true
	var say := func(good: bool, what: String) -> void:
		if not good:
			ok = false
		print("TEST autumn %s: %s" % ["PASS" if good else "FAIL", what])
	var bad := [false]
	var tell := func(good: bool, what: String) -> void:
		say.call(good, what)
		bad[0] = bad[0] or not good
	var main := a.get_tree().current_scene
	tell.call(a.missed.is_empty(), "%d things out, none without ground %s" % [a.placed, a.missed if a.missed else ""])
	# where they stand, before and after the physics has had a good look at them
	var was := {}
	for p in a.pumpkins:
		was[p] = p.global_position
		p.sleeping = false
	await a.get_tree().create_timer(3.0).timeout
	var off := {}
	for p: Pumpkin in was:
		if not is_instance_valid(p) or p.global_position.distance_to(was[p]) > 0.12:
			off[String(p.name) if is_instance_valid(p) else "gone"] = "%.1f, %.1f moved %.2f" % [was[p].x, was[p].z, p.global_position.distance_to(was[p]) if is_instance_valid(p) else 0.0]
	tell.call(off.is_empty(), "%d pumpkins stay put %s" % [a.pumpkins.size(), off if off else ""])
	var lit := func() -> int: return a.pumpkins.filter(func(p: Pumpkin) -> bool: return p.burning > 0.5).size()
	var with_candle := a.pumpkins.filter(func(p: Pumpkin) -> bool: return p.candle).size()
	main.get_node("LightingPresets").call("set_time", 13.0, false)
	await a.get_tree().create_timer(1.8).timeout
	var by_day: int = lit.call()
	main.get_node("LightingPresets").call("set_time", 22.0, false)
	await a.get_tree().create_timer(1.8).timeout
	var by_night: int = lit.call()
	tell.call(by_day == 0 and by_night == with_candle and with_candle >= 8, "%d lanterns: %d burn by day, %d by night" % [with_candle, by_day, by_night])
	var one: Pumpkin = a.pumpkins[0]
	var before := a.pumpkins.size()
	one.shot(one.global_position + Vector3(0, 0.15, 0.15), Vector3(0, 0, -1))
	await a.get_tree().create_timer(1.5).timeout
	var pieces := a._pieces.size()
	tell.call(a.pumpkins.size() == before - 1 and not is_instance_valid(one) and pieces == 6, "a shot leaves %d pieces of a pumpkin" % pieces)
	var map := WalkMap.walk_map()
	tell.call(not map.open(22.35, 2.92) and not map.open(-65.6, -36.2), "nobody walks through the hay or the straw man")
	print("TEST autumn-selftest passed: ", not bad[0])
	a.get_tree().quit(1 if bad[0] else 0)
