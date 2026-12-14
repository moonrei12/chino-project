extends "res://tests/run.gd"
func run():
	var tag=OS.get_cmdline_user_args()[0]
	var before=tag.ends_with("before")
	change_scene_to_file("res://fork.tscn")
	await scene_changed
	g=current_scene
	g.mouse_active=false
	set_meta("recorded_keys",{})
	var apex=g.get_node("Apex")
	g.tank.transform=Transform3D(Basis(Vector3.UP,deg_to_rad(114.)),apex.to_global(Vector3(2.3,0.,10.6)))
	g.tank.reset_physics_interpolation()
	g._update_camera(1.)
	g.camera.reset_physics_interpolation()
	await ticks(100)
	await snap(tag+"_play")
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(),true)
	begin(tag+"_play")
	await ticks(152)
	finish()
	g.cover.enabled=false
	g.set_process(false)
	g.set_physics_process(false)
	for n in g.get_children():
		if n is CanvasLayer:n.hide()
	g.camera.physics_interpolation_mode=Node.PHYSICS_INTERPOLATION_MODE_OFF
	g.camera.fov=32.
	var aim=g.tank.position*.63+apex.position*.37+Vector3.UP*1.7
	g.camera.global_position=aim+Vector3(2.,15.5,16.2)
	g.camera.look_at(aim)
	await ticks(35)
	await snap(tag+"_corner")
	if before:
		var paint=load("res://assets/tanks/tiger/tiger_finish.tres")
		var orig=paint.shader
		var trial=Shader.new()
		trial.code=orig.code.replace("vec3(0.99, 1.0, 0.975)","vec3(1.0)")
		paint.shader=trial
		await ticks(30)
		await snap(tag+"_bias_off")
		paint.shader=orig
		var sky=g.env.ambient_light_color
		var mix_sky=g.env.ambient_light_sky_contribution
		g.env.ambient_light_sky_contribution=.0
		g.env.ambient_light_color=Color("acacac")
		await ticks(30)
		await snap(tag+"_neutral")
		g.env.ambient_light_color=sky
		g.env.ambient_light_sky_contribution=mix_sky
	for night in [false,true]:
		g._set_night(night)
		g.camera.global_position=g.tank.to_global(Vector3(2.34,3.94,-7.8))
		g.camera.look_at(g.tank.to_global(Vector3(0,1.55,-1.78)))
		g.camera.fov=27.
		await ticks(65)
		await snap(tag+("_night" if night else "_day"))
		if not before:
			for light in g.lights:
				var lens=light.get_parent().get_node("Lens")
				check("lens aligned",light.global_position.distance_to(lens.global_position)<.072)
				check("lens toggle",light.visible==night and lens.material_override.emission_enabled==night)
	g._set_night(false)
	var market=g.get_node("Market")
	g.camera.global_position=market.to_global(Vector3(12.,21.,.95))
	g.camera.look_at(market.to_global(Vector3(0.,7.9,-.51)))
	g.camera.fov=35.
	await ticks(65)
	await snap(tag+"_bronze")
	current_scene.queue_free()
	await process_frame
	await process_frame
	OS.delay_msec(350)
	print("DONE failures=",failures)
	quit(failures)
