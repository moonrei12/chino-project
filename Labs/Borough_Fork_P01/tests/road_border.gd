extends "res://tests/run.gd"
func run():
	var tag=OS.get_cmdline_user_args()[0]
	change_scene_to_file("res://fork.tscn")
	await scene_changed
	g=current_scene
	g.mouse_active=false
	set_meta("recorded_keys",{})
	g.tank.transform=Transform3D(Basis(Vector3.UP,deg_to_rad(g.EAST)),g.point(-1.,-12.,g.EAST))
	g.tank.reset_physics_interpolation()
	g._update_camera(1.)
	g.camera.reset_physics_interpolation()
	await ticks(90)
	var road=g.roadbed
	road.pattern_rng.seed=782334
	var at=g.point(3.45,-18.,g.EAST)
	for offset in [-2.94,0.,2.94]:
		var p=at+g.point(0,offset,g.EAST)
		check("dent",road.dent(p))
		check("depth",road.height_at(p)<-.18,road.height_at(p))
	await ticks(36)
	await snap(tag+"_game")
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(),true)
	begin(tag+"_street")
	await ticks(145)
	finish()
	g.cover.enabled=false
	g.set_process(false)
	g.set_physics_process(false)
	for n in g.get_children():
		if n is CanvasLayer:n.hide()
	g.camera.physics_interpolation_mode=Node.PHYSICS_INTERPOLATION_MODE_OFF
	g.camera.global_position=at+Vector3(-2.,14.,8.)
	g.camera.look_at(at)
	g.camera.fov=33.
	await ticks(35)
	await snap(tag+"_bus")
	var test_site=g.point(1.54,14.,g.APPROACH)
	check("wet patch",road.dent(test_site))
	g.camera.global_position=test_site+Vector3(.71,9.,8.)
	g.camera.look_at(test_site)
	await ticks(40)
	await snap(tag+"_wet")
	current_scene.queue_free()
	await process_frame
	await process_frame
	OS.delay_msec(350)
	print("DONE failures=",failures)
	quit(failures)
