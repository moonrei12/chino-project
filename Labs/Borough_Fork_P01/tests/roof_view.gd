extends "res://tests/run.gd"
func run():
	var args=OS.get_cmdline_user_args()
	var tag=args[0]
	change_scene_to_file("res://fork.tscn")
	await scene_changed
	g=current_scene
	set_meta("recorded_keys",{})
	g.mouse_active=false
	var a=g.get_node("Apex")
	var f=g.facades.faces[a.facade_ids[1]]
	var centre=f.bays[4].at-f.n*6.65
	g.tank.transform=Transform3D(Basis(Vector3.UP,atan2(-f.n.x,-f.n.z)),centre)
	g.tank.reset_physics_interpolation()
	g._update_camera(1.)
	g.camera.reset_physics_interpolation()
	await ticks(92)
	print("VIEW ",g.view_panel.values," ",root.size)
	await snap(tag+"_play")
	if "bench" in args:
		RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(),true)
		await ticks(50)
		for i in 2:
			begin(tag+"_"+str(i))
			await ticks(150)
			finish()
	g.set_process(false)
	g.set_physics_process(false)
	g.tank.hide()
	for n in g.get_children():
		if n is CanvasLayer:n.hide()
	g.camera.physics_interpolation_mode=Node.PHYSICS_INTERPOLATION_MODE_OFF
	for v in [["roof",Vector3(13,25,-7),Vector3(3.8,10.95,-8.),35.],["stack",Vector3(8,16.7,1.8),Vector3(2.12,11.7,-3.3),34.],["wide",Vector3(9,26,12),Vector3(0,10,-6),44.],["eave",Vector3(-11,17,-1),Vector3(-4.,9.95,-5),33.]]:
		g.camera.fov=v[3]
		g.camera.global_position=a.to_global(v[1])
		g.camera.look_at(a.to_global(v[2]))
		await ticks(8)
		await snap(tag+"_"+v[0])
	current_scene.queue_free()
	await process_frame
	await process_frame
	OS.delay_msec(300)
	print("DONE failures=",failures)
	quit(failures)
