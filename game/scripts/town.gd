@tool
extends Node3D
## The town world (world_town.tscn): the player's house plus the Chernobyl
## streets from projects/03-town, a LightmapGI node and the room probes.
##
## Everything is set up in code from the two imported models, so re-exporting
## either one from Blender needs no hand edits here:
##
## - the house's own yard, road, fence, mailbox, pole and street light are
##   removed by name (the town replaces them); the house files are not edited;
## - collision for the town's ground, houses, fences, cars and barriers, simple
##   cylinders for trees and poles, none for small clutter;
## - repeated props become MultiMesh instances (one draw call per material);
## - small props fade out with distance; street lights fade and only the
##   nearest few cast shadows;
## - sodium street lights, one flickering, and one dimly lit window.
##
## A tool script, like world.gd, so the lights are right in the editor when
## the LightmapGI node is baked.
##
## Command line (after `--`, with `--world=town`):
##   --town-selftest   walk out of the front door to the street, test curbs,
##                     a porch and the connecting streets; prints TEST lines and quits
##   --town-perf       FPS, draw calls and triangles from three viewpoints

## The house's own exterior objects that the town replaces (projects/03-town/plan.py).
const HOUSE_HIDE := ["yard_ground", "yard_paths", "street_road", "fence_picket", "mailbox", "telephone_pole", "street_sodium"]
## Collision wedges in older town exports that are no longer wanted: the house
## used to have a board across its front doorway, and now does not.
const TOWN_DROP := ["door_sill_ramp_in", "door_sill_ramp_out"]
## Town meshes that get trimesh collision.
const TRIMESH_PREFIXES := ["ground_", "house_", "fence_", "car_", "barrier_", "jersey_", "fallen_tree_stump", "sign_road_closed", "bench_"]
## Flat or thin things that should not cast shadows.
const NO_SHADOW_PREFIXES := [
	"repeat_standard_", "tuft_", "puddles", "decals_", "detail_", "road_markings",
	"road_patches", "grass", "weed", "wires", "manhole", "leaf_pile", "leaves_", "ground_",
	"backdrop",
]
## Repeated props drawn as MultiMesh instances.
const INSTANCED_PREFIXES := [
	"repeat_", "copse_", "tuft_", "milltree_", "millpole_", "grass_", "weed_", "leaf_pile_",
	"manhole_", "mailbox_", "trash_can_", "tree_", "edgetree_", "pole_P", "streetlamp_P",
	"shrub_", "yard_drum_",
]
## Simple cylinder colliders: name prefix -> [radius, height].
const CYLINDERS := {"tree_": [0.26, 4.0], "pole_P": [0.17, 8.0], "trash_can_": [0.31, 0.9], "hydrant_": [0.14, 0.75]}
## Street furniture on the walkable ground that had no collision, so the player
## walked straight through it: the county road's telegraph poles (on its west
## verge, on the old ditch line) and the mailboxes on the sidewalks
## (the house world's own mailbox is solid). Same as CYLINDERS, but put in
## after WorldPass has dressed the streets, so nothing it sets on the ground
## (verge litter, stones, decals) lands on top of one.
const LATE_CYLINDERS := {
	"edgetree_": [0.24, 4.0], "copse_": [0.22, 4.0], "milltree_": [0.16, 4.0],
	"millpole_": [0.17, 8.0], "mailbox_": [0.2, 0.9]}
## Small props that fade out with distance (metres). Fog hides them sooner.
## Decals and street detail come from Blender in 24 m sectors ("decals_3_7"), so
## each sector is culled and faded on its own.
## Whole sheets of ground must still be visible at the far end of the siding.
const DISTRICT_DETAIL := {"trim_": 90.0, "close_": 46.0}
const FADE_PREFIXES := {"backdrop_valley": 77.0,
	"barrier_mill_": 47.0, "car_mill_": 42.0, "hydrant_": 45.0, "sign_": 55.0, "barrier_": 60.0, "jersey_": 60.0, "car_": 80.0, "wires": 70.0,
	"decals_": 46.0, "detail_": 48.0, "mprop_": 60.0, "prop_": 60.0, "leaves_": 30.0}
## Instanced yard and verge clutter. A MultiMesh is one node, so one range
## would show or hide every copy in the town at once: these are split into
## CHUNK-metre squares, each its own MultiMesh with its own range (metres, on
## High; Low multiplies it by LOW_CHUNK_FADE), past which it is culled. Before
## this the yards' shrubs and grass were one MultiMesh each, drawn at any
## distance: the shrub_ entry in FADE_PREFIXES never reached them.
const CHUNKED_FADE := {
	"repeat_": 63.0, "copse_": 146.0, "tuft_": 37.0,
	"milltree_": 69.0, "millpole_": 83.0, "grass_": 25.0, "weed_": 30.0,
	"shrub_": 55.0, "leaf_pile_": 45.0, "yard_drum_": 50.0}
const CHUNK := 16.0
## Smaller squares for the grass: a range is measured from a chunk's middle, so
## in a 16 m square a tuft near the camera could be culled with its far corner.
const CHUNK_SIZE := {"tuft_": 10.0, "grass_": 8.0, "weed_": 8.0}
const LOW_GRASS_FADE := 0.8
const LOW_CHUNK_FADE := 0.6

## The player's house in Godot x, z (world.gd's INDOORS), with a small margin.
const HOUSE_INDOORS := Rect2(-0.5, -8.5, 8.8, 9.0)
const WORK_BAY := Rect2(-63.46, 49.09, 3.56, 5.46)

const SODIUM := Color(1.0, 0.55, 0.20)
const WINDOW_WARM := Color(1.0, 0.62, 0.34)

