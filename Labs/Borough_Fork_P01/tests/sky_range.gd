extends "res://tests/run.gd"
func run():
	var tag=OS.get_cmdline_user_args()[0]
	change_scene_to_file("res://fork.tscn")
	await scene_changed
	g=current_scene
	set_meta("recorded_keys",{})
	g.mouse_active=false
	await ticks(90)
	var start=g.tank.global_transform
	var e=g.env
	var sky=g.street_daylight.sky_material
	print("CURRENT fog=",e.volumetric_fog_enabled," density=",e.volumetric_fog_density," sun scatter=",g.sun.light_volumetric_fog_energy," ambient=",e.ambient_light_color," exposure=",e.tonemap_exposure," grade=",e.adjustment_enabled," fog2=",e.fog_enabled)
	var day=PhysicalSkyMaterial.new()
	day.turbidity=5.6
	day.ground_color=Color("78695a")
	day.rayleigh_coefficient=2.35
	day.use_debanding=true
	e.sky.sky_material=day
	e.ambient_light_sky_contribution=.76
	e.ambient_light_color=Color("94b5e0")
	e.ambient_light_energy=.96
	e.tonemap_exposure=.95
	g.sun.light_color=Color("ffe1be")
	g.sun.light_energy=2.32
	g.sun.light_volumetric_fog_energy=1.48
	e.volumetric_fog_density=.00049
	e.volumetric_fog_albedo=Color("d1dae1")
	e.volumetric_fog_ambient_inject=.2
	e.volumetric_fog_anisotropy=.16
	e.ssil_intensity=1.27
	e.ssil_radius=3.8
	e.ssao_light_affect=.1
	e.ssao_radius=.78
	e.glow_bloom=.006
	var veil=FogVolume.new()
	veil.shape=RenderingServer.FOG_VOLUME_SHAPE_BOX
	veil.size=Vector3(104.,9.,126.)
	veil.position=Vector3(0.,3.7,-8.)
	var air=FogMaterial.new()
	air.density=.0031
	air.albedo=Color("dbd9d2")
	air.edge_fade=.38
	air.height_falloff=.16
	veil.material=air
	g.add_child(veil)
	e.ambient_light_sky_contribution=.62
	e.ambient_light_color=Color("86b0ea")
	g.sun.light_color=Color("ffebd7")
	g.sun.light_angular_distance=1.21
	for mode in ["three","six","ten","cross","west","soft"]:
		day.energy_multiplier={"three":3.,"six":6.,"ten":10.,"cross":4.,"west":4.,"soft":4.}[mode]
		g.sun.rotation_degrees=Vector3(-36.,{"three":21.,"six":21.,"ten":21.,"cross":198.,"west":224.,"soft":13.}[mode],0.)
		if mode=="soft":
			e.volumetric_fog_density=.00044
			g.sun.light_color=Color("ffdfbf")
			g.sun.light_energy=2.47
			e.ambient_light_sky_contribution=.4
			e.ambient_light_energy=1.23
			air.density=.005
		for probe in g.street_daylight.probes:probe.update_mode=ReflectionProbe.UPDATE_ONCE
		for i in 2:
			g.tank.global_transform=start if i==0 else Transform3D(Basis(Vector3.UP,deg_to_rad(g.EAST)),g.point(0,-27.5,g.EAST))
			g.tank.reset_physics_interpolation()
			g._update_camera(1.)
			g.camera.reset_physics_interpolation()
			await ticks(49)
			await snap(tag+"_"+mode+"_"+str(i))
	current_scene.queue_free()
	await process_frame
	await process_frame
	OS.delay_msec(350)
	print("DONE failures=",failures)
	quit(failures)
