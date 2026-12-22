class_name HomeInspection
extends CanvasLayer
## A separate camera and soft lighting for a held object. Pause on the
## current frame, share the item's mesh and materials, put it back on exit.
## There is no item inventory and the world transform never changes.

const MOUSE_HELP := "Drag to turn      ·      Wheel to zoom      ·      E or Esc to put back"
const PAD_HELP := "Right stick to turn      ·      Bumpers to zoom      ·      X or B to put back"
const AMBER := Color("e5bd84")

var source: MeshInstance3D
var pivot := Node3D.new()
var camera := Camera3D.new()
var preview := SubViewport.new()
var instructions: Label
var _distance := 1.0
var _dragging := false
var _active := false
var _frozen := false


static func open(parent: Node, item: MeshInstance3D, caption: String) -> void:
	if parent.get_tree().paused or not item.is_visible_in_tree():
		return
	var screen := HomeInspection.new()
	screen.name = "Inspect"
	screen.source = item
	screen.layer = 11
	screen.process_mode = Node.PROCESS_MODE_ALWAYS
	# Last child so input reaches this view before the pause menu and weapon.
	parent.add_child(screen)
	screen._build(caption, parent.quality)
	screen._active = true
	screen.get_tree().paused = true
	item.hide()


func put_back() -> void:
	if not _active:
		return
	_active = false
	if is_instance_valid(source):
		source.show()
	_resume_3d()
	get_tree().paused = false
	hide()
	queue_free()


func _exit_tree() -> void:
	_resume_3d()
	if _active:
		get_tree().paused = false
		if is_instance_valid(source):
			source.show()


func _resume_3d() -> void:
	if _frozen:
		get_viewport().disable_3d = false
		_frozen = false


## Pausing physics keeps the world still but the renderer would otherwise
## redraw all the streets and shadow maps behind every turn of a mug.
func _hold_frame() -> void:
	var display := get_viewport()
	if display.disable_3d or DisplayServer.get_name() == "headless":
		return
	var frame := display.get_texture().get_image()
	if not frame or frame.is_empty():
		return
	while frame.get_width() > 320:
		frame.shrink_x2()
	var background := TextureRect.new()
	background.texture = ImageTexture.create_from_image(frame)
	background.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	background.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(background)
	display.disable_3d = true
	_frozen = true


func _build(caption: String, quality: String) -> void:
	_hold_frame()
	var shade := ColorRect.new()
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://scripts/feel/blur.gdshader")
	mat.set_shader_parameter("darken", 0.27)
	mat.set_shader_parameter("lod", 3.9)
	shade.material = mat
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	var panel := SubViewportContainer.new()
	panel.stretch = true
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(panel)
	preview.world_3d = World3D.new()
	preview.transparent_bg = true
	preview.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	preview.msaa_3d = Viewport.MSAA_4X if quality in ["high", "ultra"] else Viewport.MSAA_2X
	panel.add_child(preview)
	preview.add_child(camera)
	preview.add_child(pivot)
	camera.make_current()
	camera.near = 0.004
	camera.far = 6.0
	camera.fov = 30.0
	var mesh_copy := MeshInstance3D.new()
	mesh_copy.mesh = source.mesh
	for index in source.mesh.get_surface_count():
		mesh_copy.set_surface_override_material(index, source.get_active_material(index))
	var bounds := source.get_aabb()
	_distance = bounds.get_longest_axis_size() * 2.89
	camera.position.z = _distance
	_light_stand()
	mesh_copy.position = -bounds.get_center()
	pivot.add_child(mesh_copy)
	pivot.rotation = Vector3(0.217, -0.38, -0.034)
	pivot.position.y = 0.014 * _distance
	_caption(caption)


func _light_stand() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("c8d6e2")
	env.ambient_light_energy = 0.37
	# With no surrounding world the brass, knobs and lens otherwise reflect
	# black in the close-up. Keep the horizon out of the transparent background.
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color("c1d5dc")
	sky_mat.sky_horizon_color = Color("e9e6d8")
	sky_mat.ground_horizon_color = Color("977f64")
	sky_mat.ground_bottom_color = Color("3b3c3e")
	env.sky = Sky.new()
	env.sky.sky_material = sky_mat
	env.sky.radiance_size = Sky.RADIANCE_SIZE_64
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	camera.environment = env
	_light(Vector3(-1, 1, 1.1), Color("ffe6b9"), 1.36, true)
	_light(Vector3(0.8, 0.4, -0.7), Color("d3e3f4"), 1.52, false)
	_light(Vector3(0.6, -0.3, 1), Color("f8dfc2"), 0.27, false)