## Fixed views for screenshots and performance checks: position, target (Godot axes).
const VIEWS := {
	"west_street": [Vector3(-30, 1.18, 13.5), Vector3(-57.5, 1.96, 15.1)],
	"market_square": [Vector3(-58.2, 1.27, 8), Vector3(-57.95, 1.48, -6.72)],
	"market_side": [Vector3(-69.4, 1.27, -0.68), Vector3(-60, 0.77, -6.2)],
	"grocer": [Vector3(-54.73, 1.28, -4.85), Vector3(-58.04, 1.34, -9.92)],
	"ashgrove_school": [Vector3(-49.3, 1.2, 8.7), Vector3(-58, 3.45, 25.3)],
	"school_steps": [Vector3(-59.7, 1.2, 19.4), Vector3(-57.9, 1.96, 24.93)],
	"playground": [Vector3(-56.8, 1.24, 18), Vector3(-66.8, 0.72, 23.17)],
	"slide": [Vector3(-47, 1.27, 18.74), Vector3(-51.6, 0.8, 22.3)],
	"garden_lane": [Vector3(-39, 1.19, -25.2), Vector3(-11, 0.79, -32.33)],
	"garden_2": [Vector3(-21.5, 1.19, -25.49), Vector3(-25.17, 1.22, -34.2)],
	"garden_6": [Vector3(-8.6, 1.21, -25.6), Vector3(-2.89, 1.62, -33.5)],
	"garden_10": [Vector3(17.39, 1.07, -26.53), Vector3(14.64, 1.44, -34.41)],
	"allotments": [Vector3(-39.6, 1.16, -28.37), Vector3(-54.68, 0.26, -37.3)],
	"glasshouse": [Vector3(-77.9, 1.21, -30.28), Vector3(-80.41, 0.59, -36.59)],
	"garages": [Vector3(-53.1, 1.15, 43.3), Vector3(-66.21, 0.77, 49.39)],
	"workbench": [Vector3(-61.61, 1.26, 49.53), Vector3(-61.52, 0.69, 54.21)],
	"orchard": [Vector3(-76.9, 1.16, 7.81), Vector3(-83.91, 1.83, 0.8)],
	"shed": [Vector3(-80.65, 1.09, 36.5), Vector3(-86.32, 0.48, 28.22)],
	"upper_steps": [Vector3(-42.05, 1.2, 44.47), Vector3(-45, 2.28, 54.2)],
	"high_path": [Vector3(-47.37, 5.23, 72.11), Vector3(-48.8, 4.32, 82.56)],
	"mill_heights": [Vector3(-45, 3.15, 118.99), Vector3(-34.25, -0.44, 131.94)],
	"rail_siding": [Vector3(-41.47, -1.54, 129.46), Vector3(-23.5, -0.53, 134.03)],
	"rail_crane": [Vector3(-12.5, -1.57, 127.91), Vector3(-27.7, 0.91, 130.18)],
	"rail_return": [Vector3(-36.9, -1.42, 132.03), Vector3(-45.33, -0.33, 123.16)],
	"mill_road_mid": [Vector3(5.0, 0.63, 79.0), Vector3(3.6, -0.4, 102.0)],
	"mill_gate": [Vector3(4.2, -0.96, 114.0), Vector3(3.0, 0.55, 123.0)],
	"front_door": [Vector3(1.70, 1.62, -0.45), Vector3(2.8, 0.9, 18.0)],
	"junction": [Vector3(9.5, 1.65, 9.4), Vector3(2.0, 1.4, 24.0)],
	"side_street": [Vector3(5.6, 1.65, 27.0), Vector3(1.2, 1.6, 50.0)],
	# Ashgrove from the player's gate to 16 Ashgrove and its pole (P3), at eye height
	"porch_across": [Vector3(23.0, 1.6, 19.2), Vector3(19.6, 1.3, -0.5)],
	"porch_close": [Vector3(16.6, 1.2, 6.8), Vector3(18.8, 1.0, -0.4)],
	"ashgrove_east": [Vector3(5.5, 1.25, 11.2), Vector3(20.0, 1.0, 2.5)],
	"junction_home": [Vector3(3.6, 1.15, 25.0), Vector3(3.2, 1.6, 0.0)],
	"home_gate": [Vector3(1.8, 1.25, 11.0), Vector3(1.8, 1.25, -0.2)],
	# Ashgrove's road and gutters, and the walk from the gate to the porch
	"kerb_west": [Vector3(-8.0, 1.1, 15.5), Vector3(6.0, -0.4, 10.0)],
	"gate_path": [Vector3(1.6, 1.1, 9.7), Vector3(1.9, -0.2, 3.5)],
	# the fallen tree across the east end of Ashgrove: down the road at it,
	# at the snapped stump, and where the crown came down on L9's fence
	"tree_road": [Vector3(26.0, 1.1, 15.0), Vector3(35.5, 0.3, 13.5)],
	"tree_stump": [Vector3(32.4, 1.15, 22.6), Vector3(36.4, 0.0, 19.6)],
	"tree_crown": [Vector3(34.0, 1.15, 10.6), Vector3(37.0, -0.35, 7.4)],
	# the mill: from the county road, through the gate, and up close at the
	# east loading bay (dock 05) with the delivery pickup backed against it
	"mill_approach": [Vector3(6.0, -0.6, 104.0), Vector3(4.0, -1.0, 137.0)],
	"mill_yard": [Vector3(4.8, -1.6, 123.0), Vector3(6.0, -1.9, 137.0)],
	"dock_bay": [Vector3(14.6, -1.65, 131.2), Vector3(10.6, -2.45, 136.9)],
	"fence_a": [Vector3(25.0, 1.5, 51.5), Vector3(27.3, 0.8, 55.8)],
	"fence_b": [Vector3(13.6, 1.5, -14.0), Vector3(11.6, 0.8, -17.2)],
}

var _street_lights: Array[OmniLight3D] = []
var _halos := {}                    # OmniLight3D -> MeshInstance3D
var _mill_shape: StandardMaterial3D
var _flicker: Array[OmniLight3D] = []
var _flicker_material: StandardMaterial3D
var _flicker_emission := 1.0
var _noise := FastNoiseLite.new()
var _time := 0.0
var _horizon: Array[MultiMeshInstance3D] = []
var _leafy := TownTrees.new()
var _alder_models := {}
var _quality := ""
var _advanced_quality := false
var _chunks: Array = []          # [GeometryInstance3D, fade distance on High, is grass]
var _leaves: FallingLeaves       # scripts/falling_leaves.gd
var _life: TownLife              # scripts/town_life.gd: moths at the lamps, crows by day
var _shadow_timer := 0.0
var _late_cylinders: Array = []  # [position, radius, height, name] for LATE_CYLINDERS


func _enter_tree() -> void:
	add_to_group("outdoor_world")       # LightingPresets: no SDFGI sky light out here
	process_priority = 10               # after LightingPresets: _update_indoor_fog has the last word


## The world is built (_ready runs over several frames behind the loading
## screen: main.gd waits for this).
signal built
var is_built := false


func _ready() -> void:
	if has_node("House"):
		_strip_house($House)
		HouseLights.apply($House)
	if has_node("Town"):
		if not Engine.is_editor_hint():
			WorldPass.add_mill_lamps($Town)     # two more lamps down the county road
		_setup_lights($Town)
	if Engine.is_editor_hint():
		return
	var town: Node3D = $Town
	get_viewport().use_occlusion_culling = true
	_trim_home()
	await LoadingScreen.step("The town")
	_make_house_fills()
	var seated := MillRoadGround.seat(town)   # the county road's trees and grass onto its ground (world/mill_road_ground.gd)
	var stats := _setup_town(town)
	await LoadingScreen.step("The streets")
	_add_view_cameras()
	_make_halos()
	_wet_ground(town)
	_leaves = FallingLeaves.new()
	_leaves.name = "FallingLeaves"
	add_child(_leaves)
	_life = TownLife.new()
	_life.name = "TownLife"
	add_child(_life)
	_life.setup(_street_lights)
	_noise.frequency = 1.0
	await LoadingScreen.step("Wind and leaves")
	await MillInterior.attach(self)     # the way into the mill, and its inside (scripts/mill/)
	await WorldPass.attach(self)        # detail, cars, the open Mill Road (scripts/world/)
	if Townsfolk.wanted():
		await Townsfolk.come_out(self)  # people in the streets and cars on the road (scripts/life/)
	for c: Array in _late_cylinders:
		_cylinder_body(town, c[3], c[0], c[1], c[2])
	stats["bodies"] += _late_cylinders.size()
	print("mill road trees and clumps seated: ", seated)
	print("town ready: %d collision bodies, %d meshes kept, %d instanced into %d multimeshes (%d of them culled chunks), %d street lights" % [
		stats["bodies"], stats["meshes"], stats["instanced"], stats["multimeshes"], stats.get("chunks", 0), _street_lights.size()])
	# Loading spans several frames. Apply the preset to late batches as
	# well, even if the saved setting matches the initial one.
	_quality = ""
	is_built = true
	built.emit()
	var args := OS.get_cmdline_user_args()
	if "--preset-shots" in args or "--town-perf" in args:
		_open_front_doors()
	if "--town-selftest" in args:
		_self_test.call_deferred()
	elif "--district-selftest" in args:
		DistrictTest.run_district(self)
	elif "--homes-selftest" in args:
		HomesTest.run_homes(self)
	elif "--jump-selftest" in args:
		JumpTest.run_jumps(self)       # running jumps everywhere come back down (jump_test.gd)
	elif "--camera-selftest" in args:
		CameraTest.run_camera(self)    # the shoulder camera never in or past a wall (camera_test.gd)
	elif "--stability-selftest" in args:
		StabilityTest.run(self)             # a sweep for falls, throws and restless props (scripts/stability_test.gd)
	elif "--town-perf" in args:
		_perf.call_deferred()


# --- House ------------------------------------------------------------------------

## Take out the house's own yard, road, fence, mailbox, pole and street light.
## At run time they are freed at once, before main.gd gives the house its
## collision; in the editor they are only hidden.
func _strip_house(house: Node) -> void:
	for child in house.get_children():
		var n := String(child.name)
		if n in HOUSE_HIDE or n.trim_prefix("light_") in HOUSE_HIDE:
			if Engine.is_editor_hint():
				(child as Node3D).visible = false
			else:
				house.remove_child(child)
				child.free()


