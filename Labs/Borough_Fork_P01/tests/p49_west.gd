extends "res://tests/p14_clock.gd"
func run():
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(),true)
	set_meta("recorded_keys",{})
	for stage in ["taxi","empty","final"]:
		change_scene_to_file("res://fork.tscn" if stage=="final" else "res://_qa/p49_"+stage+".tscn")
		await scene_changed
		g=current_scene
		g.mouse_active=false
		g.view_panel.path=g.view_panel.PROFILE
		g.view_panel._load_settings()
		g.view_panel.apply(g.view_panel.saved.duplicate())
		await ticks(20)
		var west=g.point(-4.36,-28.,g.WEST)
		var count=0
		for c in g.coaches:
			if c.p.node.get_meta("crush_type")=="cab":
				count+=1
				check("position",c.p.origin.distance_to(west)<.1)
		check("cab_"+stage,count==int(stage=="taxi") and g.coaches.size()==18+count,[count,g.coaches.size()])
		check("fixtures_"+stage,g.fixture_damage.sockets.size()==296+5*count,g.fixture_damage.sockets.size())
		g.tank.transform=Transform3D(Basis(Vector3.UP,deg_to_rad(g.WEST)),g.point(0.,-27.,g.WEST))
		g.tank.reset_physics_interpolation()
		g._update_camera(1.)
		g.camera.reset_physics_interpolation()
		await ticks(70)
		var q=PhysicsRayQueryParameters3D.create(west+Vector3.UP*3.,west+Vector3.UP*.3,1|32)
		var hit=g.get_world_3d().direct_space_state.intersect_ray(q)
		check("collider_"+stage,hit.is_empty()==(stage!="taxi"))
		begin("p49west_"+stage)
		for j in 150:await process_frame
		finish()
		await snap("p49west_"+stage)
		if stage=="final":
			g._set_night(true)
			await ticks(40)
			await snap("p49west_night")
	current_scene.queue_free()
	await process_frame
	await process_frame
	print("DONE failures=",failures)
	quit(failures)
