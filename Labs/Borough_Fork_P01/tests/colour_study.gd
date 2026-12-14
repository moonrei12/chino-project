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
	for mode in ["current","no_fog","dense","cool","soft"]:
		e.volumetric_fog_enabled=mode!="no_fog"
		e.volumetric_fog_density=.004 if mode=="dense" else .00068
		if mode in ["cool","soft"]:
			var cool=mode=="cool"
			sky.sky_top_color=Color("5079ac") if cool else Color("567ead")
			sky.sky_horizon_color=Color("adc9e7") if cool else Color("c0cfde")
			sky.ground_bottom_color=Color("554b45")
			e.ambient_light_sky_contribution=.36
			e.ambient_light_color=Color("96b9e5") if cool else Color("a7c4e6")
			e.ambient_light_energy=1.13 if cool else 1.02
			e.tonemap_exposure=.96
			g.sun.light_color=Color("ffdfb3") if cool else Color("ffe0bb")
			g.sun.light_energy=2.36 if cool else 2.19
			g.sun.light_volumetric_fog_energy=2.3
			e.volumetric_fog_density=.00128
			e.volumetric_fog_albedo=Color("dbdee1")
			e.volumetric_fog_ambient_inject=.23
			e.volumetric_fog_anisotropy=.14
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