## Do not draw all the contents of 14 through a wall from the siding.
## Keep the shell, porch and glazing at all distances.
func _trim_home() -> void:
	var interior := AABB(Vector3(0.055, -0.12, -7.94), Vector3(7.19, 5.89, 7.88))
	for mesh: MeshInstance3D in $House.find_children("*", "MeshInstance3D", true, false):
		if not mesh.mesh or not interior.encloses(mesh.global_transform * mesh.get_aabb()):
			continue
		if mesh.name.begins_with("wall_") or mesh.name.begins_with("glass_"):
			continue
		mesh.visibility_range_end_margin = 2.0
		_chunks.append([mesh, 47.0, false])


func _open_front_doors() -> void:
	for pair in [["door_front", -95.0], ["door_screen", -105.0]]:
		var door := get_node_or_null("House/" + pair[0]) as Node3D
		if door:
			door.rotation.y = deg_to_rad(pair[1])


# --- Lights ---------------------------------------------------------------------------

func _setup_lights(town: Node) -> void:
	_street_lights.clear()
	_flicker.clear()
	for child in town.get_children():
		if child is Light3D:
			child.light_cull_mask &= ~HouseLights.RESIDENCES
		if child is SpotLight3D and child.name == &"street_workbench":
			var tube := child as SpotLight3D
			# The worktop is behind the ceiling fixture. Keep a little spill
			# on the floor, but let the drawer fronts and tools catch it too.
			tube.look_at(tube.global_position + Vector3(0, -1.87, 1.12))
			tube.light_color = Color(0.71, 0.89, 0.80)
			tube.light_energy = 4.5
			tube.spot_angle = 72.0
			tube.spot_angle_attenuation = 1.2
			tube.spot_range = 5.7
			tube.spot_attenuation = 0.79
			tube.shadow_enabled = true
			tube.shadow_normal_bias = 0.55
			HouseLights.fade(tube, 28.0, 9.0)
			tube.light_bake_mode = Light3D.BAKE_DISABLED
			continue
		if not child is OmniLight3D:
			continue
		var lamp := child as OmniLight3D
		var n := String(lamp.name)
		if n.contains("sodium"):
			# The house's own street light had energy 3; out on the street the lamps
			# have to hold their pools against the moon, so they are stronger.
			lamp.light_color = SODIUM
			var foot := n.begins_with("street_sodium_foot")
			lamp.light_energy = 4.2 if foot else 9.0
			# 16 m on High and Low alike: at 24 m (High used to) each lamp lit the
			# whole of every facade near it and the night street went orange;
			# at 16 m they make pools and the moon keeps the rest cold.
			lamp.omni_range = 11.5 if foot else 16.0
			lamp.omni_attenuation = 1.1
			lamp.light_volumetric_fog_energy = 3.0
			lamp.shadow_enabled = true
			# The GL renderer supports only cube shadows, including the first
			# frame before the quality budget disables distant lights.
			if RenderingServer.get_current_rendering_method() != "gl_compatibility":
				lamp.omni_shadow_mode = OmniLight3D.SHADOW_DUAL_PARABOLOID
			lamp.shadow_bias = 0.06
			lamp.shadow_blur = 1.6
			lamp.light_size = 0.15
			HouseLights.fade(lamp, 55.0, 12.0)
			lamp.light_bake_mode = Light3D.BAKE_DYNAMIC        # direct light live, bounce baked
			_street_lights.append(lamp)
			if n.contains("flicker"):
				lamp.light_bake_mode = Light3D.BAKE_DISABLED   # it changes, so it cannot be baked
				_flicker.append(lamp)
		elif n.begins_with("street_tube"):
			# The fluorescent tube under the gas station's canopy: cold, weak, failing.
			lamp.light_color = Color(0.72, 0.95, 0.86)
			lamp.light_energy = 2.4
			lamp.omni_range = 9.0
			lamp.omni_attenuation = 1.3
			lamp.shadow_enabled = false
			lamp.light_volumetric_fog_energy = 1.5
			lamp.distance_fade_enabled = true
			lamp.distance_fade_begin = 45.0
			lamp.distance_fade_length = 10.0
			lamp.light_bake_mode = Light3D.BAKE_DISABLED
			lamp.set_meta("base_energy", 2.4)
			_flicker.append(lamp)
		elif n.begins_with("lit_window"):
			lamp.light_color = WINDOW_WARM
			lamp.light_energy = 0.35
			lamp.omni_range = 4.5
			lamp.omni_attenuation = 1.4
			lamp.shadow_enabled = false
			lamp.light_volumetric_fog_energy = 0.5
			lamp.light_bake_mode = Light3D.BAKE_DYNAMIC


## Moonlight bounced round the house's rooms, as world.tscn has for the house
## world (world.gd). The town scene had none, so on High (SDFGI reads no sky
## out here) the rooms away from a lamp, the landing above all, went black.
## Position, energy, reach.
const HOUSE_FILLS := {
	"FillBedroom": [Vector3(5.1, 4.95, -1.7), 0.3, 4.2], "FillBathroom": [Vector3(5.0, 4.95, -6.3), 0.22, 3.4],
	"FillLiving": [Vector3(4.6, 1.95, -2.3), 0.16, 3.6], "FillKitchen": [Vector3(4.4, 1.95, -6.4), 0.14, 3.2],
	"FillLanding": [Vector3(1.2, 5.0, -4.2), 0.2, 4.6], "FillUtility": [Vector3(3.37, 4.95, -5.32), 0.12, 2.4],
}
var _fills := {}                     # OmniLight3D -> its full energy


func _make_house_fills() -> void:
	for n in HOUSE_FILLS:
		var f: Array = HOUSE_FILLS[n]
		var l := OmniLight3D.new()
		l.name = n
		l.position = f[0]
		l.light_color = Color(0.5, 0.64, 1.0)
		l.light_energy = 0.0          # set every frame below; never a "lamp" to the presets
		l.light_specular = 0.0
		l.light_bake_mode = Light3D.BAKE_DISABLED
		l.shadow_enabled = false
		l.omni_range = f[2]
		l.omni_attenuation = 0.8
		HouseLights.confine(l, HouseLights.HOME_LAYER)
		l.add_to_group("night_fill")
		add_child(l)
		_fills[l] = f[1]


func _update_fills() -> void:
	var level := 1.0 if _advanced_quality else 0.25
	for l in _fills:
		(l as Light3D).light_energy = _fills[l] * level * float((l as Node).get_meta("preset_scale", 1.0))


func _process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	_time += delta
	_update_fills()
	for i in _flicker.size():
		# A failing lamp: long steady stretches, buzzing dips, the odd blackout.
		var lamp := _flicker[i]
		var base: float = lamp.get_meta("preset_energy", lamp.get_meta("base_energy", 9.0))
		var slow := _noise.get_noise_2d(_time * 0.9, 300.0 + i * 17.0)
		var fast := _noise.get_noise_2d(_time * 26.0, 500.0 + i * 31.0)
		var level := 1.0 - 0.15 * absf(fast)
		if slow > 0.12:
			level *= 0.2 + 0.8 * absf(fast)
		if fast > 0.38 and slow > 0.0:
			level = 0.03
		lamp.light_energy = base * level
		if _flicker_material and String(lamp.name).contains("sodium"):
			_flicker_material.emission_energy_multiplier = _flicker_emission * level * lamp.get_meta("preset_scale", 1.0)
	# Follow main.gd's quality setting, and keep shadows on the nearest street lights only.
	var main := get_parent()
	if main and "quality" in main:
		_shadow_timer -= delta
		if main.quality != _quality:
			_quality = main.quality
			_advanced_quality = GraphicsQuality.advanced(_quality)
			_apply_quality(GraphicsQuality.detailed(_quality))
			_shadow_timer = 0.0
		if _shadow_timer <= 0.0:
			_shadow_timer = 0.5
			_update_shadows(main)
			_update_mill(main)
		_update_halos()
		_update_indoor_fog(main, delta)
	if _life:
		var daylight := 0.0
		var presets := main.get_node_or_null("LightingPresets") if main else null
		if presets:
			daylight = (presets as LightingPresets).preset().sky_sun_disc
		_life.update(delta, daylight)


