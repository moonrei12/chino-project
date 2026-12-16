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
	var cases=["base","fsr75","fsr80","fsr85","base2","fsr80b","base3"]
	print("ORIGINAL ",aa," ",quality," ",scale3," ",e.ssr_max_steps," ",angle," ",g.view_panel.values)
	for mode in cases:
		var trim=not mode.begins_with("base")
		var fsr=mode.begins_with("fsr")
		e.ssr_max_steps=28 if trim else 48
		sun.directional_shadow_mode=DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS if trim else DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
		sun.directional_shadow_split_1=.50 if trim else .235
		root.scaling_3d_mode=Viewport.SCALING_3D_MODE_FSR if fsr else Viewport.SCALING_3D_MODE_BILINEAR
		root.scaling_3d_scale=float(mode.substr(3,2))*.01 if fsr else scale3
		for i in 74:await process_frame
		var label=tag+"_"+mode
		begin(label)
		for i in 360:await process_frame
		finish()
		print("RESULT ",mode," frames ",frames.size()," msaa ",root.msaa_3d," scale ",root.scaling_3d_scale," fsr ",root.scaling_3d_mode)
		await snap(label)
	check("fixed",g.tank.position.distance_to(at)<.03 and not g.crowd.enabled)
	current_scene.queue_free()
	await process_frame
	await process_frame
	OS.delay_msec(320)
	print("DONE failures=",failures)
	quit(failures)
