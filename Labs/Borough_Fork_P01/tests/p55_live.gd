extends "res://tests/p14_clock.gd"
# Keep the same fixed-tick input as P52's short drive. Frame time is uncapped.
func run():
	var tag=OS.get_cmdline_user_args()[0].validate_filename()
	var baseline=tag.begins_with("base")
	var label="p55_"+tag
	root.title="Borough Fork P55 | "+tag+" | GPU profile"
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(),true)
	set_meta("recorded_keys",{})
	change_scene_to_file("res://_qa/p55_prior/fork.tscn" if baseline else "res://fork.tscn")
	await scene_changed
	g=current_scene
	g.mouse_active=false
	g.view_panel.path=g.view_panel.PROFILE
	g.view_panel._load_settings()
	g.view_panel.apply(g.view_panel.saved.duplicate())
	await ticks(125)
	check("native",root.scaling_3d_scale==1.0 and root.msaa_3d==Viewport.MSAA_2X and root.size==Vector2i(1920,1080))
	check("setup",g.coaches.size()==18 and not g.crowd.enabled and not g.has_node("ApexWarmup"))
	print("RUN ",tag," camera ",g.view_panel.values," GPU ",RenderingServer.get_video_adapter_name()," CPU ",OS.get_processor_name()," mode ",RenderingServer.get_current_rendering_method()," AA ",root.msaa_3d," ",root.screen_space_aa)
	print("Cached normal ",ResourceLoader.has_cached("res://assets/southwark/asphalt_normal.png")," combined ",ResourceLoader.has_cached("res://assets/borough/AsphaltSurface.res"))
	if tag.ends_with("1"):await snap("p55_start_"+tag)
	await ticks(36)
	var keys=get_meta("recorded_keys")
	var last=g.tank.position
	var travel=0.
	var collisions=0
	begin(label)
	for i in 465:
		keys[KEY_W]=i<370
		keys[KEY_SPACE]=i>=370
		await physics_frame
		travel+=last.distance_to(g.tank.position)
		last=g.tank.position
		if not g._clear(g.tank,g.hull_col,g.tank.transform):collisions+=1
	print("CLOCK ",tag," ",Time.get_ticks_usec())
	keys.clear()
	finish()
	print("DRIVE ",tag," ",travel," overlap ",collisions," pos ",g.tank.position)
	check("travel",absf(travel-26.061119)<.01 and collisions==0)
	if tag.ends_with("1"):await snap(label)
	current_scene.queue_free()
	await process_frame
	await process_frame
	print("DONE failures=",failures)
	quit(failures)