## Late autumn, after rain (docs/ART_BIBLE.md: "wet surfaces"): the roads,
## patches, sidewalks and concrete are damp. Darker, and smoother, so the
## street lights and the moon put a sheen on them. Roughness here multiplies
## each texture's own roughness channel; the third number is the specular.
## The puddles keep their own settings. The road itself has mostly dried:
## the water stays where it collects, painted on by road_edges.gd.
const WET := {"road": [0.86, 0.84, 0.38], "road_patch": [0.88, 0.86, 0.38], "sidewalk": [0.86, 0.75, 0.42],
	"concrete": [0.88, 0.8, 0.45]}


func _wet_ground(town: Node3D) -> void:
	var done := {}
	for mi in town.find_children("*", "MeshInstance3D", true, false):
		var mesh := (mi as MeshInstance3D).mesh
		if mesh == null:
			continue
		for surface in mesh.get_surface_count():
			var mat := mesh.surface_get_material(surface) as StandardMaterial3D
			if mat == null or done.has(mat) or not WET.has(mat.resource_name):
				continue
			done[mat] = true
			var w: Array = WET[mat.resource_name]
			mat.albedo_color = mat.albedo_color * w[0]
			mat.albedo_color.a = 1.0
			mat.roughness = mat.roughness * w[1]
			# less specular than dry: at full strength the moon turned a whole street
			# into one cold white sheet; the street lights' pools still show
			mat.metallic_specular = w[2]


func _apply_quality(high: bool) -> void:
	if _leaves:
		_leaves.set_quality(high)
	var trees := get_node_or_null("WorldPass/CarTreeDetail") as CarTreeDetail
	if trees:
		trees.set_quality(high)
	# Keep a common kernel on GL. Switching to the large filter recompiles
	# the light variants for every visible surface during the F1 switch.
	var filter := RenderingServer.SHADOW_QUALITY_SOFT_VERY_LOW
	if _advanced_quality:
		filter = RenderingServer.SHADOW_QUALITY_SOFT_HIGH
	RenderingServer.directional_soft_shadow_filter_set_quality(filter)
	RenderingServer.positional_soft_shadow_filter_set_quality(filter)
	for batch in _horizon:
		batch.visibility_range_begin = 78.0 if high else 78.0 * LOW_CHUNK_FADE
		batch.visibility_range_end = 238.0 if high else 141.0
	for chunk in _chunks:
		var low: float = LOW_GRASS_FADE if chunk[2] else LOW_CHUNK_FADE
		(chunk[0] as GeometryInstance3D).visibility_range_end = chunk[1] * (1.0 if high else low)


## On Low there is no volumetric fog, so a lamp in fog is just a bright dot. A
## soft additive billboard round each street light stands in for the lit fog.
## It ignores the distance fog on purpose: far lamps show as dim orbs in it.
func _make_halos() -> void:
	var gradient := Gradient.new()
	gradient.set_color(0, Color(1, 1, 1, 1))
	gradient.set_color(1, Color(1, 1, 1, 0))
	gradient.add_point(0.08, Color(1, 1, 1, 0.5))
	gradient.add_point(0.28, Color(1, 1, 1, 0.16))
	gradient.add_point(0.6, Color(1, 1, 1, 0.04))
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(1.0, 0.5)
	texture.width = 128
	texture.height = 128
	for lamp in _street_lights:
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		mat.albedo_texture = texture
		mat.albedo_color = SODIUM
		mat.disable_fog = true
		mat.disable_receive_shadows = true
		var quad := QuadMesh.new()
		quad.size = Vector2(9.0, 9.0)
		var halo := MeshInstance3D.new()
		halo.name = "halo_" + String(lamp.name)
		halo.mesh = quad
		halo.material_override = mat
		halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		halo.position = lamp.position
		halo.visible = false
		lamp.get_parent().add_child(halo)
		_halos[lamp] = halo


func _update_halos() -> void:
	for lamp in _halos:
		var halo: MeshInstance3D = _halos[lamp]
		var strength: float = lamp.get_meta("preset_halo", 0.0)
		halo.visible = not _advanced_quality and lamp.visible and strength > 0.0
		if halo.visible:
			var level: float = lamp.light_energy / maxf(lamp.get_meta("preset_energy", 9.0), 0.001)
			var c := SODIUM
			c.a = clampf(strength * level, 0.0, 1.0)
			(halo.material_override as StandardMaterial3D).albedo_color = c


## The mill stands 70 to 110 m past the end of Mill Road. High's volumetric fog
## leaves a faint shape of it by itself. Low's distance fog would erase it, so
## in thick fog on Low it is drawn unshaded and unfogged, a little darker than
## the fog: a silhouette. In thin fog (Clear Day) it is drawn as the building it is.
func _update_mill(main: Node) -> void:
	var mill := get_node_or_null("Town/backdrop_mill") as MeshInstance3D
	if not mill:
		return
	var env: Environment = main.world_env.environment
	var camera := get_viewport().get_camera_3d()
	if not _advanced_quality and env.fog_density > 0.02 and camera and camera.global_position.z < 103.0:
		if not _mill_shape:
			_mill_shape = StandardMaterial3D.new()
			_mill_shape.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			_mill_shape.disable_fog = true
		var fog := env.fog_light_color
		_mill_shape.albedo_color = Color(fog.r * 0.945, fog.g * 0.945, fog.b * 0.95)      # only just darker than the fog
		mill.material_override = _mill_shape
	else:
		mill.material_override = null


var _indoors := 0.0                 # 0 out on the street .. 1 inside the house


## Low has no volumetric fog, and in the town the presets give it the street's
## thick, pale distance fog everywhere: inside the house the rooms went milky
## and flat. Indoors it now eases to the preset's own indoor fog (the house
## world's), as world.gd does in the house world. Runs after LightingPresets
## (process_priority) so a preset push does not undo it for a frame.
func _update_indoor_fog(main: Node, delta: float) -> void:
	var presets := main.get_node_or_null("LightingPresets") as LightingPresets
	var camera := get_viewport().get_camera_3d()
	if presets == null or camera == null or main.world_env == null:
		return
	var at := camera.global_position
	var inside := not _advanced_quality and HOUSE_INDOORS.has_point(Vector2(at.x, at.z)) and at.y < 7.0
	if not _advanced_quality and not inside and main.get("homes"):
		inside = main.homes.contains(at)
	var was := _indoors
	var target := 1.0 if inside else 0.0
	# The work bay has no front door. Leave some of the court's haze.
	if not _advanced_quality and at.y < 2.7 and WORK_BAY.has_point(Vector2(at.x, at.z)):
		target = 0.595
	_indoors = move_toward(_indoors, target, delta * 1.5)
	if _indoors <= 0.0 and was <= 0.0:
		return                      # out on the street: the preset's values stand
	var env: Environment = main.world_env.environment
	var p := presets.preset()
	var f := smoothstep(0.0, 1.0, _indoors)
	env.fog_light_color = p.outdoor_distance_fog_color.lerp(p.distance_fog_color, f)
	env.fog_density = lerpf(p.outdoor_distance_fog_density, p.distance_fog_density, f)


func _update_shadows(main: Node) -> void:
	var budget := 3 if _advanced_quality else GraphicsQuality.LEVELS.find(_quality)
	budget = clampi(budget, 0, 3)
	if budget == 0:
		for lamp in _street_lights:
			if lamp.shadow_enabled:
				lamp.shadow_enabled = false
		return
	var eye := Vector3.ZERO
	var cam := get_viewport().get_camera_3d()
	if cam:
		eye = cam.global_position
	var lights := _street_lights.filter(func(l: OmniLight3D) -> bool: return l.visible)
	lights.sort_custom(func(a: OmniLight3D, b: OmniLight3D) -> bool:
		return a.global_position.distance_squared_to(eye) < b.global_position.distance_squared_to(eye))
	for i in lights.size():
		lights[i].shadow_enabled = i < budget


# --- Town ----------------------------------------------------------------------------------

func _starts(n: String, prefixes: Array) -> bool:
	for p in prefixes:
		if n.begins_with(p):
			return true
	return false


