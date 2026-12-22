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
	"m_ground_path": ["aggregate", Vector2(0.53, 0.53), 0.84],
	"m_metal_painted": ["enamel", Vector2(0.71, 0.71), 0.77],
}


static func architecture(m: BaseMaterial3D) -> bool:
	if not ARCHITECTURE.has(m.resource_name):
		return false
	var data: Array = ARCHITECTURE[m.resource_name]
	var repeat: Vector2 = data[1]
	m.uv1_scale = Vector3(repeat.x, repeat.y, 1.0)
	bind_maps(m, data[0], data[2])
	return true


static func bind_maps(m: BaseMaterial3D, key: String, depth: float) -> void:
	var path := DIRECTORY + key
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	m.albedo_texture = load(path + ".png")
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
