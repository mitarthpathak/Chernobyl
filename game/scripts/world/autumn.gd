class_name Autumn
extends Node3D
## What the harvest and Halloween left about the town: pumpkins on the steps,
## jack-o'-lanterns that somebody still lights every evening, corn tied to the
## porch posts, hay, a stand on the market square, a frosted pumpkin patch at the
## allotments and the straw man who minds it. There is another one in the wood.
##
## The models are built by projects/10-autumn. Pumpkins are loose (pumpkin.gd);
## the rest stands fast and is marked on the walk map, so that people and
## animals go round it.

const DIR := "res://assets/autumn/"
## kind, x, z, which way it faces in degrees (0 looks along +z, south), then "lit", or for what hangs on a wall how high.
## Things land on whatever is there already: the bales come before what lies on them.
const PLACES := [
	# number 14, the player's own steps
	["jack_a", 3.12, 2.95, 12, "lit"], ["pumpkin_a", 3.55, 3.05, 40], ["pumpkin_c", 3.35, 3.42, 190], ["mums_rust", 0.52, 2.86, 0],
	# 16 Ashgrove, where they do it properly
	["corn_1", 18.05, 2.62, 0], ["corn_2", 20.78, 2.62, 160], ["jack_b", 17.72, 3.18, -12, "lit"], ["jack_c", 21.12, 3.20, 14, "lit"], ["pumpkin_d", 17.36, 2.86, 70],
	["hay_bale", 22.35, 2.92, 4], ["pumpkin_b", 22.12, 2.92, 80], ["mums_yellow", 22.62, 2.90, 0], ["pumpkin_a", 21.70, 3.35, 200], ["pumpkin_c", 23.05, 3.30, 90],
	["wreath", 16.55, 1.9, 0, 1.55],
	# 13 Ashgrove, over the road
	["jack_a", -24.10, 21.55, 172, "lit"], ["jack_b", -22.32, 21.55, 190, "lit"], ["corn_2", -25.75, 20.72, 30], ["mums_plum", -21.95, 22.15, 0], ["pumpkin_c", -22.38, 21.95, 20],
	# 15 Ashgrove: nobody has lived here for a year, and it is lit all the same
	["jack_c", -7.05, 23.45, 186, "lit"],
	# 12 and 18: last month's
	["jack_old", -13.35, 3.05, 6], ["pumpkin_d", -13.75, 3.35, 0], ["jack_old", 31.55, 2.35, -8], ["pumpkin_a", 34.35, 2.40, 0],
	# Garden Lane
	["jack_b", -2.62, -31.30, 5, "lit"], ["pumpkin_a", 0.30, -31.42, 60], ["mums_rust", 0.45, -31.05, 0], ["corn_1", -2.85, -31.62, 70],
	["jack_a", 14.25, -31.35, 4, "lit"], ["corn_2", 13.95, -31.66, 0], ["corn_1", 17.0, -31.66, 120], ["hay_bale", 18.35, -31.42, -5], ["pumpkin_b", 18.15, -31.42, 10],
	["pumpkin_c", 18.62, -31.40, 100], ["pumpkin_d", 17.55, -31.05, 0], ["mums_yellow", 13.45, -31.40, 0],
	["jack_old", -26.35, -31.25, -10], ["pumpkin_c", -26.75, -31.05, 0],
	# the farm stand on the market square, against the hall
	["hay_bale", -62.35, -9.15, 3], ["hay_bale", -61.36, -9.12, -2], ["hay_bale", -61.88, -9.18, 6], ["corn_1", -62.98, -9.35, 0], ["corn_2", -60.62, -9.35, 90],
	["pumpkin_b", -61.70, -9.16, 30], ["pumpkin_d", -62.18, -9.20, 100], ["pumpkin_a", -62.68, -9.10, 200], ["pumpkin_c", -61.10, -9.08, 20],
	["pumpkin_a", -62.75, -8.55, 15], ["pumpkin_b", -62.25, -8.50, 130], ["pumpkin_a", -61.78, -8.55, 250], ["pumpkin_c", -61.38, -8.45, 60], ["pumpkin_d", -60.98, -8.55, 10],
	["pumpkin_c", -62.02, -8.18, 0], ["mums_plum", -60.45, -8.62, 0], ["mums_rust", -63.02, -8.62, 0],
	# the patch at the allotments and its keeper
	["scarecrow", -65.6, -36.2, 8],
	["vine_1", -67.0, -37.6, 0], ["vine_2", -64.6, -38.4, 60], ["vine_1", -66.8, -34.4, 120], ["vine_2", -63.4, -35.4, 200], ["vine_1", -68.2, -35.8, 250], ["vine_2", -65.2, -33.6, 20],
	["pumpkin_a", -67.9, -36.9, 0], ["pumpkin_b", -66.2, -38.2, 80], ["pumpkin_a", -64.9, -37.7, 160], ["pumpkin_c", -63.9, -38.9, 0], ["pumpkin_a", -67.2, -34.9, 220], ["pumpkin_d", -66.3, -33.9, 0],
	["pumpkin_b", -63.8, -34.8, 300], ["pumpkin_c", -62.9, -35.8, 40], ["pumpkin_a", -68.4, -36.3, 90], ["pumpkin_c", -64.7, -33.9, 0], ["jack_old", -68.0, -38.6, 40],
	# in the wood, a good way from the path, looking at it
	["scarecrow", -37.6, 101.6, -78], ["jack_b", -38.35, 101.95, -70, "lit"], ["pumpkin_a", -37.2, 102.3, 10],
]
## Half a kind's width and depth on the walk map, and its height for the player. The rest can be walked through.
const SOLID := {"hay_bale": [Vector2(0.47, 0.23), 0.38], "scarecrow": [Vector2(0.14, 0.14), 1.7], "corn_1": [Vector2(0.17, 0.17), 1.6], "corn_2": [Vector2(0.17, 0.17), 1.6],
	"mums_rust": [Vector2(0.11, 0.11), 0.34], "mums_yellow": [Vector2(0.11, 0.11), 0.34], "mums_plum": [Vector2(0.11, 0.11), 0.34]}
