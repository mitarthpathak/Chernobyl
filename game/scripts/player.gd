extends CharacterBody3D
## Third-person test player: a capsule, with the camera on a spring arm so it
## pulls in instead of clipping through walls in the narrow hallway.
##
## If the Mixamo character files are in res://assets/character/ the capsule is
## replaced by the animated human holding the rifle (scripts/character.gd):
## hold the right mouse button to aim, click the left to fire, G to sling the
## rifle on the back (no aiming or firing) and G again to take it back up.
## Without those files nothing changes.
##
## V switches between this over-the-shoulder camera and first person: the
## camera at the character's eyes (its head hidden), the body always facing
## where the camera looks, the spine following the camera up and down, a dot
## in the middle of the screen, and a closer view while aiming.

const WALK_SPEED := CharacterRig.WALK_SPEED      # matched to the character's walk and run clips
const RUN_SPEED := CharacterRig.RUN_SPEED
const JUMP_VELOCITY := CharacterRig.JUMP_SPEED    # about 0.6 m up and 0.7 s in the air
## Steps, kerbs, a porch's tread, a pallet: anything up to this high is walked
## up without a jump, and walked down without leaving the ground.
const STEP_HEIGHT := 0.4
## Space facing a ledge up to this high above the feet (a wall, a crate stack,
## a loading dock) climbs onto it; in the air after a jump, a ledge up to
## MANTLE_REACH above the feet is caught and climbed.
const MANTLE_HEIGHT := 1.65
const MANTLE_REACH := 1.15
const RADIUS := 0.28
const MOUSE_SENSITIVITY := 0.0025
const ACCELERATION := 7.0        # m/s²: walk in a quarter second, sprint in about 0.7 s
const BRAKING := 10.0
const ARM_LENGTH := 1.9
const ARM_LENGTH_AIMING := 1.15
const SHOULDER := Vector3(0.32, 0.0, 0.0)          # the third-person camera, over the right shoulder
const ROOM_SHOULDER := Vector3(0.56, 0.153, 0.0)
const ROOM_ARM := 0.709
const PIVOT_HEIGHT := 1.5
const FOV_THIRD := 72.0
const FOV_FIRST := 75.0
const FOV_FIRST_AIMING := 58.0
const EYE_HEIGHT := 1.62                           # first person without the character (the capsule)
const EYE_SMOOTHING := 14.0                        # the first-person camera follows the eyes, less their bob
## First person with the rifle: the camera rides with the sight, so the
## weapon sits steady in the view. Aiming, the eye is on the line of sight
## this far behind the reticle dot; at the ready it is further back, above
## and to the left, which puts the rifle low on the right of the screen.
const EYE_RELIEF := 0.085
const READY_BACK := 0.20
const READY_UP := 0.075
const READY_LEFT := 0.075

var gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")
var in_small_room := false

var _pivot: Node3D
var _arm: SpringArm3D
var _body_mesh: MeshInstance3D
var camera: Camera3D
var flashlight: SpotLight3D
var rig: CharacterRig            # null while the player is a capsule
var force_aim := false           # tools and tests: aim as if the right mouse button were held
var first_person := false        # V: the camera at the eyes instead of over the shoulder
## A menu has the mouse and keyboard (the World menu, F4): the player stands
## still, the camera does not turn, and clicks stay with the menu.
var input_locked := false
var _room_view := 0.0

var _eye := Vector3(0.0, EYE_HEIGHT, 0.0)   # first-person camera, relative to the player (world axes)
var _crosshair: Control
var _ads := 0.0                  # first person: 0 at the ready, 1 looking through the sight
var can_sprint := true          # false while out of breath (scripts/feel/game_feel.gd)


