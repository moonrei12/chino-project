extends "res://tests/p22_drive.gd"

func run():
	if "contact_review" not in OS.get_cmdline_user_args():
		await super.run()
		return
	var tag=OS.get_cmdline_user_args()[0]
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(),true)
	change_scene_to_file("res://fork.tscn")
	await scene_changed
	g=current_scene
	g.mouse_active=false
	set_meta("recorded_keys",{})
	var fx=g.fixture_damage
	await ticks(45)
	g._set_night(true)
	await ticks(165)
	print("RUN ",RenderingServer.get_video_adapter_name()," ",OS.get_processor_name()," ",root.size," ",root.scaling_3d_scale," ",g.view_panel.values)
	await snap(tag+"_lit")
	await ticks(26)
	begin(tag+"_lit")
	await ticks(255)
	finish()
	begin(tag+"_breaking")
	var done=0
	for i in 260:
		if i<fx.sockets.size():
			var f=fx.sockets[i]
			if not f.dead:
				fx.strike(f,3)
				done+=1
		await physics_frame
	finish()
	check("lamp_budget",fx.pending.is_empty() and fx.failures==fx.sockets.size(),[done,fx.failures])
	await ticks(45)
	begin(tag+"_dark")
	await ticks(255)
	finish()
	await snap(tag+"_dark")
	current_scene.queue_free()
	await process_frame
	await process_frame
	print("DONE failures=",failures)
	quit(failures)
