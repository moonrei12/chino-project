extends "res://tests/p14_clock.gd"

# Compare two clean runs in the same window. Enter skips directly to play.
func run():
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(),true)
	var tracing="profile" in OS.get_cmdline_user_args()
	var rounds=["old1","new1","new2","old2","new3","old3"] if not tracing else ["new4","old4","old5","new5"]
	for stage in rounds:
		set_meta("recorded_keys",{})
		root.title="Borough Fork P50  |  "+stage+"  |  ENTER to skip to play"
		var old=stage.begins_with("old")
		var path="res://_qa/p50_prior/fork.tscn" if old else "res://fork.tscn"
		if tracing:path="res://_qa/p50_prior/trace.tscn" if old else "res://_qa/p50.tscn"
		change_scene_to_file(path)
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
		if tracing:g.t48.clear()
		begin("p50_"+stage)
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
		check("route",absf(distance-15.23413)<.005 and overlap==0)
		if tracing:
			var csv=FileAccess.open(out+"p50_"+stage+".trace",FileAccess.WRITE)
			for line in g.t48:csv.store_csv_line(PackedStringArray(Array(line)))
			csv.close()
		elif stage.ends_with("1"):await snap("p50_"+stage)
	remove_meta("recorded_keys")
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(),false)
	physics_frame.disconnect(on_tick)
	process_frame.disconnect(on_frame)
	RenderingServer.frame_pre_draw.disconnect(on_pre)
	RenderingServer.frame_post_draw.disconnect(on_post)
	if tracing or "quit_after" in OS.get_cmdline_user_args():
		current_scene.queue_free()
		await process_frame
		await process_frame
		print("DONE failures=",failures)
		quit(failures)
		return
	g=null
	change_scene_to_file("res://fork.tscn")
	await scene_changed
	root.title="Borough Fork P50 | 18 vehicles"
	print("PLAY ",current_scene.view_panel.values," cars ",current_scene.coaches.size()," auto ",has_meta("recorded_keys"))
