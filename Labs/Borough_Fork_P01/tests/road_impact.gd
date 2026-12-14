extends "res://tests/flight_check.gd"

func road_y(p:Vector3)->float:
	var at:=Vector3(p.x,0.,p.z)
	var result=g.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(at+Vector3.UP*2.,at-Vector3.UP*2.,4096))
	return result.position.y if result else INF

func run():
	set_meta("recorded_keys",{})
	set_meta("road600",false)
	await boot(false)
	g.crowd.alive.fill(false)
	place(Vector3(0,0,77.))
	actor(0,Vector3(0,0,64.))
	g.view_panel.apply([13.,40.,52.,16.,0.,7.])
	await ticks(5)
	await snap("impact_before")
	fire_click()
	await ticks(16)
	check("one live event",g.detonations==1 and g.last_impact.get("direct",-1)==0,g.last_impact.get("point"))
	if g.detonations==1:
		var p:Vector3=g.last_impact.point
		var y=road_y(p)
		check("street below actor",g.roadbed.events==1 and y<-.22 and absf(y-g.roadbed.height_at(p))<.002,[p,y])
		check("no offset",absf(road_y(p+Vector3.RIGHT*3.5))<.002)
		await snap("impact_cloud")
		await ticks(260)
		await snap("impact_after")
		var same={"point":p,"id":-1,"dir":Vector3.FORWARD,"wall":{}}
		g._detonate(same)
		await ticks(4)
		check("repeat below same event",road_y(p)<-.47 and g.roadbed.events==2,road_y(p))
	if "before" not in OS.get_cmdline_user_args():
		var tested=false
		for c in g.coaches:
			if c.heavy or absf(c.p.origin.x)>8. or absf(c.p.origin.z)>40.:continue
			var point:Vector3=c.p.origin+Vector3.UP*1.18
			g._detonate({"point":point,"id":-1,"dir":Vector3.FORWARD,"wall":{},"vehicle":c.p})
			await ticks(4)
			tested=road_y(point)<-.22
			break
		check("vehicle event",tested)
		var n=g.roadbed.events
		for pos in [Vector3(20,1.,20),Vector3(3,12.,61.)]:
			g._detonate({"point":pos,"id":-1,"dir":Vector3.FORWARD,"wall":{}})
		await ticks(4)
		check("interior and high events skipped",n==g.roadbed.events)
	current_scene.queue_free()
	await process_frame
	OS.delay_msec(270)
	await process_frame
	print("DONE failures=",failures)
	quit(failures)