func _setup_town(town: Node3D) -> Dictionary:
	var lawn: ShaderMaterial
	var stats := {"bodies": 0, "meshes": 0, "instanced": 0, "multimeshes": 0}
	var groups := {}                     # Mesh -> Array of MeshInstance3D
	var flicker_heads: Array[String] = []          # "street_sodium_P5_flicker" -> "streetlamp_P5"
	for lamp in _flicker:
		var parts := String(lamp.name).split("_")
		if parts.size() > 2 and String(lamp.name).contains("sodium"):
			flicker_heads.append("streetlamp_" + parts[2])
	for child in town.get_children():
		if String(child.name) in TOWN_DROP:
			town.remove_child(child)
			child.free()
			continue
		if child is StaticBody3D:
			# The stair balusters are handrails. A mantle onto their air gaps
			# would let the player stand on a narrow strip above a fall.
			if String(child.name) in ["solid_school_stair", "solid_freight_stair"]:
				child.set_meta("no_climb", true)
			stats["bodies"] += 1
			continue
		if not child is MeshInstance3D:
			continue
		var mi := child as MeshInstance3D
		var n := String(mi.name)
		if _starts(n, NO_SHADOW_PREFIXES):
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if n.begins_with("wires"):
			PowerLines.filter_span(mi)
		if n == "close_garage_court":
			# The oil on the concrete has no thickness to cast a shadow.
			# Keep the rest of this mesh (spanners and cans) shadowed.
			for surface in mi.mesh.get_surface_count():
				var film := mi.get_active_material(surface) as StandardMaterial3D
				if film and film.resource_name == "decal_oil":
					var stain := film.duplicate() as StandardMaterial3D
					stain.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
					stain.albedo_color.a = 0.63
					mi.set_surface_override_material(surface, stain)
		if n.begins_with("decals_") and mi.mesh:
			# Standing water mirrors the moon straight at a camera looking south; without
			# screen-space reflections that is a flat white patch. Halve its specular, and
			# drop the direct-light highlight (it was a white crescent on Mill Road at night).
			for surface in mi.mesh.get_surface_count():
				var water := mi.mesh.surface_get_material(surface) as BaseMaterial3D
				if water and water.resource_name == "puddle":
					water.metallic_specular = 0.22
					water.specular_mode = BaseMaterial3D.SPECULAR_DISABLED   # no direct highlight; the sky still reflects
				elif water and water.resource_name == "decal_oil":
					# Oil stains came out near-mirrors (roughness 0.12..0.2, full specular):
					# by day they reflected the unfogged sky as glowing white patches on
					# the road. A dull oily sheen instead.
					water.roughness_texture = null
					water.roughness = 0.5
					water.metallic_specular = 0.3
					water.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
		if n.begins_with("ground_lawns"):
			if lawn == null:
				lawn = _lawn_shader()
			_lawn_material(mi, lawn)
		if n.begins_with("entry_"):
			_entry_body(mi)
			stats["bodies"] += 1
		elif _starts(n, TRIMESH_PREFIXES):
			mi.create_trimesh_collision()
			stats["bodies"] += 1
		for prefix in CYLINDERS:
			if n.begins_with(prefix) and not n.contains("transformer") and absf(mi.rotation.x) < 0.5:
				_add_cylinder(town, mi, CYLINDERS[prefix][0], CYLINDERS[prefix][1])
				stats["bodies"] += 1
		for prefix in LATE_CYLINDERS:
			if n.begins_with(prefix) and absf(mi.rotation.x) < 0.5:
				_late_cylinders.append([mi.position, LATE_CYLINDERS[prefix][0] * mi.scale.x, LATE_CYLINDERS[prefix][1], "col_" + n])
		for prefix in DISTRICT_DETAIL:
			if n.begins_with(prefix):
				mi.visibility_range_end_margin = 5.0
				_chunks.append([mi, DISTRICT_DETAIL[prefix], false])
		for prefix in FADE_PREFIXES:
			if n.begins_with(prefix):
				mi.visibility_range_end = FADE_PREFIXES[prefix]
				mi.visibility_range_end_margin = 6.0
				mi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
		if n in flicker_heads:
			_make_flicker_lamp(mi)       # its own material, so only this lamp head flickers
		elif _leafy.takes(mi):
			continue                     # a pine, an oak or a birch now (scripts/nature/town_trees.gd)
		elif _starts(n, INSTANCED_PREFIXES):
			# Clutter that fades goes in by mesh and chunk; the rest by mesh alone.
			var key: Variant = mi.mesh
			for prefix in CHUNKED_FADE:
				if n.begins_with(prefix):
					var size: float = CHUNK_SIZE.get(prefix, CHUNK)
					key = [mi.mesh, floori(mi.position.x / size), floori(mi.position.z / size), prefix]
			if not groups.has(key):
				groups[key] = []
			groups[key].append(mi)
			continue
		stats["meshes"] += 1
	for key in groups:
		var list: Array = groups[key]
		var chunked: bool = key is Array
		if list.size() < 2 and not chunked:
			stats["meshes"] += 1
			continue
		# The node stands at the middle of its copies: a visibility range is
		# measured from there.
		var centre := Vector3.ZERO
		for mi in list:
			centre += (mi as MeshInstance3D).position
		centre /= float(list.size())
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = (list[0] as MeshInstance3D).mesh
		mm.instance_count = list.size()
		for i in list.size():
			mm.set_instance_transform(i, (list[i] as MeshInstance3D).transform.translated(-centre))
		var node := MultiMeshInstance3D.new()
		var first := list[0] as MeshInstance3D
		node.name = "mm_" + String(first.name).rstrip("0123456789").trim_suffix("_")
		node.multimesh = mm
		node.position = centre
		node.cast_shadow = first.cast_shadow
		if chunked:
			# Culled, not faded: a fading MultiMesh is drawn again in the
			# transparent pass, which cost more than the culling saved.
			node.visibility_range_end_margin = 6.0
			node.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
			if String(first.name).begins_with("copse_alder"):
				_alder_pair(town, node, list)
			else:
				_chunks.append([node, CHUNKED_FADE[key[3]], key[3] in CHUNK_SIZE])
			stats["chunks"] = stats.get("chunks", 0) + 1
		town.add_child(node)
		for mi in list:
			mi.queue_free()
		stats["instanced"] += list.size()
		stats["multimeshes"] += 1
	_leafy.plant(town, _chunks, _horizon)
	return stats


## Thin branches take more vertices than the mill itself from the west
## junction. Reuse the distant wood's 54-triangle alders on the same roots.
func _alder_pair(town: Node3D, near_node: MultiMeshInstance3D, sources: Array) -> void:
	var mesh := near_node.multimesh.mesh
	if not _alder_models.has(mesh):
		_alder_models[mesh] = WorldSurround._far_tree(
			_alder_models.size() + 5, mesh.surface_get_material(0)
		)
	var far := MultiMeshInstance3D.new()
	far.name = "fringe_" + String(near_node.name)
	far.position = near_node.position
	far.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	far.visibility_range_begin_margin = 2.0
	near_node.visibility_range_end_margin = 2.0
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = _alder_models[mesh]
	mm.instance_count = sources.size()
	for i in sources.size():
		var tree := sources[i] as Node3D
		mm.set_instance_transform(i, tree.transform.translated(-far.position))
	far.multimesh = mm
	town.add_child(far)
	_horizon.append(far)
	_chunks.append([near_node, 78.0, false])


## A single smooth slab on the hinge. The handle and mouldings are visual.
func _entry_body(leaf: MeshInstance3D) -> void:
	var spec: Dictionary = leaf.get_meta("extras")
	var width := float(spec.leaf_width) - 0.01
	var height := float(spec.leaf_height) - 0.03
	var side := -1.0 if spec.reverse else 1.0
	var box := BoxShape3D.new()
	box.size = Vector3(width, height, 0.089)
	var shape := CollisionShape3D.new()
	shape.shape = box
	shape.position = Vector3(side * (width * 0.5 - 0.02), height * 0.5 + 0.021, 0)
	var body := StaticBody3D.new()
	body.name = "Leaf"
	body.add_child(shape)
	leaf.add_child(body)
	leaf.set_meta("closed_y", leaf.rotation.y)
	leaf.add_to_group("town_entries")


