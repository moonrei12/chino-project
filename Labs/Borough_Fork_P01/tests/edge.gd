extends "res://tests/run.gd"

func run():
	set_meta("recorded_keys",{})
	set_meta("breakthrough",false)
	change_scene_to_file("res://main.tscn")
	await scene_changed
	g=current_scene
	await ticks(10)
	for p in g.props:
		if p.kind!="car": continue
		var b=Basis(Vector3.UP,p.yaw)
		place(p.origin+b.z*(p.length+3.45),p.yaw,10)
		key(KEY_W)
		var hard=false
		for i in 180:
			await physics_frame
			if g.measured<.01 and p.hit:
				var c=KinematicCollision3D.new()
				if g.tank.test_move(g.tank.transform,-b.z*.05,c):
					var obj=c.get_collider()
					hard=obj is StaticBody3D and obj.collision_layer & 1 != 0
					print("stop ",i," ",g.tank.position," ",g.stop_normal," ",obj.get_path()," ",obj.collision_layer," ",c.get_position())
				break
		key(KEY_W,false)
		check("original lane",hard and p.profile.all_flat and g.crush_count==1,[p.origin,p.profile.all_flat,g.crush_count,g.measured])
		break
	current_scene.queue_free()
	await process_frame
	OS.delay_msec(350)
	await process_frame
	print("DONE failures=",failures)
	quit(failures)
