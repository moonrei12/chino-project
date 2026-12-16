extends "res://tests/run.gd"

func run():
	var tag=OS.get_cmdline_user_args()[0]
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(),true)
	change_scene_to_file("res://fork.tscn")
	await scene_changed
	g=current_scene
	g.mouse_active=false
	set_meta("recorded_keys",{})
	await ticks(90)
	var a=g.get_node("Apex")
	g.tank.transform=Transform3D(Basis(Vector3.UP,deg_to_rad(114.)),a.to_global(Vector3(2.3,0.,10.6)))
	g.tank.reset_physics_interpolation()
	g._update_camera(1.)
	g.camera.reset_physics_interpolation()
	await ticks(70)
	check("native",root.scaling_3d_scale==1.0 and root.msaa_3d==Viewport.MSAA_2X and not g.crowd.enabled)
	var system=g.terrace_shadows
	for night in [false,true]:
		if night:g._set_night(true)
		await ticks(80)
		var sleeping=system.blocks.filter(func(b):return b.sleeping)
		print("TEST ",night," ",sleeping.size()," / ",system.blocks.size())
		check("active",sleeping.size()>0)
		var totals=[Vector3.ZERO,Vector3.ZERO]
		var wall=[0.,0.]
		for i in 8:
			var active=[0,1,1,0,1,0,0,1][i]
			if not active:system.restore()
			system.warmup=0 if active else 3000
			for j in 18:await process_frame
			begin(tag+("_night_" if night else "_day_")+str(i))
			for j in 146:await process_frame
			finish()
			for r in frames:
				totals[active]+=Vector3(r[1],r[2],r[4])/frames.size()/4.
				wall[active]+=r[0]/frames.size()/4.
		print("GPU ",night," cpu,gpu,calls ",totals," wall ",wall)
	system.warmup=0
	await ticks(5)
	g.flash.shadow_enabled=true
	g.flash.show()
	system.update(g)
	check("extra shadow",system.blocks.all(func(b):return not b.sleeping))
	g.flash.hide()
	system.update(g)
	check("rearmed",system.blocks.any(func(b):return b.sleeping))
	g._set_night(false)
	check("probe refresh",system.blocks.all(func(b):return not b.sleeping))
	var fires=0
	for node in g.get_children():
		if node.get_script()!=preload("res://scripts/row_frontage.gd") or not node.flame:continue
		check("fire active",node.hot.visible and node.is_processing())
		g.facades.open(node.face_id,3,1.5)
		g.facades.open(node.face_id,3,2.5)
		check("fire stopped",not node.hot.visible and not node.is_processing() and not node.flame.visible)
		fires+=1
	check("fire count",fires==2)
	current_scene.queue_free()
	await process_frame
	await process_frame
	print("DONE failures=",failures)
	quit(failures)
