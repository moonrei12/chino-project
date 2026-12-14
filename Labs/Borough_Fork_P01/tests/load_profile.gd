extends "res://tests/run.gd"
func run():
	set_meta("recorded_keys",{})
	set_meta("breakthrough",false)
	change_scene_to_file("res://main.tscn")
	await scene_changed
	g=current_scene
	for k in [KEY_F7]:
		await tap(k)
		await ticks(10)
		g=current_scene
		var bus=k==KEY_F8
		place(Vector3(0,0,15+(5.3 if bus else 2.285)+3.04),0,.43)
		key(KEY_W)
		var floor_v=20.
		var transitions=0
		var peak=0.
		for i in 260:
			await physics_frame
			floor_v=minf(g.measured,floor_v)
			peak=maxf(peak,g.tank_mesh.position.y)
			if g.wrecks.size() and transitions==0:
				var profile=g.wrecks[0].profile
				var obj=profile.parts[0]
				var last=profile.depth.size()-1
				if obj.get_blend_shape_value(last)>.15 and obj.get_blend_shape_value(2*last+1)<.05: transitions=i+1
		check("260 ticks moving",floor_v>.4 and g.speed>4,[g.speed,g.tank.position.z,g.burden.active])
		# Long vehicles can still be under the hull at the 260th tick.
		var exit_z=15.-(5.3 if bus else 2.285)-4.
		var frames=260
		while g.tank.position.z>exit_z and frames<500:
			await physics_frame
			floor_v=minf(floor_v,g.measured)
			frames+=1
		key(KEY_W,false)
		check("entire hull clear",g.tank.position.z<=exit_z and g.wrecks[0].profile.all_flat,[frames,g.tank.position.z])
		check("crawl "+str(k),floor_v>.4 and g.burden.count==1 and not g.burden.active and g.speed>4,[floor_v,peak,g.speed,g.burden.count])
		check("roof first",transitions>0,transitions)
		check("suspension",peak>.28 and peak<1.05,peak)
		var profile=g.wrecks[0].profile
		var mesh=profile.parts[0].mesh
		var vertices=mesh.surface_get_arrays(0)[0]
		var basis=mesh.surface_get_blend_shape_arrays(0)
		var min_y=100.
		var max_y=-100.
		var engine=0.
		var mid=0.
		for j in vertices.size():
			var q=vertices[j]
			for shape in basis: q+=shape[0][j]
			if absf(q.x)<.65 and absf(q.z)<.62: mid=maxf(mid,q.y)
			if absf(q.z)>profile.half.z*.51: engine=maxf(engine,q.y)
			max_y=maxf(max_y,q.y)
			min_y=minf(min_y,q.y)
		check("residual height",min_y>=-.04 and max_y>(.91 if bus else .65) and max_y<(1.62 if bus else 1.3),[min_y,mid,engine,max_y])
	current_scene.queue_free()
	await process_frame
	OS.delay_msec(300)
	await process_frame
	print("DONE failures=",failures)
	quit(failures)
