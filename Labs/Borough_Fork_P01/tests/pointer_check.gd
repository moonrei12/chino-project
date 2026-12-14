extends "res://tests/run.gd"

func run():
	set_meta("recorded_keys",{})
	set_meta("breakthrough",false)
	change_scene_to_file("res://main.tscn")
	await scene_changed
	g=current_scene
	await ticks(8)
	g.set_physics_process(false)
	g.crowd.alive.fill(false)
	place(Vector3(0,0,22))
	g.turret.rotation.y=0.
	g.pan_target=0.
	g.crowd.alive[0]=true
	g.crowd.alive[1]=true
	g.crowd.pos[0]=Vector3(0,0,17)
	g.crowd.pos[1]=Vector3(0,0,-2)
	for mode in [false,true]:
		g.viewpoint=1. if mode else 0.
		g.steep=mode
		g._update_camera(1.)
		g.camera.reset_physics_interpolation()
		await ticks(3)
		for dist in [0.,1.,5.,7.,10.]:
			var target=g.tank.position+Vector3.UP*g.tip_node.to_global(g.tip_offset).y+Vector3.FORWARD*dist
			var ev=InputEventMouseMotion.new()
			ev.device=61
			ev.position=g.camera.unproject_position(target)
			ev.global_position=ev.position
			root.push_input(ev,true)
			g._aim(1./60.)
			var h=g._predict()
			var diff=(g.pointer_uv*root.get_visible_rect().size).distance_to(ev.position)
			check("viewport pointer",diff<.1 and g.mouse_active and h.id==1 and absf(h.point.z+2.)<.001,[mode,dist,diff,h.id,h.point])
	var press=InputEventMouseButton.new()
	press.device=61
	press.button_index=MOUSE_BUTTON_LEFT
	press.position=g.camera.unproject_position(g.tank.position+Vector3.UP*2.19+Vector3.FORWARD)
	press.pressed=true
	root.push_input(press,true)
	check("viewport button",g.pending_fire)
	g.set_physics_process(true)
	await ticks(3)
	check("still in flight",g.detonations==0 and g.shots.size()==1)
	await ticks(12)
	check("distant collision",g.detonations==1 and not g.crowd.alive[1] and g.crowd.alive[0],g.last_impact)
	set_meta("breakthrough",true)
	change_scene_to_file("res://main.tscn")
	await scene_changed
	g=current_scene
	await ticks(4)
	for src in [g.crowd,g.wave]:
		for i in src.pos.size():
			src.pos[i]=Vector3((i%21-10)*.24,0,(int(i/21)-16)*.18)
	var count=g.flights.area(g,Vector3(0,2.19,0),Vector3.FORWARD)
	await ticks(1)
	check("full roster",count==775 and g.flights.pool.visible_instance_count==775 and g.wave.remaining==0 and g.crowd.alive.count(true)==0,count)
	await ticks(200)
	check("full release",g.flights.landed==775 and g.flights.flying.is_empty() and g.flights.pool.visible_instance_count==0,g.flights.landed)
	current_scene.queue_free()
	await process_frame
	OS.delay_msec(350)
	await process_frame
	print("DONE failures=",failures)
	quit(failures)