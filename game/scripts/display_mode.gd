class_name DisplayMode
extends RefCounted
## How the game window is shown, kept in the settings file ([graphics] display):
##
##   windowed     a 1600x900 window, centred (smaller if the screen is): the default
##   fullscreen   borderless, the whole screen at its own resolution
##                (switches instantly, alt-tab friendly)
##   exclusive    true exclusive fullscreen: the game owns the screen
##
## F11 or Alt+Enter swaps windowed and fullscreen (main.gd); Esc > Settings >
## Display picks any of the three (feel_menu.gd). Runs with nobody at the
## keyboard (self-tests, screenshots) are never touched: they keep the window
## their command line asked for, and never write the setting.

const MODES := ["windowed", "fullscreen", "exclusive"]
const LABELS := {"windowed": "Windowed", "fullscreen": "Fullscreen", "exclusive": "Exclusive"}
const DEFAULT := "windowed"
const WINDOW_SIZE := Vector2i(1600, 900)
const SECTION := "graphics"
const KEY := "display"

## The mode the window is in now.
static func current() -> String:
	match DisplayServer.window_get_mode():
		DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN:
			return "exclusive"
		DisplayServer.WINDOW_MODE_FULLSCREEN:
			return "fullscreen"
	return "windowed"


## True when nobody is at the keyboard (self-tests and screenshots: they size
## their window with --resolution, which Godot does not pass on to scripts).
static func left_alone() -> bool:
	if DisplayServer.get_name() == "headless":
		return true
	for a in OS.get_cmdline_user_args():
		if a in GameFeel.TEST_ARGS and a != "--no-title":
			return true
	return false


## At start: the mode the player chose last time (a window the first time).
static func apply_saved() -> void:
	if left_alone():
		return
	var config := ConfigFile.new()
	var mode := DEFAULT
	if config.load(BuildFlavor.settings_file()) == OK:
		mode = str(config.get_value(SECTION, KEY, DEFAULT))
	apply(mode if mode in MODES else DEFAULT)


## Show the window this way, and remember it.
static func set_mode(mode: String) -> void:
	if not mode in MODES or DisplayServer.get_name() == "headless":
		return
	apply(mode)
	if not left_alone():
		var config := ConfigFile.new()
		config.load(BuildFlavor.settings_file())      # keep the other sections
		config.set_value(SECTION, KEY, mode)
		config.save(BuildFlavor.settings_file())


## F11 / Alt+Enter: windowed goes fullscreen; either fullscreen goes back to a window.
static func toggle() -> String:
	var mode := "fullscreen" if current() == "windowed" else "windowed"
	set_mode(mode)
	return mode


static func apply(mode: String) -> void:
	match mode:
		"exclusive":
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN)
		"fullscreen":
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
		_:
			var leaving_fullscreen := current() != "windowed"
			if leaving_fullscreen:
				DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
			var usable := DisplayServer.screen_get_usable_rect(DisplayServer.window_get_current_screen())
			if not usable.has_area():
				return
			var wanted := WINDOW_SIZE if leaving_fullscreen else DisplayServer.window_get_size()
			var limit := (usable.size - Vector2i(40, 80)).max(Vector2i.ONE)
			var size := wanted.min(limit)
			if leaving_fullscreen or size != wanted:
				DisplayServer.window_set_size(size)
				DisplayServer.window_set_position(usable.position + (usable.size - size) / 2)


## F11 / Alt+Enter, wherever the player is: in the game, on the title or over
## the paused game (it runs while paused), and before the menus see the key, so
## Alt+Enter does not also press the focused button. main.gd adds one.
class Keys extends Node:
	func _init() -> void:
		name = "FullscreenKeys"
		process_mode = Node.PROCESS_MODE_ALWAYS

	func _input(event: InputEvent) -> void:
		if event.is_action_pressed("toggle_fullscreen", false, true):
			DisplayMode.toggle()
			get_viewport().set_input_as_handled()
