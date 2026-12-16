extends RefCounted
# London day one. All placements are in the three street axes used by fork.gd.
var probes=[]
var sky_material:ProceduralSkyMaterial
var day_sky:PhysicalSkyMaterial
var street_haze:FogVolume
var environment:Environment

func build(g):
	environment=g.env
	sky_material=ProceduralSkyMaterial.new()
	sky_material.sun_angle_max=4.
	sky_material.sun_curve=.105
	sky_material.sky_top_color=Color("262b30")
	sky_material.sky_horizon_color=Color("484846")
	sky_material.ground_horizon_color=sky_material.sky_horizon_color
	sky_material.ground_bottom_color=Color("211e1c")
	sky_material.sky_energy_multiplier=.53
	sky_material.ground_energy_multiplier=.34
	day_sky=PhysicalSkyMaterial.new()
	day_sky.turbidity=5.6
	day_sky.ground_color=Color("78695a")
	day_sky.rayleigh_coefficient=2.35
	day_sky.energy_multiplier=3.85
	day_sky.use_debanding=true
	# Limit extra scattering to street level, below the roofline.
	street_haze=FogVolume.new()
	street_haze.name="StreetHaze"
	street_haze.shape=RenderingServer.FOG_VOLUME_SHAPE_BOX
	street_haze.size=Vector3(104.,9.,126.)
	street_haze.position=Vector3(0.,3.7,-8.)
	var air=FogMaterial.new()
	air.density=.0034
	air.albedo=Color("dbd9d2")
	air.edge_fade=.38
	air.height_falloff=.16
	street_haze.material=air
	g.add_child(street_haze)
	environment.background_mode=Environment.BG_SKY
	environment.ambient_light_source=Environment.AMBIENT_SOURCE_SKY
	environment.reflected_light_source=Environment.REFLECTION_SOURCE_SKY
	environment.tonemap_mode=Environment.TONE_MAPPER_ACES
	environment.tonemap_white=4.7
	environment.ssao_enabled=true
	environment.ssao_radius=.78
	environment.ssao_intensity=2.32
	environment.ssao_power=1.33
	environment.ssao_detail=.76
	environment.ssao_light_affect=.10
	environment.ssil_enabled=true
	environment.ssil_radius=3.8
	environment.ssil_intensity=1.27
	environment.ssil_sharpness=.87
	environment.ssil_normal_rejection=.94
	environment.ssr_enabled=true
	environment.ssr_max_steps=48
	environment.ssr_depth_tolerance=.215
	environment.glow_enabled=true
	environment.glow_intensity=.315
	environment.volumetric_fog_enabled=true
	environment.volumetric_fog_length=77.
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
	environment.sky.sky_material=sky_material if night else day_sky
	street_haze.visible=not night
	environment.tonemap_exposure=1.025 if night else .949
	environment.ambient_light_sky_contribution=.43 if night else .57
	environment.ambient_light_energy=.67 if night else 1.035
	environment.ambient_light_color=Color("a6b3c1") if night else Color("86b0ea")
	environment.volumetric_fog_density=.0017 if night else .00047
	environment.volumetric_fog_albedo=Color("aebbc3") if night else Color("d1dae1")
	environment.volumetric_fog_ambient_inject=.07 if night else .2
	environment.volumetric_fog_anisotropy=.31 if night else .16
	environment.glow_intensity=.32 if night else .315
	environment.adjustment_enabled=night
	environment.adjustment_saturation=.88 if night else 1.
	environment.adjustment_contrast=.941 if night else 1.
	g.night_street.apply(night)
	environment.glow_bloom=.007 if night else .006
	g.sun.rotation_degrees=Vector3(-36.,21.,0.) if night else Vector3(-34.,217.,0.)
	g.sun.light_angular_distance=.72 if night else 1.12
	g.sun.light_color=Color("c2d0df") if night else Color("ffe6c9")
	g.sun.light_energy=.248 if night else 2.4
	g.sun.light_specular=1. if night else .72
	g.sun.light_volumetric_fog_energy=1. if night else 1.48
	for probe in probes:
		probe.update_mode=ReflectionProbe.UPDATE_ONCE
