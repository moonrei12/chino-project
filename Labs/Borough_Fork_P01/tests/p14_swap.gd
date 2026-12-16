extends "res://tests/p14_clock.gd"

# Diagnostic overrides are confined to this SceneTree. Game files and user settings are unchanged.
func run():
	var tag=OS.get_cmdline_user_args()[0]
	print("RUN ",Engine.get_version_info().string," ",RenderingServer.get_current_rendering_method()," ",RenderingServer.get_video_adapter_name()," ",root.size," ",OS.get_processor_name())
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(),true)
	change_scene_to_file("res://fork.tscn")
	await scene_changed
	g=current_scene
	g.mouse_active=false
	set_meta("recorded_keys",{})
	var a=g.get_node("Apex")
	g.tank.transform=Transform3D(Basis(Vector3.UP,deg_to_rad(114.)),a.to_global(Vector3(2.3,0.,10.6)))
	g.tank.reset_physics_interpolation()
	g._update_camera(1.)
	g.camera.reset_physics_interpolation()
	var at=g.tank.position
	for i in 130:
		RenderingServer.force_draw(true,1./60.)
		await process_frame
	var e=g.env
	var sun=g.sun
	var aa=root.msaa_3d
	var quality=root.screen_space_aa
	var scale3=root.scaling_3d_scale
	var angle=sun.light_angular_distance
	print("ORIGINAL ",root.size," ",aa," ",quality," ",scale3)
	for mode in ["show","noswap","freeze","show2","noswap2"]:
		var swap=not mode.begins_with("noswap")
		g.process_mode=Node.PROCESS_MODE_DISABLED if mode=="freeze" else Node.PROCESS_MODE_INHERIT
		for j in 30:
			RenderingServer.force_draw(swap,1./60.)
			await process_frame
		begin(tag+"_"+mode)
		var total_us=0
		for j in 170:
			var us=Time.get_ticks_usec()
			RenderingServer.force_draw(swap,1./60.)
			total_us+=Time.get_ticks_usec()-us
			await process_frame
		finish()
		print("RESULT ",mode," avg draw ms ",total_us/170000.," size ",root.size," calls ",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
		root.get_texture().get_image().save_png(out+tag+"_"+mode+".png")
	check("fixed",g.tank.position.distance_to(at)<.03 and not g.crowd.enabled)
	current_scene.queue_free()
	await process_frame
	await process_frame
	print("DONE failures=",failures)
	quit(failures)
