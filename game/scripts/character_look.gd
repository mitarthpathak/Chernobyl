class_name CharacterLook
extends RefCounted
## The GLB supplies the cut, dye, wear, seam occlusion and UVs. Bind the
## textures once here so the face, hair and shoes can share their existing
## images with the FBX. Keep colour and alpha cutouts in --flat-look too.

const DIR := "res://assets/character/"
const BASE := {
	"skin": "skin_face.png",
	"eyes": "workwear/hazel.png",
	"lashes": "character_2.png",
	"hair": "character_4.png",
	"boots": "character_7.png",
}
const WEAVES := {"canvas": 0.82, "rib": 0.91, "flannel": 0.65, "hide": 0.8, "hardware": 0.16}


static func apply(model: Node, flat := false) -> int:
	var done := 0
	for node in model.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		if mi.mesh == null or mi.name.begins_with("rifle"):
			continue
		for i in mi.mesh.get_surface_count():
			var source := mi.get_active_material(i) as StandardMaterial3D
			if source == null:
				continue
			var m := source.duplicate() as StandardMaterial3D
			if _finish(m, source.resource_name, flat):
				mi.set_surface_override_material(i, m)
				done += 1
	return done


static func _finish(m: StandardMaterial3D, kind: String, flat: bool) -> bool:
	if kind in WEAVES:
		return _weave(m, kind, flat)
	if kind in BASE and m.albedo_texture == null:
		_tex(m, "albedo_texture", BASE[kind])
		m.vertex_color_use_as_albedo = true
		m.vertex_color_is_srgb = true
		if kind in ["hair", "lashes"]:
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS
	if flat:
		return kind in BASE
	match kind:
		"skin":
			_tex(m, "albedo_texture", "skin_face.png")
			_maps(m, "skin_nor.jpg", "skin_rough.jpg", 1.0)
			m.roughness = 0.85
			m.subsurf_scatter_enabled = GraphicsQuality.forward_plus()
			m.subsurf_scatter_strength = 0.35
			m.subsurf_scatter_skin_mode = true
			m.rim_enabled = true
			m.rim = 0.12
			m.rim_tint = 0.6
		"eyes":
			m.roughness = 0.08
			m.metallic_specular = 0.6
			m.clearcoat_enabled = true
			m.clearcoat = 1.0
			m.clearcoat_roughness = 0.03
		"lashes":
			m.roughness = 0.7
		"hair":
			_maps(m, "hair_nor.jpg", "", 0.45)
			m.roughness = 0.62
			m.metallic_specular = 0.22
		"outfit":
			_maps(m, "outfit_nor.jpg", "outfit_rough.jpg", 0.5)
		"boots":
			_maps(m, "boots_nor.jpg", "boots_rough.jpg", 0.7)
		_:
			return false
	return true


static func _weave(m: StandardMaterial3D, kind: String, flat: bool) -> bool:
	var name := "workwear/" + ("hide" if kind == "hardware" else kind)
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	if not _tex(m, "albedo_texture", name + ".png"):
		return false
	if flat:
		return true
	_maps(m, name + "_normal.png", "", WEAVES[kind])
	m.roughness_texture = m.albedo_texture
	m.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_ALPHA
	m.roughness = 1.0
	if kind == "hardware":
		m.metallic = 0.77
		m.roughness = 0.73
	elif kind == "rib":
		m.rim_enabled = true
		m.rim = 0.14
		m.rim_tint = 0.87
	return true


static func _maps(m: StandardMaterial3D, normal: String, rough: String, strength: float) -> void:
	if normal != "" and _tex(m, "normal_texture", normal):
		m.normal_enabled = true
		m.normal_scale = strength
	if rough != "" and _tex(m, "roughness_texture", rough):
		m.roughness = 1.0
		m.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED


static func _tex(m: StandardMaterial3D, property: String, file: String) -> bool:
	if not ResourceLoader.exists(DIR + file):
		return false
	m.set(property, load(DIR + file))
	return true
