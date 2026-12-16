extends "res://tests/p14_clock.gd"

# Passive probe for the ordinary interactive launch. Keep input, camera and sound live.
func run():
	change_scene_to_file("res://fork.tscn")
	await scene_changed
	g=current_scene
	root.title="Borough Fork P47 | 19 vehicles"
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(),true)
	for j in 120:await process_frame
	var origin=g.tank.position
	print("LIVE ",root.size," ",g.view_panel.values," ",root.scaling_3d_scale," msaa ",root.msaa_3d," cars ",g.coaches.size()," crowd ",g.crowd.enabled," vsync ",DisplayServer.window_get_vsync_mode())
	begin("p47_live")
	for j in 600:
		await process_frame
		if not is_instance_valid(g) or current_scene!=g:
			recording=false
			break
	if recording:
		finish()
		print("LIVE END ",root.size," move ",origin.distance_to(g.tank.position)," camera ",g.view_panel.values)
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(),false)
	physics_frame.disconnect(on_tick)
	process_frame.disconnect(on_frame)
	RenderingServer.frame_pre_draw.disconnect(on_pre)
	RenderingServer.frame_post_draw.disconnect(on_post)