const MOST_PIECES := 60

var pumpkins: Array[Pumpkin] = []
var picture: Texture2D
var placed := 0
var missed: Array = []               # places without ground (autumn_test.gd)
var _meshes := {}
var _hulls := {}
var _skins := {}                     # material name -> material
var _pieces: Array[RigidBody3D] = []
var _tick := 0.0
var _presets: Node
var _ready_to_look := false


static func attach(parent: Node3D) -> Autumn:
	var a := Autumn.new()
	a.name = "Autumn"
	parent.add_child(a)
	return a


func _ready() -> void:
	picture = load(DIR + "autumn.jpg")
	var scene := (load(DIR + "autumn.glb") as PackedScene).instantiate()
	for mi: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
		_meshes[String(mi.name)] = mi.mesh
	scene.free()
	for n: String in ["skin", "dull", "glow", "skin_red", "skin_pale"]:
		var m := StandardMaterial3D.new()
		m.resource_name = "autumn_" + n
		m.albedo_texture = picture
		m.albedo_color = Color(0.86, 0.84, 0.82)             # late in the year: nothing is that bright any more
		m.roughness = 0.5 if n.begins_with("skin") else 0.95
		m.metallic_specular = 0.4 if n.begins_with("skin") else 0.15
		if n == "dull":
			m.cull_mode = BaseMaterial3D.CULL_DISABLED
		elif n == "skin_red":
			m.uv1_offset = Vector3(0.5, 0.0, 0.0)
		elif n == "skin_pale":
			m.uv1_offset = Vector3(0.0, 0.25, 0.0)
		_skins[n] = m
	var flame := StandardMaterial3D.new()
	flame.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	flame.albedo_color = Color(1.0, 0.80, 0.42)
	flame.emission_enabled = true
	flame.emission = Color(1.0, 0.62, 0.22)
	flame.emission_energy_multiplier = 3.0
	_skins["flame"] = flame
	_place.call_deferred()


func mesh(kind: String) -> Mesh:
	return _meshes[kind]


func dress(mi: MeshInstance3D) -> void:
	for s in mi.mesh.get_surface_count():
		var n := String(mi.mesh.surface_get_material(s).resource_name).get_slice(".", 0)
		mi.set_surface_override_material(s, _skins.get(n, _skins["dull"]))


