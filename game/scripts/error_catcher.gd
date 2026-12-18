class_name ErrorCatcher
extends Logger
## Counts the engine and script errors raised while a test runs, so a test
## can fail on an error that would otherwise only scroll past in the log.
## Warnings are not counted.

var errors: Array[String] = []
var _lock := Mutex.new()


func _log_error(function: String, file: String, line: int, code: String, rationale: String,
		_editor_notify: bool, error_type: int, _script_backtraces: Array[ScriptBacktrace]) -> void:
	if error_type == ERROR_TYPE_WARNING:
		return
	_lock.lock()
	errors.append("%s (%s:%d in %s)" % [rationale if rationale != "" else code, file.get_file(), line, function])
	_lock.unlock()


func _log_message(_message: String, _error: bool) -> void:
	pass


func taken() -> Array[String]:
	_lock.lock()
	var out := errors.duplicate()
	_lock.unlock()
	return out


## Ends a self-test without leaving a sound behind. A sound still playing, or
## started on the last frame (a prop's knock, a footstep, a door), when the tree
## quits keeps its playback in the audio server, and the engine ends with
## "N resources still in use at exit". So: pause the tree (physics stops, so no
## more knocks; GameFeel stops restarting its ambience), stop every player and
## timer, give the audio thread a moment to let the playbacks go, then quit.
## The mill's _quit_quietly (mill_interior.gd) stops its one-shots, then calls this.
static func quit_quietly(tree: SceneTree) -> void:
	tree.paused = true
	for n in tree.root.find_children("*", "", true, false):
		if n is AudioStreamPlayer or n is AudioStreamPlayer3D:
			n.stop()
		elif n is Timer:
			(n as Timer).stop()
	# At --fixed-fps the simulation can run through a timer before a
	# single real mixer cycle. Allow the device to release its last buffers.
	var until := Time.get_ticks_msec() + 250
	await tree.create_timer(0.25, true, false, true).timeout
	while Time.get_ticks_msec() < until:
		OS.delay_msec(4)
		await tree.process_frame
	for i in 3:
		await tree.process_frame
	tree.quit()