func _light(pos: Vector3, tint: Color, energy: float, shadow: bool) -> void:
	var light := DirectionalLight3D.new()
	preview.add_child(light)
	light.look_at_from_position(pos, Vector3.ZERO)
	light.light_color = tint
	light.light_energy = energy
	light.shadow_enabled = shadow
	light.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	light.directional_shadow_max_distance = _distance * 2.4
	light.shadow_bias = 0.025
	light.shadow_normal_bias = 0.8
	light.light_angular_distance = 1.55


func _caption(text: String) -> void:
	var title := _line(text.left(1).to_upper() + text.substr(1), 36, 0.083, Color("f4eddc"))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	title.offset_left = 66
	title.add_theme_font_override("font", preload(FeelHud.FONT))
	var rule := ColorRect.new()
	rule.color = AMBER
	rule.anchor_top = 0.129
	rule.anchor_bottom = 0.129
	rule.offset_left = 67
	rule.offset_right = 139
	rule.offset_bottom = 2
	add_child(rule)
	var shade := TextureRect.new()
	var fade := GradientTexture2D.new()
	fade.fill_to = Vector2.DOWN
	fade.gradient = Gradient.new()
	fade.gradient.colors = PackedColorArray([Color(0, 0, 0, 0), Color(0.03, 0.03, 0.02, 0.91)])
	shade.texture = fade
	shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.anchor_top = 0.833
	add_child(shade)
	var help := PAD_HELP if get_parent().gamepad_hints else MOUSE_HELP
	instructions = _line(help, 21, 0.935, Color("e9dfc9"))


func _line(text: String, size: int, y: float, tint: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", tint)
	label.add_theme_color_override("font_shadow_color", Color.BLACK)
	label.anchor_right = 1.0
	label.anchor_top = y
	label.anchor_bottom = y
	label.offset_top = -size
	label.offset_bottom = size
	add_child(label)
	return label


func _input(event: InputEvent) -> void:
	if not _active or event.is_action("toggle_fullscreen"):
		return
	get_viewport().set_input_as_handled()
	get_parent().track_prompt_input(event)
	instructions.text = PAD_HELP if get_parent().gamepad_hints else MOUSE_HELP
	if event is InputEventJoypadButton:
		if event.pressed:
			match event.button_index:
				JOY_BUTTON_LEFT_SHOULDER:
					_zoom(1.12)
				JOY_BUTTON_RIGHT_SHOULDER:
					_zoom(0.89)
				JOY_BUTTON_B:
					put_back()
	elif event is InputEventMouseButton:
		match event.button_index:
			MOUSE_BUTTON_LEFT:
				_dragging = event.pressed
			MOUSE_BUTTON_WHEEL_UP:
				if event.pressed:
					_zoom(0.91)
			MOUSE_BUTTON_WHEEL_DOWN:
				if event.pressed:
					_zoom(1.1)
	elif event is InputEventMouseMotion and _dragging:
		_turn(event.relative * 0.009)
	elif event is InputEventKey and event.pressed:
		match event.keycode:
			KEY_EQUAL, KEY_PLUS, KEY_KP_ADD:
				_zoom(0.91)
			KEY_MINUS, KEY_KP_SUBTRACT:
				_zoom(1.1)
	if (
		event.is_action_pressed("interact")
		or event.is_action_pressed("ui_cancel")
		or (InputMap.has_action("pause") and event.is_action_pressed("pause"))
	):
		put_back()


func _process(delta: float) -> void:
	if not _active:
		return
	if not is_instance_valid(source) or not source.is_inside_tree():
		put_back()
		return
	var turn := Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")
	for id in Input.get_connected_joypads():
		var stick := Vector2(
			Input.get_joy_axis(id, JOY_AXIS_RIGHT_X), Input.get_joy_axis(id, JOY_AXIS_RIGHT_Y)
		)
		if stick.length() > 0.21:
			instructions.text = PAD_HELP
			turn = stick
	if not turn.is_zero_approx():
		_turn(turn * delta * 2.6)


func _turn(step: Vector2) -> void:
	pivot.rotate(Vector3.UP, step.x)
	pivot.rotate(Vector3.RIGHT, step.y)
	pivot.orthonormalize()


func _zoom(by: float) -> void:
	camera.position.z = clampf(camera.position.z * by, _distance * 0.48, _distance * 1.48)
