extends "res://tests/run.gd"

func run():
	var control=[]
	for k in [0,-1,1]:
		if has_meta("recorded_keys"):remove_meta("recorded_keys")
		change_scene_to_file("res://_qa/p50_prior/fork.tscn")
		await scene_changed
		g=current_scene
		g.mouse_active=false
		set_meta("recorded_keys",{})
		await ticks(24)
		if k==0:
			for arm in [[g.APPROACH,24.,15.],[g.WEST,-26.,12.],[g.EAST,-26.,13.5]]:
				var width=0.
				for side in [-1,1]:
					var low=0.
					var high=8.5
					for attempt in 14:
						var mid=(low+high)*.5
						var at=g.point(mid*side,arm[1],arm[0])
						var ray=PhysicsRayQueryParameters3D.create(at+Vector3.UP,at-Vector3.UP,4096)
						var result=g.get_world_3d().direct_space_state.intersect_ray(ray)
						if result and result.collider.has_meta("walkway"):high=mid
						else:low=mid
					width+=low
					var boundary=g.point(arm[2]*.5*side,arm[1],arm[0])
					check("surface_mask",absf(g.roadbed.edge(boundary))<.001)
				check("width_"+str(arm[0]),absf(width-arm[2])<.03,width)
		var t=g.tank
		t.transform=Transform3D(Basis(Vector3.UP,deg_to_rad(g.APPROACH-7.*k)),g.point((g.WIDTHS.x-2.7)*k,33))
		t.reset_physics_interpolation()
		await ticks(8)
		var overlap=0
		var worst=1.
		var travelled=0.
		var before=t.position
		var crossing=0
		var edge_top=0.
		var keys=get_meta("recorded_keys")
		keys[KEY_W]=true
		for i in 290:
			await physics_frame
			var p=t.position
			var advance=before.distance_to(p)
			travelled+=advance
			before=p
			if not g._clear(t,g.hull_col,t.transform):overlap+=1
			if k==0:
				control.append(advance)
			elif i>60:
				worst=minf(worst,advance/control[i])
				var side=p+t.basis.x*k*1.55
				if g.roadbed.paving_height(side)>.086:
					crossing+=1
					var query=PhysicsRayQueryParameters3D.create(side+Vector3.UP,side-Vector3.UP,4096)
					var hit=g.get_world_3d().direct_space_state.intersect_ray(query)
					if hit and hit.collider.has_meta("walkway"):edge_top=maxf(edge_top,hit.position.y)
		keys.clear()
		print("TRAVEL curb ",k," dist ",travelled," min relative ",worst," curb ticks ",crossing," height ",edge_top," overlap ",overlap)
		check("side"+str(k),overlap==0 and travelled>14. and (k==0 or (worst>.99 and crossing>30 and absf(edge_top-.09)<.01)))
	var old=current_scene.get_instance_id()
	key(KEY_R)
	await physics_frame
	key(KEY_R,false)
	for i in 80:
		await process_frame
		if current_scene and current_scene.get_instance_id()!=old:break
	await ticks(10)
	g=current_scene
	check("reset",g!=null and g.get_instance_id()!=old and g.tank.position.distance_to(g.point(0,19))<.01 and is_equal_approx(g.camera.fov,g.view_panel.fov))
	current_scene.queue_free()
	await process_frame
	await process_frame
	OS.delay_msec(300)
	print("DONE failures=",failures)
	quit(failures)