## A coarse hull for the physics, from the skin of the model.
func hull(kind: String) -> Shape3D:
	if not _hulls.has(kind):
		var points := PackedVector3Array()
		for s in mesh(kind).get_surface_count():
			points.append_array(mesh(kind).surface_get_arrays(s)[Mesh.ARRAY_VERTEX])
		var out := PackedVector3Array()
		var middle := mesh(kind).get_aabb().get_center()
		var top: float = Pumpkin.SIZES[kind][1] * 0.9 + middle.y
		for j in 6:
			for i in 10:
				var a := (i + 0.5 * (j % 2)) / 10.0 * TAU
				var h := lerpf(-1.0, 1.0, j / 5.0)
				var d := Vector3(cos(a) * sqrt(maxf(1.0 - h * h, 0.0)), h, sin(a) * sqrt(maxf(1.0 - h * h, 0.0)))
				var best := -INF
				var at := middle
				for p in points:
					var f := (p - middle).dot(d)
					if f > best and p.y < top:                 # not the stem
						best = f
						at = p
				out.append(at)
		var c := ConvexPolygonShape3D.new()
		c.points = out
		_hulls[kind] = c
	return _hulls[kind]


func _place() -> void:
	for i in 3:
		await get_tree().physics_frame                   # the ground has to be there
	var map := WalkMap.walk_map()
	var space := get_world_3d().direct_space_state
	for p: Array in PLACES:
		var kind: String = p[0]
		var y := map.height(p[1], p[2]) if map else -0.45
		var at := Vector3(p[1], y, p[2])
		if kind == "wreath":
			var w := PhysicsRayQueryParameters3D.create(Vector3(p[1], p[4], p[2]), Vector3(p[1], p[4], p[2] - 3.0), 1)
			var wall := space.intersect_ray(w)
			if wall:
				_stand(kind, Transform3D(Basis(Vector3.UP, atan2(wall["normal"].x, wall["normal"].z)), wall["position"]))
			else:
				missed.append(p)
			continue
		var q := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 1.5, at + Vector3.DOWN * 0.8, 1)
		var hit := {} if is_nan(y) else space.intersect_ray(q)
		if hit.is_empty():
			missed.append(p)
			continue
		at = hit["position"]
		var turn := Basis(Vector3.UP, deg_to_rad(p[3]))
		if Pumpkin.SIZES.has(kind):
			var b := Pumpkin.new()
			b.setup(self, kind, p.size() > 4 and p[4] is String)
			b.transform = Transform3D(turn, at + Vector3.UP * 0.004)
			add_child(b)
			b.reset_physics_interpolation()
			pumpkins.append(b)
			if map:
				map.block(b.transform, Vector2.ONE * float(Pumpkin.SIZES[kind][1]) * 0.7)
			placed += 1
		else:
			_stand(kind, Transform3D(turn, at))
			if map and SOLID.has(kind):
				map.block(Transform3D(turn, at), SOLID[kind][0])
	_ready_to_look = true
	if "--autumn-selftest" in OS.get_cmdline_user_args():
		AutumnTest.run(self)


func _stand(kind: String, at: Transform3D) -> void:
	var mi := MeshInstance3D.new()
	mi.name = "%s_%d" % [kind, placed]
	mi.mesh = mesh(kind)
	mi.transform = at
	var small := kind.begins_with("mums") or kind.begins_with("vine") or kind == "wreath"
	mi.visibility_range_end = 60.0 if small else 130.0
	mi.visibility_range_end_margin = 5.0
	if kind.begins_with("vine"):
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	dress(mi)
	placed += 1
	if SOLID.has(kind):
		var body := StaticBody3D.new()
		body.name = "wood_" + kind                           # the sound of a hit goes by the name
		body.collision_layer = 1
		body.collision_mask = 0
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		var half: Vector2 = SOLID[kind][0]
		box.size = Vector3(half.x * 2.0, SOLID[kind][1], half.y * 2.0)
		shape.shape = box
		shape.position.y = box.size.y / 2.0
		body.add_child(shape)
		mi.add_child(body)


# --- The candles ----------------------------------------------------------------------

func _process(delta: float) -> void:
	_tick -= delta
	if _tick > 0.0 or not _ready_to_look:
		return
	var dt := 0.05 - _tick
	_tick = 0.05
	if _presets == null:
		var main := get_tree().current_scene
		_presets = main.get_node_or_null("LightingPresets") if main else null
	var hours: float = _presets.get("time_hours") if _presets else 3.0
	var cam := get_viewport().get_camera_3d()
	var eye := cam.global_position if cam else Vector3.ZERO
	var c := Climate.current
	for p in pumpkins:
		if not p.candle:
			continue
		var far := eye.distance_to(p.global_position)
		if far > 60.0 and p.burning > 0.5 and dark(hours) and (c == null or c.rain < 0.3):
			continue                                          # nobody sees it flicker
		var out := c.rained_on(p.global_position + Vector3.UP * 0.3) if c else false
		var want := 1.0 if dark(hours) and not (out and c.rain > 0.3) else 0.0
		p.burn(want, clampf((c.gust if c else 0.0) * 0.8, 0.0, 1.0) if out else 0.1, dt)


