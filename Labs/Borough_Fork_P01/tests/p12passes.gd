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
	var cases=["base","ao_reflect","ao","reflect","none","ao_fx","none2","base2"]
	print("ORIGINAL ",aa," ",quality," ",scale3," ",e.ssr_max_steps," ",angle," ",g.view_panel.values," ",DisplayServer.window_get_vsync_mode()," ",Engine.max_fps," ",OS.low_processor_usage_mode)
	for mode in cases:
		var base=mode.begins_with("base")
		e.ssr_enabled=base or "reflect" in mode
		e.ssil_enabled=base
		e.ssao_enabled=base or "ao" in mode
		e.ssr_max_steps=48 if base else 28
		sun.directional_shadow_mode=DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS if base else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
		sun.directional_shadow_split_1=.235 if base else .50
		root.msaa_3d=Viewport.MSAA_DISABLED if mode=="ao_fx" else aa
		for i in 65:await process_frame
		var label=tag+"_"+mode
		begin(label)
		for i in 180:await process_frame
		finish()
		print("RESULT ",mode," ",root.size," ",root.scaling_3d_scale," ",root.msaa_3d," ",root.screen_space_aa)
		check("native",root.size==Vector2i(1920,1080) and root.scaling_3d_scale==1.0 and root.texture_mipmap_bias==0.0)
		await snap(label)

	check("fixed",g.tank.position.distance_to(at)<.03 and not g.crowd.enabled)
	current_scene.queue_free()
	await process_frame
	await process_frame
	OS.delay_msec(320)
	print("DONE failures=",failures)
	quit(failures)
