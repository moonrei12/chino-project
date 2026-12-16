extends "res://tests/run.gd"
func run():
	set_meta("recorded_keys",{})
	change_scene_to_file("res://fork.tscn")
	await scene_changed
	g=current_scene
	await ticks(30)
	var s=g.surface_hits
	for c in g.crowd.parked:
		var n=c.node
		var glass=[]
		for z in [.5,-.5,-1.,-1.5,-2.,-2.5,-3.,-3.5,-4.,-4.5,1.,1.5,2.,3.,4.]:
			for y in [1.25,1.55,1.8,2.,2.2,2.8,3.2]:
				var test=s.pick(n.to_global(Vector3(2.,y,z)),-n.global_basis.x,1.8,false)
				if test.get("type")=="car_glass":
					glass.append(Vector2(y,z))
					break
		print("WINDOW ",n.name," ",c.get("vehicle","")," ",c.get("kind","")," ",glass.slice(0,3))
	await tap(KEY_F)
	await ticks(20)
	var crowd=g.crowd
	crowd.alive.fill(false)
	crowd.enabled=true
	var p=g.foot.position+Vector3.FORWARD*3.
	crowd.pos[0]=p
	crowd.alive[0]=true
	crowd._draw()
	g.pointer_uv=g.camera.unproject_position(p+Vector3.UP)/root.get_visible_rect().size
	s.press()
	s.step(.4)
	check("single_actor",crowd.harm.hp[0]==66.,[s.last,crowd.harm.hp[0]])
	s.select_mode(1)
	g.officer.equip(1)
	s.press()
	s.step(.4)
	check("mixed",crowd.alive[0] and crowd.harm.hp[0]==16.,crowd.harm.hp[0])
	s.step(.4)
	check("fall",not crowd.alive[0],[s.last,crowd.harm.hp[0]])
	crowd.enabled=false
	s.cancel()
	var back=g.tank.position
	g.foot.position=back+Vector3(8.,0.,2.)
	await tap(KEY_F)
	check("distance",g.on_foot)
	g.foot.position=back+g.tank.basis.x*2.6
	await tap(KEY_F)
	check("return",not g.on_foot)
	current_scene.queue_free()
	await process_frame
	await process_frame
	print("DONE failures=",failures)
	quit(failures)
