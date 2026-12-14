extends "res://tests/run.gd"
func run():
	change_scene_to_file("res://fork.tscn")
	await scene_changed
	g=current_scene
	set_meta("recorded_keys",{})
	g.mouse_active=false
	var a=g.get_node("Apex")
	var f=g.facades.faces[a.facade_ids[1]]
	var p=f.bays[5].at
	g.tank.transform=Transform3D(Basis(Vector3.UP,atan2(-f.n.x,-f.n.z)),p-f.n*6.6)
	g.tank.reset_physics_interpolation()
	g._update_camera(1.)
	g.camera.reset_physics_interpolation()
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(),true)
	await ticks(65)
	print("CAM ",g.view_panel.values,root.size)
	begin("fx_live")
	for i in 300:
		if i in [14,79,149]:
			var bay=f.bays[{14:6,79:4,149:5}[i]]
			var q=bay.at+Vector3.UP*1.8
			var hit=g.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(q-f.n,q+f.n*3.1,g.WALL))
			check("face",hit and hit.collider==bay.body)
			if hit:g.facades.burst({"point":hit.position,"wall":hit,"dir":f.n})
		await physics_frame
	finish()
	check("three",g.facades.fall.serial==3 and a.upper_broken==28,[g.facades.fall.serial,a.upper_broken])
	await ticks(68)
	check("idle",not g.facades.fall.is_processing())
	await snap("fx_live_settled")
	current_scene.queue_free()
	await process_frame
	await process_frame
	OS.delay_msec(300)
	print("DONE failures=",failures)
	quit(failures)