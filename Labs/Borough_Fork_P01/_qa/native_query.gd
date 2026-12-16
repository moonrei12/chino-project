extends SceneTree
func _initialize():
	for m in RenderingServer.get_method_list():
		if m.name in ["environment_set_ssil_quality","environment_set_ssao_quality","environment_set_ssr_roughness_quality","directional_soft_shadow_filter_set_quality","environment_set_volumetric_fog_volume_size","environment_set_glow_bicubic_upscale","environment_set_glow_high_quality"]:
			print(m.name," ",m.args.map(func(x):return x.name))
	for p in ProjectSettings.get_property_list():
		if p.name.begins_with("rendering/") and ("ssil" in p.name or "ssao" in p.name or "ssr" in p.name or "soft_shadow" in p.name or "volumetric_fog" in p.name or "glow" in p.name):
			print(p.name," ",ProjectSettings.get_setting(p.name))
	quit()