extends "res://tests/run.gd"

func run():
	var tag=OS.get_cmdline_user_args()[0]
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(),true)
	change_scene_to_file("res://fork.tscn")
	await scene_changed
	g=current_scene
	g.mouse_active=false
	set_meta("recorded_keys",{})
	await ticks(90)
	var a=g.get_node("Apex")
	g.tank.transform=Transform3D(Basis(Vector3.UP,deg_to_rad(114.)),a.to_global(Vector3(2.3,0.,10.6)))
	g.tank.reset_physics_interpolation()
	g._update_camera(1.)
	g.camera.reset_physics_interpolation()
	await ticks(70)
	check("native",root.scaling_3d_scale==1.0 and root.msaa_3d==Viewport.MSAA_2X and not g.crowd.enabled)
	g._set_night(true)
	await ticks(90)
	print("TEST slots ",g.night_street.street.size()," fixtures ",g.night_street.fixtures.size()," bulbs ",g.night_street.bulbs.size())
	for i in 2:
		g._set_night(true)
		g.sun.light_color=Color("b8ccd9" if i==0 else "c2d0df")
		g.sun.light_energy=.249
		g.env.ambient_light_color=Color("a8b4bb" if i==0 else "a6b3c1")
		g.env.ambient_light_energy=.67
		g.env.adjustment_enabled=true
		g.env.adjustment_saturation=.91 if i==0 else .88
		g.env.adjustment_contrast=.955 if i==0 else .929
		g.env.volumetric_fog_density=.0017
		g.env.volumetric_fog_albedo=Color("aebbc3")
		g.env.volumetric_fog_ambient_inject=.07
		g.env.glow_intensity=.32
		for lamp in g.night_street.street:
			if i==0:
				lamp.light_energy*=1.6
				lamp.spot_angle_attenuation=.9
				lamp.spot_angle=62.
				lamp.light_specular=.63
			else:lamp.light_energy*=.9
		await ticks(70)
		await snap(tag+str(i))
	current_scene.queue_free()
	await process_frame
	await process_frame
	print("DONE failures=",failures)
	quit(failures)
