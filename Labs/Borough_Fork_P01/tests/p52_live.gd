extends "res://tests/p14_clock.gd"

var counts=[]
func on_post():
	super.on_post()
	if recording:
		counts.append([post, Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_CANVAS),Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_MESH),Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_SURFACE),Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_DRAW),Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_SPECIALIZATION),Performance.get_monitor(Performance.OBJECT_NODE_COUNT),g.wrecks.size(),g.cover.active,g.tank.position.x,g.tank.position.z,Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)])
func sync_time(tag):
	var a=Time.get_ticks_usec()
	var utc=roundi(Time.get_unix_time_from_system()*1000000.)
	var b=Time.get_ticks_usec()
	print("CLOCK ",tag," ",a," ",utc," ",b)

func run():
	var args=OS.get_cmdline_user_args()
	var profile="probe" in args
	# Launch each comparison in a fresh Godot process to avoid cross-run warming.
	var cases=[args[0].validate_filename()]
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(),true)
	for label in cases:
		root.title="Borough Fork P52 | "+label+" | performance test"
		set_meta("recorded_keys",{})
		var path="res://fork.tscn"
		if label.begins_with("base"):path="res://_qa/p52_prior/fork.tscn"
		if profile:path="res://_qa/p52_trace/fork.tscn"
		var started=Time.get_ticks_usec()
		change_scene_to_file(path)
		await scene_changed
		g=current_scene
		g.mouse_active=false
		g.view_panel.path=g.view_panel.PROFILE
		g.view_panel._load_settings()
		g.view_panel.apply(g.view_panel.saved.duplicate())
		await RenderingServer.frame_post_draw
		var first=Time.get_ticks_usec()
		await RenderingServer.frame_post_draw
		print("LOAD ",label," us scene+first/second ",first-started," ",Time.get_ticks_usec()-first)
		await ticks(120)
		if not profile and label.ends_with("1"):await snap("p52_start_"+label)
		# Let the capture finish before measuring the first simulation step.
		await ticks(36)
		check("warmup retired",not g.has_node("ApexWarmup"))
		print("RUN ",label," ",root.size," camera ",g.view_panel.values," scale ",root.scaling_3d_scale," count ",g.coaches.size()," crowd ",g.crowd.enabled)
		check("setup",g.coaches.size()==18 and not g.crowd.enabled and root.scaling_3d_scale==1.)
		if profile:g.trace52.clear()
		var last_pos=g.tank.position
		var travel=0.
		var peak=0.
		var collisions=0
		var keys=get_meta("recorded_keys")
		sync_time(label)
		counts.clear()
		begin("p52_"+label)
		for i in (465 if profile or "short" in args else 2400):
			var j=i%1200
			keys[KEY_W]=j<370 or (j>=970 and j<1160)
			keys[KEY_SPACE]=(j>=370 and j<470) or (j>=880 and j<970) or j>=1160
			keys[KEY_S]=j>=470 and j<880
			await physics_frame
			var ds=last_pos.distance_to(g.tank.position)
			travel+=ds
			peak=maxf(peak,ds*216.)
			last_pos=g.tank.position
			if not g._clear(g.tank,g.hull_col,g.tank.transform):collisions+=1
		keys.clear()
		sync_time(label)
		finish()
		var perf=FileAccess.open(out+"p52_"+label+".counts",FileAccess.WRITE)
		perf.store_line("time,canvas,mesh,surface,draw,special,node,wreck,cover,x,z,calls")
		for line in counts:perf.store_csv_line(PackedStringArray(line))
		perf.close()
		print("DRIVE ",label," ",travel," ",peak," overlap ",collisions," pos ",g.tank.position)
		check("travel",travel>16. and collisions==0)
		print("DAMAGE ",g.get_node("Apex").mask," piles ",g.get_node("Apex").debris.piles.size())
		if not profile and not "short" in args:check("damage",g.get_node("Apex").mask!=0)
		if profile:
			var csv=FileAccess.open(out+"p52_"+label+".trace",FileAccess.WRITE)
			for line in g.trace52:csv.store_csv_line(PackedStringArray(Array(line)))
			csv.close()
		if not profile and label.ends_with("1"):await snap("p52_"+label)
	remove_meta("recorded_keys")
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(),false)
	physics_frame.disconnect(on_tick)
	process_frame.disconnect(on_frame)
	RenderingServer.frame_pre_draw.disconnect(on_pre)
	RenderingServer.frame_post_draw.disconnect(on_post)
	g=null
	print("DONE failures=",failures)
	if profile or "baseline" in args or "quit_after" in args:
		current_scene.queue_free()
		await process_frame
		await process_frame
		quit(failures)
		return
	change_scene_to_file("res://fork.tscn")
	await scene_changed
	root.title="Borough Fork P52 | 18 vehicles"
	print("PLAY ",current_scene.view_panel.values," cars ",current_scene.coaches.size()," auto ",has_meta("recorded_keys"))