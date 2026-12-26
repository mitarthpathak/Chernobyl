class_name SurfacePlates
extends RefCounted
## A colour photograph, its tangent normal and one linear occlusion/roughness
## map travel together. Set the repeat for the mesh that actually uses it.
## Existing vertex paint, light masks, batching and face culling stay intact.

const DIRECTORY := "res://assets/finishes/"
# Plate, UV scale, normal strength. One siding tile covers nine whole laps.
# The kit UVs use 1/10 per lap, the original house random multiples of 1/16.
const ARCHITECTURE := {
	"siding": ["sill", Vector2(1.60, 10.0 / 9.0), 0.54],
	"trim": ["eggshell", Vector2(2.5, 2.5), 0.56],
	"door": ["eggshell", Vector2(1.54, 1.54), 0.67],
	"porch_deck": ["sheathing", Vector2.ONE, 0.88],
	"wood_weathered": ["sheathing", Vector2.ONE, 0.74],
	"brick": ["kiln", Vector2(1.07, 1.13), 0.84],
	"brick_mill": ["kiln", Vector2(1.51, 1.61), 0.94],
	"roof_shingle": ["shingle", Vector2(1.15, 1.19), 0.7],
	"metal_painted": ["enamel", Vector2.ONE, 0.78],
	"m_ext_clapboard": ["sill", Vector2(1.43, 16.0 / 9.0), 0.64],
	"m_ext_trim": ["eggshell", Vector2(1.36, 1.36), 0.62],
	"m_ext_brick": ["kiln", Vector2(0.76, 0.81), 0.85],
	"m_porch_boards": ["sheathing", Vector2(0.65, 0.65), 0.82],
	"m_roof": ["shingle", Vector2(0.38, 0.4), 0.72],
	"m_metal_painted": ["enamel", Vector2(0.71, 0.71), 0.77],
}
# Metres in one image and relief strength. The same plates are already
# resident when the player approaches a streamed house.
const ROOM_PLATES := {
	"duck": [0.47, 0.74],
	"rosehip": [1.36, 0.35],
	"pinstripe": [1.16, 0.38],
	"oak": [1.74, 0.72],
	"porcelain": [0.86, 0.65],
	"limewash": [2.0, 0.72],
	"walnut": [0.94, 0.58],
	"eggshell": [0.72, 0.48],
}
# Metres per original UV repeat. The Blender house and the other floors
# use different mesh scales. Three MillKit keys use its own projection.
const ROOMS := {
	"m_wall_living": ["rosehip", 2.5],
	"m_wall_hall": ["rosehip", 2.5],
	"m_wall_landing": ["pinstripe", 2.5],
	"m_wall_bedroom": ["pinstripe", 2.0],
	"m_floor_living": ["oak", 2.03],
	"m_floor_hall": ["oak", 1.99],
	"m_tile_bathroom": ["porcelain", 0.86],
	"m_tile_bathroom_wet": ["porcelain", 0.86],
	"m_floor_bathroom": ["porcelain", 1.5],
	"m_tile_kitchen": ["porcelain", 2.0],
	"m_ceiling": ["limewash", 2.0],
	"m_wall_utility": ["limewash", 2.0],
	"m_wall_bathroom": ["limewash", 2.0],
	"m_wood_stair": ["walnut", 1.0],
	"m_wood_dark": ["walnut", 1.0],
	"m_trim_paint": ["eggshell", 2.0],
	"m_door_paint": ["eggshell", 2.0],
	"dwelling_home_tweed": ["duck", 0.53],
	"dwelling_paper": ["rosehip", 1.0],
	"dwelling_stripe": ["pinstripe", 1.0],
	"dwelling_floor": ["oak", 5.0],
	"dwelling_ceramic": ["porcelain", 1.0],
	"dwelling_plaster": ["limewash", 2.5],
	"dwelling_ceiling": ["limewash", 2.4],
	"dwelling_home_walnut": ["walnut", 1.0],
	"dwelling_white": ["eggshell", 1.0],
}


static func interior(m: BaseMaterial3D) -> bool:
	if not ROOMS.has(m.resource_name):
		return false
	var entry: Array = ROOMS[m.resource_name]
	var plate: Array = ROOM_PLATES[entry[0]]
	var rate: float = entry[1] / plate[0]
	m.uv1_scale = Vector3(rate, rate, 1.0)
	bind_maps(m, entry[0], plate[1])
	if m.resource_name == "m_tile_bathroom_wet":
		m.roughness = 0.73
	return true


static func architecture(m: BaseMaterial3D) -> bool:
	if not ARCHITECTURE.has(m.resource_name):
		return false
	var data: Array = ARCHITECTURE[m.resource_name]
	var repeat: Vector2 = data[1]
	m.uv1_scale = Vector3(repeat.x, repeat.y, 1.0)
	bind_maps(m, data[0], data[2])
	# The original house has no vertex dye on the whitewashed boards.
	# Leave room for a highlight under the porch light and in direct sun.
	if m.resource_name == "m_ext_clapboard":
		m.albedo_color = Color(0.76, 0.79, 0.81)
	elif m.resource_name == "m_ext_trim":
		m.albedo_color = Color(0.87, 0.86, 0.82)
	return true


## Most imported surfaces use Godot's default trilinear sampler. The
## level sets the maximum anisotropy. Opt in here so long oblique strokes
## on old surfaces resolve at the same level as the new finishes.
static func match_filter(m: BaseMaterial3D) -> void:
	if m.texture_filter == BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS:
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC


static func bind_maps(
	m: BaseMaterial3D, key: String, depth: float, source := DIRECTORY
) -> void:
	var path := DIRECTORY + key
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	m.albedo_texture = load(source + key + ".png")
	m.normal_enabled = true
	m.normal_texture = load(path + "_n.png")
	m.normal_scale = depth
	m.roughness = 1.0
	m.metallic = 0.0
	m.ao_enabled = true
	m.ao_light_affect = 0.38
	var surface := load(path + "_orm.png") as Texture2D
	if m is ORMMaterial3D:
		m.orm_texture = surface
	else:
		m.ao_texture = surface
		m.ao_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
		m.roughness_texture = surface
		m.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
		m.metallic_texture = null
