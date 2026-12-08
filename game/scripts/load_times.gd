class_name LoadTimes
extends RefCounted
## Where the time goes while the game loads. `-- --load-times` prints each
## step as it finishes ("LOAD <ms> <step>") and the total at the end.

static var _last := -1
static var _on := -1


static func mark(step: String) -> void:
	if _on == -1:
		_on = 1 if "--load-times" in OS.get_cmdline_user_args() else 0
	var now := Time.get_ticks_msec()
	if _last < 0:
		_last = now
	if _on == 1:
		print("LOAD %6d ms  %5d  %s" % [now, now - _last, step])
	_last = now
