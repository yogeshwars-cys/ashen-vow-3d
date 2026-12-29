## What the Low, Medium and High settings really change.
class_name Quality
extends Object


static func apply(tree: SceneTree) -> void:
	var q := int(Game.settings.get("quality", 1))
	var vp := tree.root
	vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR2
	vp.scaling_3d_scale = [0.59, 0.75, 1.0][q]
	vp.positional_shadow_atlas_size = [1024, 2048, 4096][q]
	RenderingServer.directional_shadow_atlas_set_size([1024, 2048, 4096][q], true)
	RenderingServer.environment_set_volumetric_fog_volume_size([48, 64, 96][q], [32, 64, 64][q])
	for we: WorldEnvironment in tree.root.find_children("*", "WorldEnvironment", true, false):
		var e := we.environment
		if not we.has_meta(&"fog"):
			we.set_meta(&"fog", e.volumetric_fog_enabled)
		e.volumetric_fog_enabled = we.get_meta(&"fog") and q > 0
		e.ssao_enabled = q > 0
		e.ssil_enabled = q > 1
		e.ssr_enabled = q > 1
