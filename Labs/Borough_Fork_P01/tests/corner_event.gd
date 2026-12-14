extends "res://tests/run.gd"
func run():
	change_scene_to_file("res://fork.tscn")
	await scene_changed
	g=current_scene
	set_meta("recorded_keys",{})
	g.mouse_active=false
	var a=g.get_node("Apex")
	var id=a.facade_ids[0]
	var f=g.facades.faces[id]
	var b=f.bays[0]
	var space=g.get_world_3d().direct_space_state
	await ticks(6)
	g.facades.open(a.facade_ids[1],7,1.95)
	await ticks(4)
	var probe=a.to_global(Vector3(-1.02,1.88,3.84))
	var hit=space.intersect_ray(PhysicsRayQueryParameters3D.create(probe,probe+f.n*4.,g.WALL))
	check("arc_collision",hit and hit.collider==b.body)
	if hit:
		var gap=b.depth-(hit.position-f.n*.12-f.at).dot(f.n)
		var edited=g.facades.burst({"point":hit.position,"dir":f.n,"wall":hit})
		check("left_return",b.depth>0. and a.mask&1 and a.upper_broken&1,[gap,b.depth,edited,a.mask])
		await ticks(5)
		var next=space.intersect_ray(PhysicsRayQueryParameters3D.create(probe,probe+f.n*5.,g.WALL))
		if next and next.collider==b.body:g.facades.burst({"point":next.position,"dir":f.n,"wall":next})
		check("limit",b.depth<=3. and b.depth>1.92,b.depth)
	await ticks(110)
	current_scene.queue_free()
	await process_frame
	await process_frame
	OS.delay_msec(300)
	print("DONE failures=",failures)
	quit(failures)