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
	await ticks(61)
	check("anchor",a.hem_local.y>4.7 and abs(a.hem_local.x)<.12,a.hem_local)
	var anchor=a.to_global(a.hem_local)
	var axis=a.global_basis.z
	for impact in [false,true]:
		var r=g.blast.OUTER if impact else g.bits.GUST_RANGE
		g.scene_fx.emit_at(g,anchor+axis*(r+.12),-axis,impact)
		check("out of range",a.cloth_pulses.is_empty())
		g.scene_fx.emit_at(g,anchor+axis*(r-.75),-axis,impact)
		await ticks(11)
		var edge=a.cloth_force.x
		check("edge",edge>0. and edge<.13,edge)
		await ticks(105)
		g.scene_fx.emit_at(g,anchor+axis*1.7-Vector3.UP*3.,-axis,impact)
		await ticks(11)
		check("near",a.cloth_force.x>.4,a.cloth_force)
		await snap(tag+("_impact" if impact else "_launch"))
		await ticks(105)
		check("rest",a.cloth_pulses.is_empty() and a.cloth_force==Vector4.ZERO)
	g.set_process(false)
	g.set_physics_process(false)
	g.scene_fx.clear()
	g.tank.hide()
	for n in g.get_children():
		if n is CanvasLayer:n.hide()
	g.camera.physics_interpolation_mode=Node.PHYSICS_INTERPOLATION_MODE_OFF
	g.camera.global_position=a.to_global(Vector3(.95,6.42,6.42))
	g.camera.look_at(a.to_global(Vector3(0,5.37,2.05)))
	await ticks(12)
	for frame in 120:
		if frame==15 or frame==23:
			g.scene_fx.emit_at(g,anchor+axis*1.2-a.global_basis.x*.79,-axis,frame==23)
			g.scene_fx.clear()
		if frame in [12,25,35,80]:await snap(tag+"_"+str(frame))
		await RenderingServer.frame_post_draw
		var im=root.get_texture().get_image().get_region(Rect2i(518,136,884,808))
		im.save_jpg(out+tag+"%03d.jpg"%frame,.94)
		await physics_frame
	for i in 9:a.window_gust(anchor,8.,true)
	await ticks(10)
	check("bounded",a.cloth_pulses.size()==4 and a.cloth_force.x<=.811,a.cloth_force)
	a.set_wind(false)
	check("disable",a.cloth_pulses.is_empty() and a.cloth_force==Vector4.ZERO)
	current_scene.queue_free()
	await process_frame
	await process_frame
	OS.delay_msec(300)
	print("DONE failures=",failures)
	quit(failures)