## The lawns: scripts/lawn.gdshader on every surface of ground_lawns, blending
## dead grass, bare earth (where the mesh's vertex alpha says) and leaf litter.
## The vacant lot (lawn_leafy) is mostly leaves.
func _lawn_shader() -> ShaderMaterial:
	var tex := func(set_id: String, part: String) -> Texture2D:
		return load("res://assets/town/textures/%s_%s_2k.jpg" % [set_id, part]) as Texture2D
	var noise := NoiseTexture2D.new()
	noise.width = 256
	noise.height = 256
	noise.seamless = true
	noise.generate_mipmaps = true
	var fast := FastNoiseLite.new()
	fast.frequency = 0.012
	fast.fractal_octaves = 3
	noise.noise = fast
	var base := ShaderMaterial.new()
	base.shader = load("res://scripts/lawn.gdshader")
	for layer in [["grass", "withered_grass"], ["dirt", "park_dirt"], ["leaf", "dry_decay_leaves"]]:
		base.set_shader_parameter(layer[0] + "_albedo", tex.call(layer[1], "diff"))
		base.set_shader_parameter(layer[0] + "_normal", tex.call(layer[1], "nor_gl"))
		base.set_shader_parameter(layer[0] + "_arm", tex.call(layer[1], "arm"))
	base.set_shader_parameter("noise_tex", noise)
	base.set_shader_parameter("rough_albedo", load("res://assets/town/textures/lawn_rough_diff.jpg"))
	var lawn_photo := load("res://assets/town/textures/gen/dead_lawn.png") as Texture2D
	var mud_photo := load("res://assets/town/textures/gen/mud_ground.png") as Texture2D
	base.set_shader_parameter("grass_albedo", lawn_photo)   # the autumn lawn photo, and its own relief
	base.set_shader_parameter("grass_normal", PhotoTextures.bump_normal(lawn_photo, 3.0))
	base.set_shader_parameter("dirt_albedo", mud_photo)     # wet mud, ruts
	base.set_shader_parameter("dirt_normal", PhotoTextures.bump_normal(mud_photo, 3.0))
	return base


func _lawn_material(mi: MeshInstance3D, base: ShaderMaterial) -> void:
	for surface in mi.mesh.get_surface_count():
		var old := mi.mesh.surface_get_material(surface)
		var mat := base.duplicate() as ShaderMaterial
		var kind: String = old.resource_name if old else ""
		mat.set_shader_parameter("leaf_amount", 0.85 if kind.contains("leafy") else 0.45)
		# the vertex tint is dark on the dead lawns (0.45) and light on the rest (0.77): even them out
		mat.set_shader_parameter("tint_gain", 1.35 if kind.contains("dead") else 0.8)
		mi.set_surface_override_material(surface, mat)


func _add_cylinder(town: Node3D, mi: MeshInstance3D, radius: float, height: float) -> void:
	_cylinder_body(town, "col_" + String(mi.name), mi.position, radius * mi.scale.x, height)


func _cylinder_body(town: Node3D, body_name: String, at: Vector3, radius: float, height: float) -> void:
	var body := StaticBody3D.new()
	body.name = body_name
	var shape := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = radius
	cyl.height = height
	shape.shape = cyl
	shape.position.y = height / 2.0
	body.add_child(shape)
	body.position = at
	town.add_child(body)


func _make_flicker_lamp(mi: MeshInstance3D) -> void:
	for s in mi.mesh.get_surface_count():
		var mat := mi.mesh.surface_get_material(s) as StandardMaterial3D
		if mat and mat.resource_name.contains("sodium_on"):
			_flicker_material = mat.duplicate()
			_flicker_material.resource_name = "street_flicker_glow"   # not a preset-managed name
			_flicker_emission = _flicker_material.emission_energy_multiplier
			mi.set_surface_override_material(s, _flicker_material)


func _add_view_cameras() -> void:
	for view in VIEWS:
		var cam := Camera3D.new()
		cam.name = "cam_preset_" + view
		cam.fov = 72.0
		cam.near = 0.05
		add_child(cam)
		cam.look_at_from_position(VIEWS[view][0], VIEWS[view][1], Vector3.UP)


# --- Checks ------------------------------------------------------------------------------------

## Walk forward towards `yaw`. Movement follows the camera, so the camera is
## turned to `yaw` too (player.face), not only the body.
func _walk(player: CharacterBody3D, yaw: float, seconds: float, stop: Callable = Callable()) -> void:
	player.face(yaw)
	Input.action_press("move_forward")
	for i in int(seconds * 60.0):
		await get_tree().physics_frame
		if stop.is_valid() and stop.call():
			break
	Input.action_release("move_forward")
	for i in 10:
		await get_tree().physics_frame


## Walks towards a point on the ground (x and z only), turning to it as it goes.
## True once within half a metre, false if the time runs out first or the
## player fell out of the world on the way (and was put back).
func _walk_to(player: CharacterBody3D, target: Vector3, seconds: float) -> bool:
	var falls: int = player.get("falls")
	Input.action_press("move_forward")
	var arrived := false
	for i in int(seconds * 60.0):
		var d := target - player.global_position
		d.y = 0.0
		if d.length() < 0.5:
			arrived = true
			break
		player.face(atan2(-d.x, -d.z))
		await get_tree().physics_frame
	Input.action_release("move_forward")
	for i in 10:
		await get_tree().physics_frame
	if int(player.get("falls")) > falls:
		print("TEST fell out of the world on the way to %s" % target)
		return false
	return arrived


## What the player runs into if it keeps walking forward: a name for test output.
func _blocker(player: CharacterBody3D) -> String:
	Input.action_press("move_forward")
	var found := "nothing"
	for i in 5:
		await get_tree().physics_frame
		for c in player.get_slide_collision_count():
			var hit := player.get_slide_collision(c)
			if absf(hit.get_normal().y) < 0.5:
				var body := hit.get_collider() as Node
				found = "%s/%s" % [body.get_parent().name, body.name]
	Input.action_release("move_forward")
	return found


