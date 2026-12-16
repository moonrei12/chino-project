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
	var cases=["base","ssr","ssil","ssao","fog","glow","soft","sun","msaa","scale","base2"]
	print("ORIGINAL ",aa," ",quality," ",scale3," ",e.ssr_max_steps," ",angle," ",g.view_panel.values)
	for mode in cases:
		e.ssr_enabled=mode!="ssr"
		e.ssil_enabled=mode!="ssil"
		e.ssao_enabled=mode!="ssao"
		e.volumetric_fog_enabled=mode!="fog"
		e.glow_enabled=mode!="glow"
		sun.light_angular_distance=0. if mode=="soft" else angle
		sun.shadow_enabled=mode!="sun"
		root.msaa_3d=Viewport.MSAA_DISABLED if mode=="msaa" else aa
		root.scaling_3d_scale=.9 if mode=="scale" else scale3
		for i in 42:await process_frame
		var label=tag+"_"+mode
		begin(label)
		for i in 160:await process_frame
		finish()
		print("RESULT ",mode," frames ",frames.size()," msaa ",root.msaa_3d," scale ",root.scaling_3d_scale)
		if mode in ["base","soft","scale","msaa"]:await snap(label)
	check("fixed",g.tank.position.distance_to(at)<.03 and not g.crowd.enabled)
	current_scene.queue_free()
	await process_frame
	await process_frame
	OS.delay_msec(320)
	print("DONE failures=",failures)
	quit(failures)
