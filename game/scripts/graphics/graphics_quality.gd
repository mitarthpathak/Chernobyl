class_name GraphicsQuality
extends RefCounted

const LEVELS := ["low", "medium", "high", "ultra"]


static func forward_plus() -> bool:
	return RenderingServer.get_current_rendering_method() == "forward_plus"


static func advanced(level: String) -> bool:
	return level in ["high", "ultra"] and forward_plus()
