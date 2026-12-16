extends "res://tests/run.gd"

func run():
	var road=preload("res://scripts/roadbed.gd").new()
	var rng=RandomNumberGenerator.new()
	rng.seed=4823
	var error=0.
	for j in 160000:
		var p=Vector3(rng.randf_range(-56.,56.),0.,rng.randf_range(-112.,112.))
		if j>=80000:
			p=Vector3((road.FORK_HALF.x+rng.randf_range(-.4,.4))*(-1 if j%2 else 1),0.,rng.randf_range(-23.,62.)).rotated(Vector3.UP,deg_to_rad(38.5))
		error=maxf(error,absf(road.paving_height(p)-.09*smoothstep(-.13,.28,-road.edge(p))))
	check("paving 160000",error<.000001,error)
	road.free()
	set_meta("recorded_keys",{})
	change_scene_to_file("res://fork.tscn")
	await scene_changed
	g=current_scene
	await ticks(20)
	g.set_physics_process(false)
	var max_delta=0.
	var n=0
	var contact=0
	var old_goal=0.
	for i in 360:
		var yaw=rng.randf_range(-PI,PI)
		g.tank.transform=Transform3D(Basis(Vector3.UP,yaw),g.point(rng.randf_range(-9.,9.),rng.randf_range(-18.,39.)))
		g.suspension.align(g)
		for b in g.suspension.bodies:
			var pt=g.tank.transform*b.base
			old_goal=maxf(old_goal,absf(b.support_y-g._support_height(pt)))
		for j in 11:
			var p=g.tank.position+g.tank.basis.z*((j-5)*.52)
			for side in 2:
				var h=g._support_height(p+g.tank.basis.x*(1.38 if side else -1.38))
				max_delta=maxf(max_delta,absf(h-g.suspension.pads[side*11+j].support_y))
				if h>.001:contact+=1
				n+=1
	check("pads",max_delta<.00001 and contact>0,[n,contact,max_delta])
	check("goals",old_goal<.00001,old_goal)
	current_scene.queue_free()
	await process_frame
	await process_frame
	print("DONE failures=",failures)
	quit(failures)
