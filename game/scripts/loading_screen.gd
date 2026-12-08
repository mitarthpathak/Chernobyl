class_name LoadingScreen
extends CanvasLayer
## What the player sees while the world is built: the game's name, a bar and
## what is being made, drawn from the first frame. Building the town, the mill
## and their detail takes many seconds of work on the main thread; between
## the steps (step()) a frame is drawn, so the window keeps answering and
## the bar moves, instead of a frozen window the system calls "not responding".
##
## Under the self-tests, and anywhere it is not shown, step() does not wait:
## the world is built in one go, as before.

## How many steps a load has (the step() calls from main.gd, town.gd, the
## mill and the world pass); the bar is the share of them done.
const STEPS := 34
## Draw a new frame after a step only when this long has passed since the last
## one (ms): the bar still moves smoothly, without a frame after every small step.
const FRAME_EVERY := 250

static var current: LoadingScreen

var _bar: ProgressBar
var _label: Label
var _done := 0
var _last_frame := 0
var _viewport: Viewport


## Put the loading screen up (not under the self-tests or headless) and wait
## until it has been drawn. Returns it, or null when there is none.
static func open(parent: Node) -> LoadingScreen:
	var args := OS.get_cmdline_user_args()
	if (GameFeel.is_test_run() or DisplayServer.get_name() == "headless" or "--no-loading-screen" in args) \
			and not "--loading-screen" in args:
		return null
	var s := LoadingScreen.new()
	s.name = "LoadingScreen"
	s.layer = 120
	s.process_mode = Node.PROCESS_MODE_ALWAYS
	parent.add_child(s)
	s._build()
	current = s
	# Behind the screen nothing runs and nothing is drawn in 3D: the town's
	# lamps, leaves and mill would otherwise wake up half built, and every
	# frame between the steps would render the whole town for nobody.
	parent.get_tree().paused = true
	s._viewport = parent.get_viewport()
	s._viewport.disable_3d = true
	await parent.get_tree().process_frame
	await parent.get_tree().process_frame
	return s


## One step of the load done: record its time (LoadTimes), move the bar and
## name what comes next, and let a frame be drawn.
static func step(what: String) -> void:
	LoadTimes.mark(what)
	var s := current
	if s == null or not is_instance_valid(s):
		return
	s._done += 1
	s.set_progress(0.05 + 0.95 * float(s._done) / STEPS, what)
	if Time.get_ticks_msec() - s._last_frame >= FRAME_EVERY:
		s._last_frame = Time.get_ticks_msec()
		await s.get_tree().process_frame


## The bar (0..1) and the line under it.
func set_progress(amount: float, what := "") -> void:
	_bar.value = clampf(amount, 0.0, 0.99) * 100.0
	if what != "":
		_label.text = what


## Fade out and go.
func close() -> void:
	if current == self:
		current = null
	if _viewport:
		_viewport.disable_3d = false
	get_tree().paused = false
	_bar.value = 100.0
	var tween := create_tween()
	tween.tween_property(get_child(0), "modulate:a", 0.0, 0.35)
	tween.tween_callback(queue_free)


func _build() -> void:
	var back := ColorRect.new()
	back.color = Color(0.035, 0.037, 0.036)
	back.set_anchors_preset(Control.PRESET_FULL_RECT)
	back.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(back)
	var serif: Font = load(FeelHud.FONT) if ResourceLoader.exists(FeelHud.FONT) else null
	var centre := CenterContainer.new()
	centre.set_anchors_preset(Control.PRESET_FULL_RECT)
	back.add_child(centre)
	var box := VBoxContainer.new()
	box.custom_minimum_size = Vector2(520, 0)
	box.add_theme_constant_override("separation", 18)
	centre.add_child(box)
	var title := Label.new()
	title.text = "CHERNOBYL"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 46)
	title.add_theme_color_override("font_color", Color(0.80, 0.77, 0.70))
	if serif:
		title.add_theme_font_override("font", serif)
	box.add_child(title)
	_bar = ProgressBar.new()
	_bar.show_percentage = false
	_bar.custom_minimum_size = Vector2(520, 6)
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color(0.72, 0.66, 0.52)
	var groove := StyleBoxFlat.new()
	groove.bg_color = Color(0.16, 0.16, 0.15)
	_bar.add_theme_stylebox_override("fill", fill)
	_bar.add_theme_stylebox_override("background", groove)
	box.add_child(_bar)
	_label = Label.new()
	_label.text = "Loading"
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.add_theme_font_size_override("font_size", 15)
	_label.add_theme_color_override("font_color", Color(0.55, 0.54, 0.50))
	box.add_child(_label)
