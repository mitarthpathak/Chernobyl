class_name CarLooks
extends RefCounted
## What the cars of the town are made of: paint, chrome, rubber, glass, plates,
## lettering and lamps, by the names the materials have in projects/07-traffic.
## Everything here is shared between cars, except the lamps: each car has its own,
## because they go on and off.

const DIR := "res://assets/cars/"
const NOISE := "res://assets/town/textures/gen/grime_mask.png"
const PLATES := "res://assets/town/textures/plates%s.png"
const LIVERIES := "res://assets/cars/liveries.png"

# metal, roughness, clear coat, flake, dirt
const SURFACES := {
	"paint": [0.25, 0.42, 0.85, 1.0, 0.75], "chrome": [1.0, 0.14, 0.0, 0.0, 0.6], "black": [0.0, 0.62, 0.0, 0.0, 0.8],
	"gap": [0.0, 0.95, 0.0, 0.0, 0.0], "under": [0.1, 0.9, 0.0, 0.0, 1.0], "cloth": [0.0, 0.95, 0.0, 0.0, 0.0],
	"dash": [0.0, 0.75, 0.0, 0.0, 0.1], "tyre": [0.0, 0.88, 0.0, 0.0, 0.9], "steel": [0.75, 0.42, 0.0, 0.0, 0.8],
	"rubber": [0.0, 0.85, 0.0, 0.0, 0.7], "deck": [0.55, 0.58, 0.0, 0.0, 1.0], "yellow": [0.1, 0.55, 0.0, 0.0, 0.7],
	"white": [0.0, 0.5, 0.2, 0.0, 0.4], "lining": [0.0, 0.62, 0.0, 0.0, 0.35], "red": [0.0, 0.4, 0.4, 0.0, 0.2],
	"mirror": [1.0, 0.03, 0.0, 0.0, 0.15],
}
const TINTS := {
	"chrome": Color(0.72, 0.72, 0.72), "black": Color(0.05, 0.05, 0.052), "gap": Color(0.012, 0.012, 0.012), "under": Color(0.06, 0.055, 0.05),
	"cloth": Color(0.23, 0.23, 0.25), "dash": Color(0.12, 0.12, 0.13), "tyre": Color(0.055, 0.053, 0.05), "steel": Color(0.52, 0.52, 0.51),
	"rubber": Color(0.035, 0.035, 0.036), "deck": Color(0.20, 0.195, 0.19), "yellow": Color(0.72, 0.44, 0.03),
	"white": Color(0.74, 0.74, 0.71), "lining": Color(0.33, 0.40, 0.33), "red": Color(0.46, 0.02, 0.018),
	"mirror": Color(0.80, 0.82, 0.83),
}
## A second colour: which parts of the body have it (car_body.gdshader), and the colour.
const TWO_TONE := {
	"cruiser": [1, Color(0.80, 0.80, 0.77), 1.02, -1.10, 0.83],            # doors and roof of the police car
	"mill": [2, Color(0.60, 0.55, 0.41), 1.545, 0.0, 0.0],                  # the bus from the windows up
}
const LAMPS := {                     # colour of the lens, and of the light through it
	"lens": [Color(0.80, 0.83, 0.85, 0.24), Color(1.0, 0.88, 0.66)], "bulb": [Color(0.93, 0.91, 0.85), Color(1.0, 0.86, 0.62)],
	"tail": [Color(0.33, 0.012, 0.012), Color(1.0, 0.03, 0.02)], "amber": [Color(0.72, 0.25, 0.02), Color(1.0, 0.42, 0.04)],
	"reverse": [Color(0.72, 0.72, 0.69), Color(1.0, 0.95, 0.85)], "beacon": [Color(0.66, 0.27, 0.02), Color(1.0, 0.45, 0.05)],
	"red": [Color(0.42, 0.015, 0.02), Color(1.0, 0.03, 0.03)], "blue": [Color(0.015, 0.04, 0.42), Color(0.05, 0.16, 1.0)],
}

static var _shared := {}


static func forget() -> void:
	_shared.clear()