func _ready() -> void:
	floor_max_angle = deg_to_rad(46.0)      # the stair ramp is 31 degrees
	floor_snap_length = STEP_HEIGHT         # stay on the ramp, and on the ground down a step
	collision_layer = 2
	# Do not inherit the velocity of a rolling tyre or a kicked plank when stepping off.
	platform_floor_layers = 1
	collision_mask = 1 | 4              # the world, and loose physics props (scripts/world/physics_props.gd)

	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = RADIUS
	capsule.height = 1.75
	shape.shape = capsule
	shape.position.y = 0.875
	add_child(shape)

	_body_mesh = MeshInstance3D.new()
	var mesh := CapsuleMesh.new()
	mesh.radius = 0.28
	mesh.height = 1.75
	_body_mesh.mesh = mesh
	_body_mesh.position.y = 0.875
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.22, 0.25, 0.24)
	mat.roughness = 0.8
	_body_mesh.material_override = mat
	add_child(_body_mesh)

	rig = CharacterRig.create()
	if rig:
		add_child(rig)
		_body_mesh.visible = false
	_own_layer(self)

	_pivot = Node3D.new()
	_pivot.position = Vector3(0.0, 1.5, 0.0)
	# The body moves in physics steps and is drawn in between them (physics
	# interpolation, project.godot), so walking looks even at any frame rate.
	# The mouse turns the camera between steps: that must show at once, not be
	# smoothed over a step, so the pivot (and the arm and camera on it) are
	# not interpolated themselves; they ride on the body's drawn position.
	_pivot.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_pivot)

	_arm = SpringArm3D.new()
	_arm.spring_length = ARM_LENGTH
	_arm.margin = 0.12
	_arm.collision_mask = 1
	_arm.position = SHOULDER
	var probe := SphereShape3D.new()
	probe.radius = 0.14
	_arm.shape = probe
	_arm.add_excluded_object(get_rid())
	_pivot.add_child(_arm)

	camera = Camera3D.new()
	camera.fov = FOV_THIRD
	camera.near = 0.05
	_arm.add_child(camera)
	camera.make_current()

	# Flashlight: off at the start; F switches it (_unhandled_input).
	flashlight = SpotLight3D.new()
	flashlight.name = "Flashlight"
	flashlight.light_color = Color(1.0, 0.96, 0.88)
	flashlight.light_energy = 6.0
	flashlight.spot_range = 18.0
	flashlight.spot_angle = 24.0
	flashlight.spot_angle_attenuation = 0.7
	flashlight.shadow_enabled = true
	flashlight.light_volumetric_fog_energy = 1.5
	flashlight.light_cull_mask = ~PLAYER_LAYER & 0xFFFFF     # not the player's own body or rifle (_own_layer)
	flashlight.visible = false
	camera.add_child(flashlight)

	# First person: a small dot in the middle of the screen.
	var layer := CanvasLayer.new()
	add_child(layer)
	_crosshair = Control.new()
	_crosshair.set_anchors_preset(Control.PRESET_CENTER)
	_crosshair.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(_crosshair)
	for ring in [[6.0, Color(0, 0, 0, 0.5)], [4.0, Color(0.95, 0.95, 0.9, 0.9)]]:
		var dot := ColorRect.new()
		dot.size = Vector2(ring[0], ring[0])
		dot.position = -dot.size / 2.0
		dot.color = ring[1]
		dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_crosshair.add_child(dot)
	_crosshair.visible = false


## The render layer the player's own body, rifle and stand-in capsule are on,
## and only that one: the flashlight leaves it out (light_cull_mask), so the
## body neither catches the beam nor throws its shadow down it. Every other
## light, camera and probe still sees all layers.
const PLAYER_LAYER := HouseLights.ACTOR_LAYER

func _own_layer(node: Node) -> void:
	for n in node.find_children("*", "GeometryInstance3D", true, false):
		(n as GeometryInstance3D).layers = PLAYER_LAYER


## Over the shoulder the camera rides behind and above the head, and a lamp
## there lit the player from above and threw their shadow down the beam. So the
## lamp is held at the chest, a little ahead of the body, and points at what
## the camera looks at. In first person it is at the eyes, with the camera.
const LAMP_CHEST := 1.38          # metres above the feet
const LAMP_AHEAD := 0.32          # in front of the body
const LAMP_RIGHT := 0.12          # towards the camera's side
const LAMP_REACH := 40.0          # how far the camera's aim is looked for

