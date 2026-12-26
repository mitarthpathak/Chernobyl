class_name TownAtmosphere
extends RefCounted
## Derive the street fill and the horizon from the same interpolated look.
## Both the clock and a camera crossing a threshold can change in one frame.
## Always work from the preset, never from the previous frame's environment.


static func mist(p: LightingPreset) -> float:
	return smoothstep(0.01, 0.07, p.outdoor_distance_fog_density)


static func darkness(p: LightingPreset) -> float:
	return 1.0 - smoothstep(0.24, 0.60, p.sky_horizon_color.g)


static func horizon(p: LightingPreset) -> Color:
	var c := p.outdoor_distance_fog_color
	var gain := lerpf(1.0, 0.92, mist(p))
	return Color(c.r * gain, c.g * gain, c.b * gain)


static func fill(p: LightingPreset) -> Color:
	return p.ambient_color.lerp(p.sky_horizon_color, 0.14 * (1.0 - darkness(p)))


static func energy(p: LightingPreset) -> float:
	# Keep a little more skylight in the pools between sodium lamps.
	return p.outdoor_ambient_energy * lerpf(0.79, 0.95, darkness(p))


static func distance_fog(env: Environment, p: LightingPreset, inside: float) -> void:
	var bank := mist(p)
	var density := p.outdoor_distance_fog_density * lerpf(1.0, 0.88, bank)
	env.fog_density = lerpf(density, p.distance_fog_density, inside)
	env.fog_light_color = horizon(p).lerp(p.distance_fog_color, inside)
	# Let the fog settle below the sills. Do not carry the height term in
	# through a doorway. Forward+ uses the existing fog volumes instead.
	env.fog_height = 0.78
	env.fog_height_density = 0.016 * bank * (1.0 - inside)
	# On GL, toggling sun scatter on the way out compiles another version of
	# every visible material. The sky shader already draws the solar aureole.
	var scatter := 0.14 * p.sky_sun_disc * (1.0 - inside)
	env.fog_sun_scatter = scatter if GraphicsQuality.forward_plus() else 0.0


static func light(env: Environment, p: LightingPreset) -> void:
	env.ambient_light_color = fill(p)
	env.ambient_light_energy = energy(p)
	distance_fog(env, p, 0.0)
	# Direct light still scatters through the bank. Reduce the uniform
	# emission in denser air so lamps and windows can model its depth.
	var bank := mist(p)
	env.volumetric_fog_emission = p.outdoor_volumetric_fog_emission * (1.0 - 0.18 * bank)
	env.volumetric_fog_anisotropy = clampf(
		p.volumetric_fog_anisotropy + 0.085 * p.sky_sun_disc - 0.05 * bank, -0.8, 0.8
	)