## What throws the shadow of a whole mesh, as one surface. A body has some twenty, and every
## lamp and every stretch of sunlight would draw each of them again for the same shadow.
static func shade(mesh: Mesh) -> Mesh:
	var key := "shade %d" % mesh.get_instance_id()
	if not _shared.has(key):
		var at := PackedVector3Array()
		var normals := PackedVector3Array()
		var corners := PackedInt32Array()
		for s in mesh.get_surface_count():
			if String(mesh.surface_get_material(s).resource_name) in ["glass", "lens"]:
				continue
			var a := mesh.surface_get_arrays(s)
			var index: PackedInt32Array = a[Mesh.ARRAY_INDEX]
			var first := at.size()
			for i in index.size():
				index[i] += first
			at.append_array(a[Mesh.ARRAY_VERTEX])
			normals.append_array(a[Mesh.ARRAY_NORMAL])
			corners.append_array(index)
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = at
		arrays[Mesh.ARRAY_NORMAL] = normals
		arrays[Mesh.ARRAY_INDEX] = corners
		var plain := StandardMaterial3D.new()
		plain.resource_name = "shade"
		var made := ImporterMesh.new()
		made.add_surface(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, plain, "shade")
		made.generate_lods(25.0, 60.0, [])                    # simpler from far off, as the model itself is
		_shared[key] = [made.get_mesh(), mesh]                # (the model stays loaded, so its id stays its own)
	return _shared[key][0]


## `two` is a key of TWO_TONE, `rust` 0..1 for a car that has stood for years.
static func surface(part: String, tint: Color, dirt: float, two := "", rust := 0.0) -> ShaderMaterial:
	var key := "%s %s %.2f %s %.2f" % [part, tint.to_html(), dirt, two, rust]
	if not _shared.has(key):
		var m := ShaderMaterial.new()
		m.shader = load("res://scripts/life/car_body.gdshader")
		var s: Array = SURFACES[part]
		m.set_shader_parameter("tint", tint)
		m.set_shader_parameter("metal", s[0])
		m.set_shader_parameter("rough", s[1])
		m.set_shader_parameter("coat", float(s[2]) * (1.0 - 0.8 * rust))
		m.set_shader_parameter("flake", s[3])
		m.set_shader_parameter("dirt", float(s[4]) * dirt)
		m.set_shader_parameter("rust", rust)
		if TWO_TONE.has(two):
			var t: Array = TWO_TONE[two]
			m.set_shader_parameter("second", t[0])
			m.set_shader_parameter("tint2", t[1])
			m.set_shader_parameter("belt", t[2])
			m.set_shader_parameter("doors", Vector2(t[3], t[4]))
		m.set_shader_parameter("noise_tex", load(NOISE))
		_shared[key] = m
	return _shared[key]


static func glass() -> StandardMaterial3D:
	if not _shared.has("glass"):
		var m := StandardMaterial3D.new()
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.albedo_color = Color(0.05, 0.065, 0.06, 0.34)
		m.metallic_specular = 0.6
		m.roughness = 0.06
		_shared["glass"] = m
	return _shared["glass"]


static func plate(number: int) -> StandardMaterial3D:
	var key := "plate %d" % number
	if not _shared.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_texture = load(PLATES % "")
		m.normal_enabled = true
		m.normal_texture = load(PLATES % "_nor")
		m.roughness = 0.45
		m.uv1_scale = Vector3(0.5, 0.5, 1.0)
		m.uv1_offset = Vector3(0.5 * (number % 2), 0.5 * floorf(number / 2.0), 0.0)
		_shared[key] = m
	return _shared[key]


## Painted letters, a couple of millimetres off the panel.
static func lettering() -> StandardMaterial3D:
	if not _shared.has("sign"):
		var m := StandardMaterial3D.new()
		m.albedo_texture = load(LIVERIES)
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.roughness = 0.5
		_shared["sign"] = m
	return _shared["sign"]


## One of LAMPS, dark. The car that has it turns it up with glow().
static func lamp(what: String) -> Material:
	if not what in ["lens", "bulb", "gauge"]:
		var moulded := ShaderMaterial.new()
		moulded.shader = load("res://scripts/life/car_lamp.gdshader")
		moulded.set_shader_parameter("lens", LAMPS[what][0])
		moulded.set_shader_parameter("light", LAMPS[what][1])
		return moulded
	var m := StandardMaterial3D.new()
	m.roughness = 0.12
	m.metallic_specular = 0.6
	m.emission_enabled = true
	m.emission_energy_multiplier = 0.0
	if what == "gauge":
		# dials and the roller blind of the bus: printed, with a bulb behind
		m.albedo_texture = load(LIVERIES)
		m.emission_texture = load(LIVERIES)
		m.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
		m.emission = Color(0.95, 0.80, 0.50)
		m.roughness = 0.35
		return m
	m.albedo_color = LAMPS[what][0]
	m.emission = LAMPS[what][1]
	if what == "lens":
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return m


static func glow(lamp_material: Material, energy: float) -> void:
	if lamp_material is ShaderMaterial:
		(lamp_material as ShaderMaterial).set_shader_parameter("energy", energy)
	else:
		(lamp_material as StandardMaterial3D).emission_energy_multiplier = energy
