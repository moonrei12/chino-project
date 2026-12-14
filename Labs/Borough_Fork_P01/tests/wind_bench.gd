extends "res://tests/run.gd"
func run():
	var tag=OS.get_cmdline_user_args()[0]
	change_scene_to_file("res://fork.tscn")
	await scene_changed
	g=current_scene
	set_meta("recorded_keys",{})
	g.mouse_active=false
	var a=g.get_node("Apex")
	g.tank.transform=Transform3D(a.global_basis,a.to_global(Vector3(-1.,0.,9.1)))
	g.tank.reset_physics_interpolation()
	g._update_camera(1.)
	g.camera.reset_physics_interpolation()
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(),true)
	await ticks(75)
	print("VIEW ",g.view_panel.values," ",root.size)
	await snap(tag+"_view")
	for i in 6:
		var mode=[0,1,2,2,1,0][i]
		a.shop_lights(mode==2,mode==2)
		a.set_wind(mode!=0)
		await ticks(15)
		begin(tag+"_"+["off","wind","both"][mode]+"_"+str(i))
		await ticks(126)
		finish()
	a.set_wind(true)
	a.shop_lights(true,true)
	await ticks(113)
	var at=a.to_global(Vector3(.2,2.,4.05))
	begin(tag+"_gust")
	for i in 187:
		if i%63==9:g.bits.gust(g,at)
		await physics_frame
	finish()
	await ticks(125)
	check("recycled",a.sheets.emitted>7 and g.bits.items.filter(func(p):return p.has("page")).size()<=44,[a.sheets.emitted,g.bits.items.size()])
	check("rest",g.bits.active.size()==0,g.bits.active.size())
	var found={}
	for bin in g.bits.cells.values():
		for p in bin:
			if p.has("page"):found[p.uid]=found.get(p.uid,0)+1
	check("unique",not found.values().has(2) and found.size()+a.sheets.flights.size()==44,[found.size(),a.sheets.flights.size()])
	current_scene.queue_free()
	await process_frame
	await process_frame
	OS.delay_msec(300)
	print("DONE failures=",failures)
	quit(failures)