static func dark(hours: float) -> bool:
	return hours < 7.0 or hours > 17.2


# --- Breaking ---------------------------------------------------------------------------

func burst(p: Pumpkin, at: Vector3, along: Vector3) -> void:
	var size: float = Pumpkin.SIZES[p.kind][1] / 0.175
	var skin: Material = _skins["skin_red" if p.kind == "pumpkin_b" else ("skin_pale" if p.kind == "pumpkin_d" else "skin")]
	var middle := p.global_position + p.global_basis.y * size * 0.13
	var main := get_tree().current_scene
	var player := main.get("player") as PhysicsBody3D if main else null
	for k in 6:
		var m := mesh("shard_%d" % k)
		var b := RigidBody3D.new()
		b.name = "piece"
		b.mass = 0.3
		b.collision_layer = PhysicsProps.LAYER
		b.collision_mask = 1
		b.angular_damp = 1.2
		b.linear_damp = 0.2
		b.set_meta("light", true)
		if player:
			b.add_collision_exception_with(player)
		var s := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = (m.get_aabb().size * size * 0.8).max(Vector3.ONE * 0.03)
		s.shape = box
		b.add_child(s)
		var mi := MeshInstance3D.new()
		mi.mesh = m
		mi.scale = Vector3.ONE * size
		mi.visibility_range_end = 45.0
		b.add_child(mi)
		dress(mi)
		mi.set_surface_override_material(0 if String(m.surface_get_material(0).resource_name).begins_with("skin") else 1, skin)
		add_child(b)
		var a := k / 6.0 * TAU + randf() * 0.6
		var off := Vector3(cos(a), 0.35 + 0.5 * (k % 2), sin(a)) * 0.09 * size
		b.global_transform = Transform3D(p.global_basis.orthonormalized() * Basis(Vector3.UP, a), middle + off)
		b.linear_velocity = p.linear_velocity * 0.6 + along * randf_range(0.8, 2.6) + Vector3(cos(a), randf_range(0.7, 1.7), sin(a)) * randf_range(1.0, 2.2)
		b.angular_velocity = Vector3(randf_range(-9, 9), randf_range(-9, 9), randf_range(-9, 9))
		_pieces.append(b)
	while _pieces.size() > MOST_PIECES:
		_pieces.pop_front().queue_free()
	_pulp(middle, along, size)
	sound("pumpkin_burst_%d" % (randi() % 3), at, 0.0, randf_range(0.92, 1.08) / pow(size, 0.3))


func _pulp(at: Vector3, along: Vector3, size: float) -> void:
	var p := CPUParticles3D.new()
	var bit := BoxMesh.new()
	bit.size = Vector3(0.018, 0.012, 0.026)
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.80, 0.42, 0.10)
	m.roughness = 0.4
	bit.material = m
	p.mesh = bit
	p.one_shot = true
	p.amount = 46
	p.lifetime = 1.1
	p.explosiveness = 0.97
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.10 * size
	p.direction = (along + Vector3.UP * 0.7).normalized()
	p.spread = 75.0
	p.initial_velocity_min = 1.0
	p.initial_velocity_max = 4.6
	p.gravity = Vector3(0, -9.8, 0)
	p.angular_velocity_min = -500.0
	p.angular_velocity_max = 500.0
	p.particle_flag_rotate_y = true
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.6
	add_child(p)
	p.global_position = at
	p.emitting = true
	get_tree().create_timer(2.0, false).timeout.connect(p.queue_free)


func sound(which: String, at: Vector3, db := 0.0, pitch := 1.0) -> void:
	var s := AudioStreamPlayer3D.new()
	s.stream = load(DIR + "audio/" + which + ".ogg")
	s.volume_db = db
	s.pitch_scale = pitch
	s.unit_size = 5.0
	s.max_distance = 90.0
	if AudioServer.get_bus_index("FeelSFX") >= 0:
		s.bus = "FeelSFX"
	add_child(s)
	s.global_position = at
	s.play()
	s.finished.connect(s.queue_free)
