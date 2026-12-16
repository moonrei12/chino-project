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
	var s=g.surface_hits
	var stock=s.stock
	await ticks(140)
	print("RUN ",RenderingServer.get_video_adapter_name()," ",OS.get_processor_name()," ",root.size," ",root.scaling_3d_scale," ",g.view_panel.values)
	begin(tag+"_lit")
	await ticks(245)
	finish()
	var points=[]
	for pair in [[0,0],[2,0],[1,7],[2,2],[1,5],[2,3],[1,4],[2,5],[2,7]]:
		var f=g.facades.faces[pair[0]]
		var at=f.bays[pair[1]].at+f.t*(.315 if pair[0]==0 else .173)+Vector3.UP*1.28
		points.append([at-f.n*2.,f.n])
	begin(tag+"_breaking")
	var cpu=0
	var hits=0
	var work=0
	for i in 270:
		if i%7==0:
			var t=Time.get_ticks_usec()
			var pair=points[(i/21)%points.size()]
			var origin=pair[0]
			var dir=pair[1]
			var solid=g.flights.trace(g,origin,dir,4.,0.,false)
			var p=s.aux_contact(solid,origin,solid.point)
			fx.aux_splash(origin,p,not solid.wall.is_empty())
			cpu+=Time.get_ticks_usec()-t
			hits+=1
		work+=stock.active
		await physics_frame
	finish()
	print("LOAD shots ",hits," mean_us ",float(cpu)/hits," mean_pieces ",float(work)/270.," bursts ",stock.bursts," peak ",stock.peak," lamps ",fx.by_cause)
	check("cap",stock.peak==216 and stock.bursts>=10)
	await ticks(325)
	check("reclaimed",stock.active==0 and not stock.is_processing())
	begin(tag+"_dark")
	await ticks(245)
	finish()
	current_scene.queue_free()
	await process_frame
	await process_frame
	print("DONE failures=",failures)
	quit(failures)