func _process(_delta: float) -> void:
	if flashlight == null or not flashlight.visible:
		return
	if first_person:
		if flashlight.top_level:
			flashlight.top_level = false
			flashlight.transform = Transform3D.IDENTITY
		return
	flashlight.top_level = true
	var view := camera.global_transform
	var ahead := -view.basis.z
	var flat := Vector3(ahead.x, 0.0, ahead.z)
	flat = flat.normalized() if flat.length() > 0.01 else _facing()
	var right := flat.cross(Vector3.UP)
	var lamp := global_position + Vector3(0.0, LAMP_CHEST, 0.0) + flat * LAMP_AHEAD + right * LAMP_RIGHT
	var target := view.origin + ahead * LAMP_REACH
	var query := PhysicsRayQueryParameters3D.create(view.origin, target, 1)
	query.exclude = [get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if not hit.is_empty():
		target = hit["position"]
	if lamp.distance_to(target) < 0.8:
		target = lamp + ahead * 2.0
	flashlight.global_transform = Transform3D(Basis.looking_at(target - lamp, Vector3.UP), lamp)


## First person (true) or over the shoulder (false).
func set_first_person(on: bool) -> void:
	first_person = on
	if rig:
		rig.first_person = on
		# In first person the body turns with the view at once, like the camera
		# (see _ready), or the rifle would sway against the view while turning.
		rig.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF if on \
			else Node.PHYSICS_INTERPOLATION_MODE_INHERIT
	else:
		_body_mesh.visible = not on
	_arm.position = Vector3.ZERO if on else SHOULDER
	_arm.spring_length = 0.0 if on else ARM_LENGTH
	camera.near = 0.03 if on else 0.05
	camera.fov = FOV_FIRST if on else FOV_THIRD
	if on:
		_eye = _eye_target()
		_pivot.global_position = global_position + _eye
	else:
		_pivot.position = Vector3(0.0, PIVOT_HEIGHT, 0.0)
	_crosshair.visible = on


## Where the first-person camera wants to be, relative to the player: with
## the rifle, from its sight (see READY_*); without one, at the eyes.
func _eye_target() -> Vector3:
	if rig == null:
		return Vector3(0.0, EYE_HEIGHT, 0.0)
	if rig.rifle == null or not rig.equipped:
		return rig.eye_position() - global_position
	var view := camera.global_transform.basis.orthonormalized()
	var at_ready: Vector3 = view * Vector3(-READY_LEFT, READY_UP, READY_BACK)
	var aimed: Vector3 = view * Vector3(0.0, 0.0, EYE_RELIEF)
	return rig.reticle_position() + at_ready.lerp(aimed, _ads) - global_position


## G: sling the rifle on the back, or take it back up. Returns whether it is
## now in the hands.
func toggle_weapon() -> bool:
	if rig == null or rig.rifle == null:
		return false
	rig.set_equipped(not rig.equipped)
	return rig.equipped


## The rifle is up and can fire: in the hands, not slung or on its way.
func weapon_ready() -> bool:
	return rig != null and rig.is_armed()


## Turn the player to `yaw`, with the camera behind it and the body facing the
## same way. Movement follows the camera (pivot) as well as the body, so a
## script that wants "W walks towards yaw" must reset both: the self-tests
## and the screenshot tools call this instead of setting rotation.y.
func face(yaw: float) -> void:
	rotation.y = yaw
	_pivot.rotation = Vector3.ZERO
	if rig:
		rig.rotation.y = 0.0
		rig.aim_yaw = 0.0


## Orbit the camera by `yaw` around the player, as the mouse does. Tools use it.
func turn_camera(yaw: float) -> void:
	_pivot.rotation.y += yaw


## The spring arm keeps the camera off the walls along its own length, but it
## starts over the right shoulder: with that shoulder against a wall the arm
## began on the far side of it, and the camera showed the next room or the
## outside. A sphere is swept from the head to the shoulder first, and the
## shoulder offset shortened to where it stops.
func _safe_shoulder() -> Vector3:
	if _shoulder_probe == null:
		_shoulder_probe = SphereShape3D.new()
		_shoulder_probe.radius = 0.2
	var from := _pivot.global_position
	var offset := SHOULDER.lerp(ROOM_SHOULDER, _room_view)
	var to := _pivot.global_transform * offset
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = _shoulder_probe
	q.transform = Transform3D(Basis(), from)
	q.motion = to - from
	q.collision_mask = 1
	q.exclude = [get_rid()]
	var safe := get_world_3d().direct_space_state.cast_motion(q)
	return offset * (safe[0] if safe.size() > 0 else 1.0)


var _shoulder_probe: SphereShape3D


## Point the camera at `yaw` round the player (relative to the body) and
## `pitch` up or down, as the mouse would leave it. Tools use it.
func look_at_angles(yaw: float, pitch: float) -> void:
	_pivot.rotation = Vector3(clampf(pitch, -1.2, 0.9), yaw, 0.0)


## Where the camera looks, as a world yaw (0 is -Z).
func view_yaw() -> float:
	return rotation.y + _pivot.rotation.y


## Where the body faces, as a world yaw: the rig's if there is one.
func body_yaw() -> float:
	return rotation.y + (rig.rotation.y if rig else 0.0)


const AIR_CONTROL := 0.15
## Part of the player's speed handed to a loose prop walked or run into.
const PUSH_SHARE := 0.35


## Walking into a loose prop (a RigidBody3D) shoves it the way the player
## goes: a can skitters off, a drum rocks and slides a little. The shove is a
## share of the player's speed, so light things fly and heavy ones barely move.
func _push_props(moving: Vector3) -> void:
	var speed := Vector2(moving.x, moving.z).length()
	if speed < 0.2:
		return
	for i in get_slide_collision_count():
		var hit := get_slide_collision(i)
		var body := hit.get_collider() as RigidBody3D
		if body == null or body.has_meta("light"):
			continue
		var dir := -hit.get_normal()
		dir.y = maxf(dir.y, 0.0) * 0.3
		var share := PUSH_SHARE * clampf(30.0 / maxf(body.mass, 1.0), 0.15, 1.0)
		body.apply_impulse(dir.normalized() * speed * share * body.mass, hit.get_position() - body.global_position)


## Light props (cans, bottles, buckets, boxes) are not collided with at all
## (physics_props.gd): whatever the player's legs reach is kicked along ahead
## of them, a little faster than they go, so it skitters off instead of
## being climbed or trodden into the ground.
func _kick_light_props(moving: Vector3) -> void:
	var flat := Vector3(moving.x, 0.0, moving.z)
	var speed := flat.length()
	if speed < 0.2:
		return
	if _kick_shape == null:
		_kick_shape = CapsuleShape3D.new()
		_kick_shape.radius = 0.34
		_kick_shape.height = 1.0
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = _kick_shape
	q.transform = Transform3D(Basis(), global_position + Vector3(0, 0.5, 0))
	q.collision_mask = 4
	for hit in get_world_3d().direct_space_state.intersect_shape(q, 8):
		var body := hit["collider"] as RigidBody3D
		if body == null or not body.has_meta("light"):
			continue
		var away := body.global_position - global_position
		away.y = 0.0
		var dir := (flat.normalized() + away.normalized() * 0.6).normalized()
		var want := speed * 1.25
		var along := body.linear_velocity.dot(dir)
		if along < want:
			body.apply_central_impulse((dir * (want - along) + Vector3.UP * 0.4) * body.mass)


var _kick_shape: CapsuleShape3D


## Below this the player has dropped through a gap in the collision: the
## lowest ground anywhere (the mill yard) is at -3.2.
const FALL_LIMIT := -25.0
var _safe_spot := Vector3.INF     # the last place the player stood on the floor
var falls := 0                 # times _catch_fall has put the player back (the self-tests check it)
var _safe_timer := 0.0


## Remember where the player last stood, and put them back there if they ever
## fall out of the world, instead of falling for ever under the town.
func _catch_fall(delta: float) -> void:
	_safe_timer -= delta
	if is_on_floor() and _safe_timer <= 0.0:
		_safe_timer = 0.5
		_safe_spot = global_position
	if global_position.y < FALL_LIMIT and _safe_spot != Vector3.INF:
		global_position = _safe_spot + Vector3(0.0, 0.1, 0.0)
		velocity = Vector3.ZERO
		reset_physics_interpolation()
		falls += 1
		push_warning("Player fell out of the world; put back at %s" % _safe_spot)


## Falling but not getting any lower: the capsule is wedged between two
## things (a gap narrower than it, between a radiator's end and a carton,
## say) and would hang there for ever while its fall speed grew. After a
## few such frames it is stepped out sideways where there is room, and
## its fall speed is reset so it does not slam down when it comes free.
func _unwedge(y_before: float) -> void:
	if is_on_floor() or velocity.y > -1.0 or global_position.y < y_before - 0.004:
		_wedged = 0
		return
	_wedged += 1
	if _wedged < 6:
		return
	var out := Vector3.ZERO
	for i in get_slide_collision_count():
		var n := get_slide_collision(i).get_normal()
		out += Vector3(n.x, 0.0, n.z)
	# the way out: the first of eight directions, nearest the push of what
	# holds it first, that has room for a short step
	var dirs: Array[Vector3] = []
	for k in 8:
		dirs.append(Vector3(sin(k * TAU / 8.0), 0.0, cos(k * TAU / 8.0)))
	if out.length() > 0.01:
		var o := out.normalized()
		dirs.sort_custom(func(a: Vector3, b: Vector3) -> bool: return a.dot(o) > b.dot(o))
	var lifted := global_transform.translated(Vector3.UP * 0.12)    # off the edges it rests on
	for d in dirs:
		if not test_move(lifted, d * 0.3):
			global_position += Vector3.UP * 0.12 + d * 0.3
			reset_physics_interpolation()
			break
	velocity.y = -1.0
	_wedged = 0


var _wedged := 0


## How far the spring arm let the camera out, against the length it wants.
func arm_lengths() -> Vector2:
	return Vector2(_arm.get_hit_length(), _arm.spring_length)


func _unhandled_input(event: InputEvent) -> void:
	if input_locked:
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		# The camera orbits on its own; the body only turns when it moves or aims
		# (scripts/character.gd), as in a third-person action game.
		_pivot.rotation.y -= event.relative.x * MOUSE_SENSITIVITY
		_pivot.rotation.x = clampf(_pivot.rotation.x - event.relative.y * MOUSE_SENSITIVITY, -1.2, 0.9)
	elif event is InputEventMouseButton and event.pressed:
		# Only a real click takes the mouse back: the wheel is a "button" too,
		# and scrolling over a freed pointer used to capture it again.
		if event.button_index != MOUSE_BUTTON_LEFT and event.button_index != MOUSE_BUTTON_RIGHT:
			return
		if rig and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and event.button_index == MOUSE_BUTTON_LEFT \
				and weapon_ready():
			rig.fire()
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif event.is_action_pressed("toggle_view"):
		set_first_person(not first_person)
	elif event.is_action_pressed("toggle_weapon") and not event.is_echo():
		toggle_weapon()
	elif event.is_action_pressed("flashlight"):
		flashlight.visible = not flashlight.visible
	elif event.is_action_pressed("ui_cancel"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _physics_process(delta: float) -> void:
	if _climb_time >= 0.0:
		_climbing(delta)
		_after_move(delta, true)
		return
	var grounded := is_on_floor()
	var input := Vector2.ZERO if input_locked else Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var view := Basis(Vector3.UP, view_yaw())
	var direction := (view * Vector3(input.x, 0.0, input.y)).normalized()
	if not grounded:
		velocity.y -= gravity * delta
	elif Input.is_action_just_pressed("jump") and not input_locked:
		# facing a ledge in reach: climb it; otherwise jump
		if not _try_climb(direction if direction != Vector3.ZERO else _facing(), MANTLE_HEIGHT):
			velocity.y = JUMP_VELOCITY
			if rig:
				rig.jump()

	# Movement is relative to where the camera looks: W+A goes forward and to
	# the left of the view, diagonally, whatever way the body is facing.
	var speed := RUN_SPEED if Input.is_action_pressed("run") and can_sprint else WALK_SPEED
	var target := direction * speed
	# On the ground the feet grip; in the air there is next to no control, so a
	# jump carries the speed it was made with (it used to steer like on the ground).
	# The body has weight: it gets up to speed over a few steps (a sprint
	# takes most of a second) and stops in a step or two, as in RDR2 or GTA V.
	var flat := Vector3(velocity.x, 0.0, velocity.z)
	var speeding_up := target.length() > flat.length() and (flat.length() < 0.2 or target.dot(flat) > 0.0)
	var accel := (ACCELERATION if speeding_up else BRAKING) if is_on_floor() else ACCELERATION * AIR_CONTROL
	flat = flat.move_toward(target, accel * delta)
	velocity.x = flat.x
	velocity.z = flat.z
	var before := velocity
	var y_before := global_position.y
	move_and_slide()
	_push_props(before)
	_kick_light_props(before)
	if grounded:
		_step_up(before, direction, delta)
	elif direction != Vector3.ZERO and velocity.y < 1.5:
		# in the air, pushing into a ledge that the hands reach: catch it
		_catch_ledge(direction)
	_smooth_steps(grounded, y_before)
	_unwedge(y_before)
	_catch_fall(delta)
	_after_move(delta, false)


## The rig, the camera and the steps' smoothing, after the body has moved.
func _after_move(delta: float, climbing: bool) -> void:
	_step_offset = _step_offset.lerp(Vector3.ZERO, clampf(delta * STEP_SMOOTHING, 0.0, 1.0))
	var offset := global_transform.basis.inverse() * _step_offset
	var aiming := force_aim or (Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT) and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED)
	# As in GTA V: the rifle rides slung on the back until the player aims,
	# which takes it off the back and up; G slings it again.
	if aiming and rig and rig.rifle and not rig.equipped and not input_locked:
		rig.set_equipped(true)
	if rig:
		rig.aiming = aiming
		rig.close_quarters = in_small_room
		rig.aim_yaw = _pivot.rotation.y
		rig.look_pitch = _pivot.rotation.x
		rig.position = offset
		if climbing:
			rig.update(_climb_velocity(), false, delta)
		else:
			rig.update(velocity, is_on_floor(), delta)
	else:
		_body_mesh.position = Vector3(0.0, 0.875, 0.0) + offset
	if first_person:
		# Follow the eyes: their sway with each step is smoothed out, the
		# player's own movement is not (the offset is relative to the player).
		_ads = move_toward(_ads, 1.0 if aiming else 0.0, delta * 5.0)
		var eye := _eye_target() + (Vector3.ZERO if rig else _step_offset)
		_eye = _eye.lerp(eye, clampf(delta * EYE_SMOOTHING, 0.0, 1.0))
		_pivot.global_position = global_position + _eye
		camera.fov = move_toward(camera.fov, FOV_FIRST_AIMING if aiming else FOV_FIRST, delta * 90.0)
		_crosshair.visible = not aiming
	elif rig:
		# A short arm keeps the player's back clear of door switches and
		# shelf items. Ease at the threshold, so looking around the room
		# never starts a zoom when the focus moves between objects.
		var close := in_small_room and not rig.aiming
		_room_view = move_toward(_room_view, 1.0 if close else 0.0, delta * 2.8)
		var length := ARM_LENGTH_AIMING if rig.aiming else lerpf(ARM_LENGTH, ROOM_ARM, _room_view)
		_arm.spring_length = move_toward(_arm.spring_length, length, delta * 4.0)
	if not first_person:
		# the camera rides up a step with the body's drawn place, not the capsule's jump
		_pivot.position = Vector3(0.0, PIVOT_HEIGHT, 0.0) + offset
		_arm.position = _safe_shoulder()


# --- Steps and ledges ----------------------------------------------------------

## How fast the drawn body and the camera catch up with the capsule after a
## step (1/s): the capsule goes up or down a step in one physics frame, the
## body and camera over about a fifth of a second.
const STEP_SMOOTHING := 14.0
## The drawn body's lag behind the capsule after a step or a climb (world axes).
var _step_offset := Vector3.ZERO
var steps_up := 0              # steps climbed by _step_up (the self-tests check it)
var climbs := 0                # ledges climbed (the self-tests check it)


## Where the body faces, flat: for Space with no direction held.
func _facing() -> Vector3:
	return Basis(Vector3.UP, body_yaw()) * Vector3.FORWARD


## A step (kerb, tread, door sill, pallet) stopped the walk: put the body on
## top of it, a little way in, and let the drawn body catch up (_smooth_steps).
## Only when there is room to stand there and a floor under it: a wall is
## not a step, nor is the gap behind a rail.
func _step_up(before: Vector3, direction: Vector3, delta: float) -> void:
	if direction == Vector3.ZERO or not _blocked_by_wall(direction):
		return
	var ledge := _ledge(direction, STEP_HEIGHT, maxf(Vector2(before.x, before.z).length() * delta, 0.16))
	if ledge.is_empty():
		return
	var from := global_position
	global_position = ledge["to"]
	velocity.x = before.x
	velocity.z = before.z
	velocity.y = 0.0
	# the height is smoothed with every other step (_smooth_steps); the jump in
	# is smoothed here
	var hop := global_position - from
	_step_offset -= Vector3(hop.x, 0.0, hop.z)
	apply_floor_snap()
	steps_up += 1


## Something stopped the body going `direction`: a wall-like contact (not a
## floor or a slope) facing against it.
func _blocked_by_wall(direction: Vector3) -> bool:
	for i in get_slide_collision_count():
		var n := get_slide_collision(i).get_normal()
		if n.y < 0.7 and Vector3(n.x, 0.0, n.z).normalized().dot(direction) < -0.3:
			return true
	return false


## On the ground both before and after the move, but at another height by
## more than a slope gives in a frame: a step up or down. The drawn body and
## camera start where they were and glide to the new height.
func _smooth_steps(grounded: bool, y_before: float) -> void:
	var dy := global_position.y - y_before
	if grounded and is_on_floor() and absf(dy) > 0.06 and absf(dy) <= STEP_HEIGHT + 0.05:
		_step_offset.y -= dy
		_step_offset.y = clampf(_step_offset.y, -STEP_HEIGHT, STEP_HEIGHT)


## A ledge going `direction`: something in the way within reach, its top at
## most `max_rise` above the feet and flat enough to stand on, and room for
## the whole body on it. Returns {"to": where the feet go, "rise": how high
## its top is above the feet, "up": the height the body rises to before it
## goes forward}; empty if there is none. `inward` is how far onto the top
## the body goes, past the edge.
func _ledge(direction: Vector3, max_rise: float, inward: float) -> Dictionary:
	var dir := Vector3(direction.x, 0.0, direction.z).normalized()
	var from := global_transform
	var hit := KinematicCollision3D.new()
	# 1. something in the way, close: the gap to it
	if not test_move(from, dir * (RADIUS + 0.45), hit):
		return {}
	var gap := hit.get_travel().length()
	# 2. room overhead to rise (a ceiling stops it)
	var room := max_rise + 0.1
	if test_move(from, Vector3.UP * room, hit):
		room = hit.get_travel().y - 0.01
	if room < 0.08:
		return {}
	# 3. at that height, room to go forward onto the top
	var forward := dir * (gap + inward)
	var high := from.translated(Vector3.UP * room)
	if test_move(high, forward, hit):
		return {}
	# 4. the top: drop onto it
	var over := high.translated(forward)
	if not test_move(over, Vector3.DOWN * (room + 0.05), hit):
		return {}
	if hit.get_normal().y < cos(floor_max_angle) or not _standable(hit.get_collider()):
		return {}
	var rise := room - hit.get_travel().length()
	if rise < 0.03 or rise > max_rise:
		return {}
	# 5. the body goes up only as high as it needs to clear the edge, if it can
	var up := minf(rise + 0.12, room)
	if test_move(from.translated(Vector3.UP * up), forward):
		up = room
	var on := hit.get_collider() as Node
	return {"to": over.origin + Vector3.DOWN * hit.get_travel().length(), "rise": rise, "up": up, "dir": dir,
		"on": String(on.get_parent().name) + "/" + String(on.name) if on and on.get_parent() else ""}


## Whether a top can be stood on: not a loose prop (it would roll away), an
## invisible wall, or a body marked "no_climb" (the fallen tree's limb boxes:
## they stop a walker, but their tops are air between the branches).
func _standable(collider: Object) -> bool:
	if collider == null or collider is RigidBody3D:
		return false
	if collider.has_meta("no_climb"):
		return false
	return not (collider is Node and String((collider as Node).name).begins_with("edge_wall"))


## Solid ground under the middle of the feet at `at`, not just under the
## capsule's rim: a stair rail or a fence top can hold the rounded bottom on
## its edge, but nobody stands on that.
func _footing(at: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 0.3, at + Vector3.DOWN * 0.12)
	q.collision_mask = 1
	q.exclude = [get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	return not hit.is_empty() and (hit["normal"] as Vector3).y > 0.7 and _standable(hit["collider"])


## Space at a ledge, or the hands reaching one in the air: climb onto it if
## it is there and higher than a step. Returns whether a climb started.
func _try_climb(direction: Vector3, max_rise: float) -> bool:
	if direction == Vector3.ZERO:
		return false
	var ledge := _ledge(direction, max_rise, RADIUS + 0.12)
	if ledge.is_empty() or ledge["rise"] < STEP_HEIGHT or not _footing(ledge["to"]):
		return false
	_climb_from = global_position
	_climb_ledge = ledge
	var rise: float = ledge["rise"]
	# a knee-high crate is a quick hop up, a wall at the chest a heave
	_climb_length = lerpf(0.4, 0.72, clampf(rise / MANTLE_HEIGHT, 0.0, 1.0))
	_climb_time = 0.0
	velocity = Vector3.ZERO
	climbs += 1
	if rig:
		rig.jump()
	return true


## In the air with the hands at a ledge: climb it if its top is in reach.
func _catch_ledge(direction: Vector3) -> void:
	if not _blocked_by_wall(direction):
		return
	_try_climb(direction, MANTLE_REACH)


var _climb_time := -1.0        # seconds into a climb; -1 when not climbing
var _climb_length := 0.6
var _climb_from := Vector3.ZERO
var _climb_ledge := {}
var _climb_last := Vector3.ZERO


## One frame of a climb: up the face of the ledge, then forward onto it and
## down onto the feet. The path was checked clear before it started.
func _climbing(delta: float) -> void:
	_climb_time += delta
	var s := clampf(_climb_time / _climb_length, 0.0, 1.0)
	var to: Vector3 = _climb_ledge["to"]
	var up: float = _climb_ledge["up"]
	var top := to.y - _climb_from.y
	# rise first (fast, then easing into the top), forward once clear of the edge
	var rise := 1.0 - pow(1.0 - clampf(s / 0.6, 0.0, 1.0), 2.0)
	var y := lerpf(0.0, up, rise)
	y = lerpf(y, top, smoothstep(0.7, 1.0, s))
	var along := smoothstep(0.5, 1.0, s)
	var flat := (to - _climb_from) * along
	var at := _climb_from + Vector3(flat.x, y, flat.z)
	_climb_last = global_position
	global_position = at
	velocity = Vector3.ZERO
	if s >= 1.0:
		global_position = to
		_climb_time = -1.0
		apply_floor_snap()
		_step_offset = Vector3.ZERO
		# the next frame is on the ground: the rig plays the touchdown from the
		# climb's last fall speed (_climb_velocity)


## What the rig is told while climbing: rising fast at first, then settling,
## the body facing the ledge.
func _climb_velocity() -> Vector3:
	var s := clampf(_climb_time / _climb_length, 0.0, 1.0) if _climb_time >= 0.0 else 1.0
	var dir: Vector3 = _climb_ledge.get("dir", _facing())
	return dir * 1.0 + Vector3.UP * lerpf(JUMP_VELOCITY, -2.6, s)


## Climbing onto a ledge (the self-tests check it).
func is_climbing() -> bool:
	return _climb_time >= 0.0
