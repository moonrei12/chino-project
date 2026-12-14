extends RefCounted
# London day one. All placements are in the three street axes used by fork.gd.
var probes=[]
var sky_material:ProceduralSkyMaterial
var environment:Environment

func build(g):
	environment=g.env
	sky_material=ProceduralSkyMaterial.new()
	sky_material.sun_angle_max=4.
	sky_material.sun_curve=.105
	environment.sky.sky_material=sky_material
	environment.background_mode=Environment.BG_SKY
	environment.ambient_light_source=Environment.AMBIENT_SOURCE_SKY
	environment.ambient_light_sky_contribution=.47
	environment.reflected_light_source=Environment.REFLECTION_SOURCE_SKY
	environment.tonemap_mode=Environment.TONE_MAPPER_ACES
	environment.tonemap_white=4.7
	environment.ssao_enabled=true
	environment.ssao_radius=.61
	environment.ssao_intensity=2.32
	environment.ssao_power=1.33
	environment.ssao_detail=.76
	environment.ssao_light_affect=.19
	environment.ssil_enabled=true
	environment.ssil_radius=2.4
	environment.ssil_intensity=.84
	environment.ssil_sharpness=.87
	environment.ssil_normal_rejection=.94
	environment.ssr_enabled=true
	environment.ssr_max_steps=48
	environment.ssr_depth_tolerance=.215
	environment.glow_enabled=true
	environment.glow_bloom=.018
	environment.glow_intensity=.315
	environment.volumetric_fog_enabled=true
	environment.volumetric_fog_length=77.
	environment.volumetric_fog_density=.00068
	environment.volumetric_fog_albedo=Color("cac6c2")
	environment.volumetric_fog_anisotropy=.31
	environment.volumetric_fog_temporal_reprojection_enabled=true
	environment.volumetric_fog_temporal_reprojection_amount=.82
	g.sun.directional_shadow_mode=DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	g.sun.directional_shadow_split_1=.235
	g.sun.directional_shadow_split_2=.47
	g.sun.directional_shadow_split_3=.705
	g.sun.directional_shadow_blend_splits=true
	g.sun.shadow_bias=.042
	g.sun.shadow_normal_bias=.85
	g.sun.shadow_blur=.78
	g.sun.light_angular_distance=.72
	if DisplayServer.get_name()!="headless":
		RenderingServer.directional_shadow_atlas_set_size(4096,true)
	for site in [[g.APPROACH,23.,25.2,43.],[g.EAST,-26.,23.,43.],[g.WEST,-26.,21.,43.],[g.SPINE,-3.,28.,19.]]:
		var probe=ReflectionProbe.new()
		probe.name="StreetReflection"
		probe.position=g.point(0,site[1],site[0])+Vector3.UP*6.2
		probe.rotation_degrees.y=site[0]
		probe.size=Vector3(site[2],16.,site[3])
		probe.origin_offset=Vector3(0.,-.75,0.)
		probe.box_projection=true
		probe.enable_shadows=true
		probe.update_mode=ReflectionProbe.UPDATE_ONCE
		probe.ambient_mode=ReflectionProbe.AMBIENT_DISABLED
		probe.max_distance=49.
		probe.intensity=1.17
		g.add_child(probe)
		probes.append(probe)
	set_time(g,g.night)

func set_time(g,night):
	if not environment:return
	var sky=sky_material
	sky.sky_top_color=Color("121c31") if night else Color("6989af")
	sky.sky_horizon_color=Color("354764") if night else Color("e5ded2")
	sky.ground_horizon_color=sky.sky_horizon_color
	sky.ground_bottom_color=Color("161623") if night else Color("665a52")
	sky.sky_energy_multiplier=.53 if night else 1.02
	sky.ground_energy_multiplier=.34 if night else .63
	environment.tonemap_exposure=1.06 if night else .91
	environment.ambient_light_energy=.54 if night else .93
	environment.ambient_light_color=Color("9badd2") if night else Color("d8dfe8")
	g.sun.light_color=Color("a2c0ff") if night else Color("ffe3c4")
	g.sun.light_energy=.235 if night else 1.94
	for probe in probes:
		probe.update_mode=ReflectionProbe.UPDATE_ONCE
