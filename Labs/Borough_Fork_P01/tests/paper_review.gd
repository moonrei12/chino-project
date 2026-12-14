extends "res://tests/run.gd"
func run():
	var tag=OS.get_cmdline_user_args()[0]
	change_scene_to_file("res://fork.tscn")
	await scene_changed
	g=current_scene
	g.mouse_active=false
	set_meta("recorded_keys",{})
	var apex=g.get_node("Apex")
	g.tank.transform=Transform3D(Basis(Vector3.UP,deg_to_rad(114.)),apex.to_global(Vector3(2.3,0.,10.6)))
	g.tank.reset_physics_interpolation()
	g._update_camera(1.)
	g.camera.reset_physics_interpolation()
	await ticks(100)
	await snap(tag+"_play")
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(),true)
	begin(tag+"_play")
	await ticks(152)
	finish()
	g.cover.enabled=false
	g.set_process(false)
	g.set_physics_process(false)
	for n in g.get_children():
		if n is CanvasLayer:n.hide()
	g.camera.physics_interpolation_mode=Node.PHYSICS_INTERPOLATION_MODE_OFF
	g.camera.fov=32.
	var aim=g.tank.position*.63+apex.position*.37+Vector3.UP*1.7
	g.camera.global_position=aim+Vector3(2.,15.5,16.2)
	g.camera.look_at(aim)
	await ticks(35)
	await snap(tag+"_corner")
	var pages=g.get_node("LooseNotices").multimesh
	check("paper batch",pages.instance_count==44)
	var focus=apex.to_global(Vector3(0.,.1,3.16))
	for night in [false,true]:
		g._set_night(night)
		g.camera.global_position=focus+Vector3(1.5,4.6,4.75)
		g.camera.look_at(focus)
		g.camera.fov=31.
		await ticks(48)
		await snap(tag+("_paper_night" if night else "_paper"))
		var sill=apex.to_global(Vector3(0.,5.82,1.9))
		g.camera.global_position=sill+apex.global_basis*Vector3(1.2,2.5,7.75)
		g.camera.look_at(sill)
		await ticks(15)
		await snap(tag+("_sill_night" if night else "_sill"))
	current_scene.queue_free()
	await process_frame
	await process_frame
	OS.delay_msec(350)
	print("DONE failures=",failures)
	quit(failures)