## `-- --world=town --town-selftest`: no rendering needed.
func _self_test() -> void:
	var main := get_parent()
	for i in 4:
		await get_tree().physics_frame
	var player: CharacterBody3D = main.player
	print("TEST house pieces removed: ", not has_node("House/yard_ground") and not has_node("House/light_street_sodium"),
		"  house porch kept: ", has_node("House/porch_deck"))
	_open_front_doors()
	for i in 30:
		await get_tree().physics_frame
	# Out of the front door, across the porch, down the steps and the path, to the middle of the road.
	var marks := {}
	var south := PI
	await _walk(player, south, 18.0, func() -> bool:
		var p := player.global_position
		for mark in [["porch", 1.4], ["yard", 5.0], ["sidewalk", 9.4], ["road", 13.5]]:
			if not marks.has(mark[0]) and p.z >= mark[1]:
				marks[mark[0]] = p.y
		return p.z >= 14.0)
	print("TEST walked out of the front door to z=%.1f (road centre is 14.2)" % player.global_position.z)
	if player.global_position.z < 13.5:
		Input.action_press("move_forward")
		for i in 5:
			await get_tree().physics_frame
		for i in player.get_slide_collision_count():
			var hit := player.get_slide_collision(i)
			var body := hit.get_collider() as Node
			print("TEST   blocked by %s (child of %s) at %s, normal %s" % [
				body.name, body.get_parent().name, hit.get_position(), hit.get_normal()])
		Input.action_release("move_forward")
	print("TEST heights  porch %.2f (0.00)  yard %.2f (-0.45)  sidewalk %.2f (-0.40)  road %.2f (-0.53)" % [
		marks.get("porch", NAN), marks.get("yard", NAN), marks.get("sidewalk", NAN), marks.get("road", NAN)])
	# Down Mill Road to the barriers.
	await _walk(player, south, 32.0, func() -> bool: return player.global_position.z >= 56.5)
	var mill_stop := player.global_position.z
	var mill_blocker: String = await _blocker(player)
	print("TEST Mill Road open to the county road: walked to z=%.1f, blocked by %s (want 56.5 and nothing): %s" % [
		mill_stop, mill_blocker, "PASS" if mill_stop >= 56.4 and mill_blocker == "nothing" else "FAIL"])
	# On down the road, all the way to the mill: through where the barricade was,
	# down the county road, through the north gate (both leaves open) into the yard.
	# The mill's dispatch pickup is parked on the county road at x 0.2..3.9,
	# z 97..103, so keep to the east lane past it, then turn in at the gate.
	player.global_position = Vector3(2.6, -0.5, 50.0)
	for leg: Vector3 in [Vector3(2.6, 0, 58.0), Vector3(6.2, 0, 70.0), Vector3(6.2, 0, 108.0), Vector3(2.5, 0, 116.0), Vector3(2.5, 0, 126.5)]:
		if not await _walk_to(player, leg, 30.0):
			break
	var reached := player.global_position
	print("TEST Mill Road to the mill yard on foot: reached z=%.1f y=%.2f (yard is z 121..137, y -3.19): %s" % [
		reached.z, reached.y, "PASS" if reached.z >= 125.5 and absf(reached.y + 3.19) < 0.3 else "FAIL"])
	if reached.z < 125.5:
		print("TEST   blocked by %s" % await _blocker(player))
	# On across the yard to the way in (dock 04, mill_bay.gd): between the two
	# bollards and up the steps onto the dock, at the jammed shutter.
	for leg: Vector3 in [Vector3(3.0, 0, 131.5), Vector3(3.0, 0, 133.4), Vector3(3.0, 0, 135.9)]:
		if not await _walk_to(player, leg, 12.0):
			break
	var dock := player.global_position
	print("TEST yard to the entrance steps: reached z=%.1f y=%.2f (dock floor -2.46 from z 135.4): %s" % [
		dock.z, dock.y, "PASS" if dock.z >= 135.4 and absf(dock.y + 2.455) < 0.15 else "FAIL"])
	if dock.z < 135.4:
		print("TEST   blocked by %s" % await _blocker(player))
	# The county road's telegraph poles stand on its west verge.
	# Walking at one (millpole_1, x -0.67, z 79) stops at it.
	player.global_position = Vector3(0.9, -0.9, 79.0)
	player.reset_physics_interpolation()
	await _walk(player, PI / 2.0, 2.5)
	var pole_x := player.global_position.x
	print("TEST Mill Road pole x=-0.67, stopped at x=%.2f (want > -0.5): %s" % [
		pole_x, "PASS" if pole_x > -0.5 else "FAIL"])
	# and the mailbox by the gate (mailbox_0, x 2.92..3.14), walking west along the sidewalk
	player.global_position = Vector3(5.0, -0.35, 8.9)
	player.reset_physics_interpolation()
	await _walk(player, PI / 2.0, 1.6)
	var box_x := player.global_position.x
	print("TEST sidewalk mailbox stops the player: stopped at x=%.2f (its box ends at 3.14; want > 3.1): %s" % [
		box_x, "PASS" if box_x > 3.1 else "FAIL"])
	var bay: Dictionary = get_node("WorldPass").stats.get("mill_bay", {}) if has_node("WorldPass") else {}
	print("TEST mill receiving bay: %s: %s" % [bay, "PASS" if bay.get("tyre_triangles_cut", 0) > 0 and bay.get("bumpers", 0) == 2 else "FAIL"])
	# Up a curb from the road onto the sidewalk.
	player.global_position = Vector3(10.0, -0.5, 13.0)
	await _walk(player, 0.0, 3.5)
	print("TEST curb: from the road to y=%.2f at z=%.1f (sidewalk is -0.40, fence at 8.4)" % [
		player.global_position.y, player.global_position.z])
	# Onto a neighbour's porch (16 Ashgrove Street) and against its closed door.
	player.global_position = Vector3(19.4, -0.4, 7.5)
	await _walk(player, 0.0, 6.0)
	print("TEST neighbour porch: y=%.2f at z=%.1f (deck is -0.02, door at -0.2)" % [
		player.global_position.y, player.global_position.z])
	# Along Ashgrove to the east end.
	player.global_position = Vector3(30.0, -0.5, 14.2)
	await _walk(player, -PI / 2.0, 6.0)
	print("TEST east end, crown from 32.5 and trunk at 34.8, stop %.1f" % player.global_position.x)
	player.global_position = Vector3(-24.0, -0.5, 14.2)
	await _walk(player, PI / 2.0, 6.0)
	print("TEST Ashgrove west past the old barricade at x=-29, reached %.2f: %s" % [
		player.global_position.x, "PASS" if player.global_position.x < -30.4 else "FAIL"])
	await _fallen_tree_checks(player)
	await _camera_checks(player)
	await ErrorCatcher.quit_quietly(get_tree())     # no footstep left playing at exit


## The fallen tree at the east end (scripts/world/fallen_tree.gd): walking
## east along each line across it, the player stops where the tree is first
## in the way, both ends of the trunk and the crown on L9's fence included,
## not before (nothing unseen) and not after (nothing walked through). Then
## the camera, swung round the player at both ends, must not end up inside
## the branches.
func _fallen_tree_checks(player: CharacterBody3D) -> void:
	var stump := find_child("fallen_tree_stump", true, false) as Node3D
	# [lane, z, start x]: the north sidewalk's run starts past the
	# mailbox_7 (x 31.8), which is solid and stands in that lane
	for lane: Array in [["north sidewalk", 8.95, 32.4], ["road", 11.6, 25.0], ["road centre", 14.2, 25.0], ["road", 16.6, 25.0],
			["south sidewalk", 19.0, 25.0], ["lawn by the stump", 20.4, 25.0]]:
		var z: float = lane[1]
		# where the first thing in the way is, by the tree's own geometry
		var first := 38.5 - 0.1                     # the edge fence
		for p: Vector3 in FallenTree.low_points:
			if absf(p.z - z) < 0.3 and p.x > 25.0:
				first = minf(first, p.x)
		if stump and absf(stump.global_position.z - z) < 0.36 + 0.3:
			first = minf(first, stump.global_position.x - sqrt(maxf(0.0, pow(0.36 + 0.28, 2) - pow(stump.global_position.z - z, 2))) + 0.28)
		var want := first - 0.28
		player.global_position = Vector3(lane[2], 0.2, z)
		player.velocity = Vector3.ZERO
		for i in 20:
			await get_tree().physics_frame
		await _walk(player, -PI / 2.0, 7.0)
		var x := player.global_position.x
		var ok := x <= want + 0.2 and x >= want - 0.7
		print("TEST fallen tree, %s (z %.1f): stopped at x=%.2f, the tree is first in the way at x=%.2f (want %.2f, -0.7..+0.2): %s" % [
			lane[0], z, x, first, want, "PASS" if ok else "FAIL"])
		if not ok:
			print("TEST   blocked by %s" % await _blocker(player))
	# the camera swung round the player beside the butt and by the crown
	var points: PackedVector3Array = []
	var tree := find_child("fallen_tree", true, false) as MeshInstance3D
	if tree:
		for si in tree.mesh.get_surface_count():
			for v: Vector3 in tree.mesh.surface_get_arrays(si)[Mesh.ARRAY_VERTEX]:
				points.append(tree.global_transform * v)
	var inside := 0
	var tried := 0
	for spot: Vector3 in [Vector3(34.6, 0.2, 19.6), Vector3(33.2, 0.2, 13.0), Vector3(33.5, 0.2, 9.3)]:
		player.global_position = spot
		player.velocity = Vector3.ZERO
		for i in 20:
			await get_tree().physics_frame
		for k in 12:
			for pitch: float in [0.0, -0.35]:
				player.look_at_angles(TAU * k / 12.0, pitch)
				for i in 8:
					await get_tree().process_frame
				var cam := get_viewport().get_camera_3d()
				tried += 1
				var near := INF
				for p in points:
					near = minf(near, p.distance_squared_to(cam.global_position))
				if near < 0.09 * 0.09:
					inside += 1
	print("TEST fallen tree, camera swung round the player at the butt, the road and the crown: inside the branches %d of %d views (want 0): %s" % [
		inside, tried, "PASS" if inside == 0 else "FAIL"])


