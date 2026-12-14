extends "res://tests/run.gd"
func run():
	var tag=OS.get_cmdline_user_args()[0]
	change_scene_to_file("res://fork.tscn")
	await scene_changed
	g=current_scene
	set_meta("recorded_keys",{})
	g.mouse_active=false
	await ticks(80)
	var start=g.tank.global_transform
	var shop
	for n in g.get_children():
		if n.get_script()==preload("res://scripts/row_frontage.gd") and n.blaze and n.position.x>0:shop=n
	for v in [[-36.,21.],[-32.,-7.],[-36.,-121.],[-35.,154.],[-39.,48.]]:
		g.sun.rotation_degrees=Vector3(v[0],v[1],0)
		for probe in g.street_daylight.probes:probe.update_mode=ReflectionProbe.UPDATE_ONCE
		for i in 2:
			g.tank.transform=start if i==0 else Transform3D(Basis(Vector3.UP,deg_to_rad(g.EAST)),g.point(0,-27.5,g.EAST))
			g.tank.reset_physics_interpolation()
			g._update_camera(1.)
			g.camera.reset_physics_interpolation()
			await ticks(32)
			await snap(tag+"_"+str(int(v[1]))+"_"+str(i))
	current_scene.queue_free()
	await process_frame
	await process_frame
	OS.delay_msec(350)
	quit(failures)