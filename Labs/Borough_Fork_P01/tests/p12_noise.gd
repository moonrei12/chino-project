extends "res://tests/run.gd"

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
	await ticks(118)
	var e=g.env
	var sun=g.sun
	var aa=root.msaa_3d
	var quality=root.screen_space_aa
	var scale3=root.scaling_3d_scale
	var angle=sun.light_angular_distance
	var cases=["current","softer","balanced","hard","screens","temporal","current2"]
	var bias=root.texture_mipmap_bias
	var sharp=root.fsr_sharpness
	print("ORIGINAL ",aa," ",quality," ",scale3," ",sharp," ",bias)
	e.ssr_max_steps=28
	sun.directional_shadow_mode=DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_split_1=.50
	for mode in cases:
		e.ssr_enabled=mode!="screens"
		e.ssil_enabled=mode!="screens"
		e.ssao_enabled=mode!="screens"
		sun.light_angular_distance=0.0 if mode=="hard" else angle
		root.scaling_3d_mode=Viewport.SCALING_3D_MODE_FSR2 if mode=="temporal" else Viewport.SCALING_3D_MODE_FSR
		root.scaling_3d_scale=.80
		root.fsr_sharpness=1.55 if mode in ["softer","balanced","temporal"] else sharp
		root.texture_mipmap_bias=.52 if mode=="balanced" else bias
		for i in 64:await process_frame
		var label=tag+"_"+mode
		begin(label)
		for i in 180:await process_frame
		finish()
		print("RESULT ",mode," ",root.size," ",root.fsr_sharpness," ",root.texture_mipmap_bias)
		await snap(label)
		for i in 6:await process_frame
		await snap(label+"_again")

	check("fixed",g.tank.position.distance_to(at)<.03 and not g.crowd.enabled)
	current_scene.queue_free()
	await process_frame
	await process_frame
	OS.delay_msec(320)
	print("DONE failures=",failures)
	quit(failures)
