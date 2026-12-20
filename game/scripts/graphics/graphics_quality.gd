class_name GraphicsQuality
extends RefCounted

const LEVELS := ["low", "medium", "high", "ultra"]


static func forward_plus() -> bool:
	return RenderingServer.get_current_rendering_method() == "forward_plus"


## Distance, resolution and texture filtering are available on every renderer.
static func detailed(level: String) -> bool:
	return level in ["high", "ultra"]


## Lighting features such as volumetrics and SDFGI require Forward+.
static func advanced(level: String) -> bool:
	return detailed(level) and forward_plus()


## Set a stable scale once per selection. Repeated dynamic resizing hangs
## older Intel drivers. The street has a larger fill cost than the house.
static func render_scale(level: String, town: bool) -> float:
	if detailed(level):
		return 1.0
	if level == "medium":
		return 0.72 if town else 0.86
	return 0.58 if town else 0.77


static func configure_view(view: Viewport, level: String, edges: String, town: bool) -> void:
	var full := detailed(level)
	var forward := forward_plus()
	var upscale := forward and not full
	view.scaling_3d_scale = render_scale(level, town)
	view.scaling_3d_mode = (
		Viewport.SCALING_3D_MODE_FSR if upscale else Viewport.SCALING_3D_MODE_BILINEAR
	)
	# Forward+ accumulates thin wires and twigs over time. Lower settings
	# can choose faster edge filtering. GL lacks both TAA and SMAA.
	view.use_taa = forward and (full or edges != "smaa")
	var aa := Viewport.SCREEN_SPACE_AA_DISABLED
	var samples := Viewport.MSAA_DISABLED
	if forward:
		if not view.use_taa:
			aa = Viewport.SCREEN_SPACE_AA_SMAA
		if full:
			samples = Viewport.MSAA_4X if level == "ultra" else Viewport.MSAA_2X
	elif level == "ultra":
		samples = Viewport.MSAA_2X
	view.screen_space_aa = aa
	view.msaa_3d = samples
