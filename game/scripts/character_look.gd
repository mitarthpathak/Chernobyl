class_name CharacterLook
extends RefCounted
## The character's materials, finished (CharacterRig calls apply() once the
## model is in): the FBX from Mixamo brings only base colours, so every
## surface came in flat, with no normal map and a roughness of 1.0. The maps
## are MakeHuman's own (projects/03-character/textures, copied in by
## projects/03-character/face_detail.py), on the same UV layout:
##
##   skin    stubble on the face (skin_face.png), normal and roughness maps,
##           light scattering under the skin, a soft sheen at grazing angles
##   eyes    wet: smooth, with a clear coat
##   lashes  a little less matte (their soft blended edges are kept)
##   hair    a gentle normal map and a little sheen
##   outfit and boots: normal and roughness maps

const DIR := "res://assets/character/"


static func apply(model: Node) -> int:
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
			if _finish(m, source.resource_name):
				mi.set_surface_override_material(i, m)
				done += 1
	return done


static func _finish(m: StandardMaterial3D, kind: String) -> bool:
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
			m.roughness = 0.7          # the brows and lashes keep their soft blended edges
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
