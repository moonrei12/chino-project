extends "res://tests/run.gd"
func run():
	var tag=OS.get_cmdline_user_args()[0]
	change_scene_to_file("res://fork.tscn")
	await scene_changed
	g=current_scene
	set_meta("recorded_keys",{})
	g.mouse_active=false
	await ticks(14)
	var a=g.get_node("Apex")
	g.set_process(false)
	g.set_physics_process(false)
	g.tank.hide()
	for n in g.get_children():
		if n is CanvasLayer:n.hide()
	g.camera.physics_interpolation_mode=Node.PHYSICS_INTERPOLATION_MODE_OFF
	var id=a.facade_ids[0]
	for t in [["light",.87],["hit",1.92],["deep",3.]]:
		g.facades.open(id,0,t[1])
		await ticks(110)
		for shot in [["lower",Vector3(-2.,2.36,8.95),Vector3(0.,1.94,1.82)],["high",Vector3(-3.2,7.8,9.),Vector3(0.,1.89,1.6)],["edge",Vector3(5.2,3.41,6.9),Vector3(0.,2.64,1.7)]]:
			g.camera.global_position=a.to_global(shot[1])
			g.camera.look_at(a.to_global(shot[2]))
			await ticks(4)
			await snap(tag+"_"+t[0]+"_"+shot[0])
		if "short" in OS.get_cmdline_user_args():break
	check("returns",a.mask==515,a.mask)
	current_scene.queue_free()
	await process_frame
	await process_frame
	OS.delay_msec(300)
	print("DONE failures=",failures)
	quit(failures)