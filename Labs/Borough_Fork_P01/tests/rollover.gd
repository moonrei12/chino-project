extends "res://tests/run.gd"

func run():
	set_meta("recorded_keys",{})
	set_meta("breakthrough",false)
	for code in [17,18,10]:
		set_meta("lab_course",code)
		change_scene_to_file("res://main.tscn")
		await scene_changed
		g=current_scene
		g.mouse_active=false
		g.diagnostic=false
		g.crowd.toggle()
		g.inspect_side=true
		g._update_camera(1.)
		g.camera.reset_physics_interpolation()
		g.turret.rotation.y=0.
		g.pan_target=0.
		for layer in g.get_children():
			if layer is CanvasLayer: layer.hide()
		var p=Vector3(0,0,24.8 if code==17 else (31. if code==18 else 36.))
		place(p,0,0)
		g._update_camera(1.)
		g.camera.reset_physics_interpolation()
		if code!=17:
			var eye=Camera3D.new()
			g.add_child(eye)
			eye.position=Vector3(6.8,6.7,24.4) if code==18 else Vector3(8.3,7.3,28.)
			eye.look_at(Vector3(0,1.35,20.5) if code==18 else Vector3(0,2.7,24.))
			eye.fov=54.
			eye.current=true
		await ticks(18)
		key(KEY_W)
		if code==10:
			await ticks(365)
			key(KEY_W,false)
			var tree
			for item in g.props:
				if item.kind=="tree" and absf(item.origin.x)<1.: tree=item
			check("tree complete",tree.hit and tree.fall.rest and g.tank.position.z<18.,g.tank.position)
			continue
		if code==18:
			await ticks(362)
			var c=g.coaches[0]
			var stop=g.tank.position
			await ticks(34)
			check("bus push",c.slides>.15 and c.events==1 and c.damage>.01 and g.tank.position.distance_to(stop)<.002 and g.stance.top==0. and g.wrecks.is_empty() and g.tank.position.z-c.p.origin.z>8.25,[g.tank.position,c.p.origin,c.slides,c.damage,c.p.profile.peak])
			key(KEY_W,false)
			key(KEY_S)
			await ticks(125)
			key(KEY_S,false)
			check("release",g.tank.position.z>stop.z+1.,g.tank.position.z)
			continue
		var up=0.
		var dip=0.
		var crest=0.
		var order=0
		var worst=0.
		for i in 490:
			await physics_frame
			var y=g.tank_mesh.position.y
			var pitch=g.tank_mesh.rotation.x
			var roll=g.tank_mesh.rotation.z
			up=maxf(up,pitch)
			dip=minf(dip,pitch)
			crest=maxf(y,crest)
			worst=minf(worst,y-2.36*absf(sin(pitch))-1.34*absf(sin(roll)))
			if order==0 and pitch>.084: order=1
			if order==1 and y>.38 and absf(pitch)<.065: order=2
			if order==2 and pitch<-.074: order=3
			if order==3 and y<.025 and absf(pitch)<.025: order=4
			if order==4 and i>275: break
		key(KEY_W,false)
		check("ride "+str(code),order==4 and worst>-.03,[order,rad_to_deg(up),rad_to_deg(dip),crest,worst])
		await ticks(14)
	current_scene.queue_free()
	await process_frame
	OS.delay_msec(300)
	await process_frame
	print("DONE failures=",failures)
	quit(failures)