## Movement follows the camera, not the body; aiming turns the body to the camera.
func _camera_checks(player: CharacterBody3D) -> void:
	# The body faces south (+Z); the camera is turned a quarter turn, so it looks east (+X).
	player.global_position = Vector3(-6.0, -0.5, 14.2)
	player.velocity = Vector3.ZERO
	player.face(PI)
	player.turn_camera(PI / 2.0)
	for i in 10:
		await get_tree().physics_frame
	var start := player.global_position
	Input.action_press("move_forward")
	for i in 120:
		await get_tree().physics_frame
	Input.action_release("move_forward")
	var moved := player.global_position - start
	var moved_yaw := atan2(-moved.x, -moved.z)
	var off := rad_to_deg(absf(angle_difference(moved_yaw, player.view_yaw())))
	var body_off := rad_to_deg(absf(angle_difference(player.body_yaw(), player.view_yaw())))
	print("TEST camera-relative: W with the camera turned 90 deg moved (%.2f, %.2f), %.1f deg off the view (want < 5), body %.1f deg off it (want < 10): %s" % [
		moved.x, moved.z, off, body_off, "PASS" if off < 5.0 and body_off < 10.0 and moved.length() > 2.0 else "FAIL"])
	# W+A: diagonally forward-left of the view.
	start = player.global_position
	Input.action_press("move_forward")
	Input.action_press("move_left")
	for i in 90:
		await get_tree().physics_frame
	Input.action_release("move_forward")
	Input.action_release("move_left")
	moved = player.global_position - start
	off = rad_to_deg(angle_difference(player.view_yaw(), atan2(-moved.x, -moved.z)))
	print("TEST W+A: moved %.1f deg left of the view (want 45): %s" % [off, "PASS" if absf(off - 45.0) < 5.0 else "FAIL"])
	# Aiming: the body turns from where it walked to the camera.
	player.face(0.0)
	player.turn_camera(-2.0)
	player.force_aim = true
	for i in 60:
		await get_tree().physics_frame
	body_off = rad_to_deg(absf(angle_difference(player.body_yaw(), player.view_yaw())))
	print("TEST aiming turns the body to the camera: %.1f deg off it (want < 3): %s" % [body_off, "PASS" if body_off < 3.0 else "FAIL"])
	player.force_aim = false
	player.face(0.0)
	await _first_person_checks(player)


## V: first person. The camera sits at the eyes, the head is hidden, the body
## and spine follow the camera, and movement still follows the camera.
func _first_person_checks(player: CharacterBody3D) -> void:
	player.global_position = Vector3(-6.0, -0.5, 14.2)
	player.velocity = Vector3.ZERO
	player.face(PI)
	player.set_first_person(true)
	for i in 30:
		await get_tree().physics_frame
	var rig = player.get("rig")
	var cam: Camera3D = player.camera
	var eye_height := cam.global_position.y - player.global_position.y
	var from_head := 0.0
	if rig:
		var head: int = LeftHandGrip._bone(rig.skeleton, "Head")
		from_head = cam.global_position.distance_to(rig.skeleton.global_transform * rig.skeleton.get_bone_global_pose(head).origin)
	print("TEST first person: camera %.2f m above the feet (want 1.5..1.75), %.2f m from the head bone (want < 0.2): %s" % [
		eye_height, from_head, "PASS" if eye_height > 1.5 and eye_height < 1.75 and from_head < 0.2 else "FAIL"])
	# Turn the camera a quarter turn and walk: the body turns with it at once, and goes the camera's way.
	player.turn_camera(PI / 2.0)
	var start := player.global_position
	Input.action_press("move_forward")
	var sway := 0.0
	for i in 90:
		await get_tree().physics_frame
		if rig and rig.rifle and i > 20:          # the rifle stays on the view's heading through the stride
			var muzzle: Vector3 = rig.rifle.global_transform.basis.z
			sway = maxf(sway, rad_to_deg(absf(angle_difference(atan2(-muzzle.x, -muzzle.z), player.view_yaw()))))
	Input.action_release("move_forward")
	var moved := player.global_position - start
	var off := rad_to_deg(absf(angle_difference(atan2(-moved.x, -moved.z), player.view_yaw())))
	var body_off := rad_to_deg(absf(angle_difference(player.body_yaw(), player.view_yaw())))
	print("TEST first person walk: %.1f deg off the view, body %.1f deg off it, rifle sways up to %.1f deg (want < 3): %s" % [
		off, body_off, sway, "PASS" if off < 5.0 and body_off < 2.0 and sway < 3.0 and moved.length() > 1.5 else "FAIL"])
	# Looking up bends the spine: the rifle's muzzle rises with the camera.
	if rig and rig.rifle:
		var muzzle_level := func() -> float:
			var forward: Vector3 = rig.rifle.global_transform.basis.z.normalized()
			return rad_to_deg(asin(clampf(forward.y, -1.0, 1.0)))
		var level: float = muzzle_level.call()
		player.set("_pivot", player.get("_pivot"))
		(player.get("_pivot") as Node3D).rotation.x = 0.5
		for i in 30:
			await get_tree().physics_frame
		var raised: float = muzzle_level.call()
		print("TEST first person look up 29 deg: muzzle %.1f -> %.1f deg (want it to rise by 15 or more): %s" % [
			level, raised, "PASS" if raised - level > 15.0 else "FAIL"])
	# Aiming in first person: the reticle in the middle of the view, the rifle pointing along it.
	(player.get("_pivot") as Node3D).rotation.x = 0.0
	player.force_aim = true
	for i in 60:
		await get_tree().physics_frame
	# the pose is posed on drawn frames: on a loaded headless run several
	# physics steps can fall in one, so give it drawn frames to settle too
	for i in 60:
		await get_tree().process_frame
	if rig and rig.rifle:
		var cam_forward := -cam.global_transform.basis.z
		var muzzle: Vector3 = rig.rifle.global_transform.basis.z.normalized()
		var to_dot: Vector3 = (rig.reticle_position() - cam.global_position).normalized()
		var muzzle_off := rad_to_deg(cam_forward.angle_to(muzzle))
		var dot_off := rad_to_deg(cam_forward.angle_to(to_dot))
		print("TEST first person aim: reticle %.1f deg from the middle of the view (want < 1), muzzle %.1f deg off the line of sight (want < 4): %s" % [
			dot_off, muzzle_off, "PASS" if dot_off < 1.0 and muzzle_off < 4.0 else "FAIL"])
	player.force_aim = false
	player.set_first_person(false)
	player.face(0.0)


## `-- --world=town --town-perf [--quality=low]`: average FPS, draw calls and
## triangles at the three fixed views, with vsync off.
func _perf() -> void:
	var main := get_parent()
	while not main.get_node_or_null("GameFeel"):
		await get_tree().process_frame
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	for arg in OS.get_cmdline_user_args():
		# --hide=Town or --hide=House/porch_deck,Town/wires: see what a part of the scene costs
		if arg.begins_with("--hide="):
			for path in arg.get_slice("=", 1).split(","):
				var hidden := get_node_or_null(path) as Node3D
				if hidden:
					hidden.visible = false
		elif arg.begins_with("--street-range="):
			for lamp in _street_lights:
				lamp.omni_range = float(arg.get_slice("=", 1))
		elif arg.begins_with("--scale="):
			get_viewport().scaling_3d_scale = float(arg.get_slice("=", 1))
		elif arg == "--no-shadows":
			for light in find_children("*", "Light3D", true, false):
				(light as Light3D).shadow_enabled = false
			_shadow_timer = 1e9
	for n in ["_hud", "_prompt", "player"]:
		var item = main.get(n)
		if item:
			item.visible = false
	for i in 30:
		await get_tree().process_frame
	for view in VIEWS:
		var cam := get_node("cam_preset_" + view) as Camera3D
		cam.make_current()
		for i in 90:
			await get_tree().process_frame
		var started := Time.get_ticks_usec()
		var frames := 150
		var worst := 0.0
		var last := started
		for i in frames:
			await get_tree().process_frame
			var now := Time.get_ticks_usec()
			worst = maxf(worst, (now - last) / 1000.0)
			last = now
		var seconds := (Time.get_ticks_usec() - started) / 1e6
		print("PERF %s %s: %.1f FPS avg (worst frame %.1f ms), render scale %.2f, %d draw calls, %d triangles, %d objects" % [
			main.quality, view, frames / seconds, worst, get_viewport().scaling_3d_scale,
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME),
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME)])
	print("PERF video memory: %.0f MB (textures %.0f MB)" % [
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED) / 1048576.0,
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TEXTURE_MEM_USED) / 1048576.0])
	get_tree().quit()
