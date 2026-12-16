extends "res://tests/p14_clock.gd"

# Compare two clean runs in the same window. Enter skips directly to play.
func run():
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(),true)
	for stage in ["baseline","updated"]:
		set_meta("recorded_keys",{})
		root.title="Borough Fork P49  |  "+stage+"  |  ENTER to skip to play"
		change_scene_to_file("res://_qa/p49_empty.tscn" if stage=="baseline" else "res://fork.tscn")
		await scene_changed
		g=current_scene
		g.mouse_active=false
		g.view_panel.path=g.view_panel.PROFILE
		g.view_panel._load_settings()
		g.view_panel.apply(g.view_panel.saved.duplicate())
		var skip=false
		for j in 90:
			await physics_frame
			if Input.is_key_pressed(KEY_ENTER):
				skip=true
				break
		if skip:break
		print("RUN ",stage," ",root.size," cam ",g.view_panel.values," scale ",root.scaling_3d_scale," cars ",g.coaches.size()," crowd ",g.crowd.enabled)
		check("fleet",g.coaches.size()==18 and not g.coaches.any(func(c):return c.p.node.get_meta("crush_type")=="cab"))
		var pos=g.tank.position
		var distance=0.
		var peak=0.
		var overlap=0
		begin("p49_live_"+stage)
		key(KEY_W)
		for i in 321:
			await physics_frame
			if Input.is_key_pressed(KEY_ENTER):
				skip=true
				break
			var ds=pos.distance_to(g.tank.position)
			distance+=ds
			peak=maxf(peak,ds*216.)
			pos=g.tank.position
			if not g._clear(g.tank,g.hull_col,g.tank.transform):overlap+=1
		key(KEY_W,false)
		finish()
		print("ROUTE ",stage," distance ",distance," peak ",peak," overlap ",overlap," skip ",skip)
		if skip:break
		await snap("p49_live_"+stage)
	remove_meta("recorded_keys")
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(),false)
	physics_frame.disconnect(on_tick)
	process_frame.disconnect(on_frame)
	RenderingServer.frame_pre_draw.disconnect(on_pre)
	RenderingServer.frame_post_draw.disconnect(on_post)
	g=null
	change_scene_to_file("res://fork.tscn")
	await scene_changed
	root.title="Borough Fork P49 | 18 vehicles"
	print("PLAY ",current_scene.view_panel.values," cars ",current_scene.coaches.size()," auto ",has_meta("recorded_keys"))
