extends "res://tests/flight_check.gd"

func probe(p):
	var result=g.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(p+Vector3.UP*2.,p-Vector3.UP*2.,32))
	return result.position.y if result else 10.

func run():
	set_meta("recorded_keys",{})
	var stress="load" in OS.get_cmdline_user_args()
	set_meta("packed_trial",stress)
	set_meta("road600",stress)
	if not headless:RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(),true)
	await boot(stress)
	var road=g.roadbed
	if stress:
		await ticks(45)
		begin("damage1200_rush")
		key(KEY_W)
		var times=[]
		for i in 300:
			if i%40==5:
				road.dent(g.tank.to_global(Vector3(1.18 if i%80==5 else -1.18,0,-6.7)))
				times.append(road.last_ms)
			await physics_frame
		key(KEY_W,false)
		finish()
		print("BUILD ",times," tiles ",road.cells.size())
		check("stress",g.wave.capacity==1200 and road.events==8 and g.tank.position.z<72.,[g.tank.position,g.wave.remaining])
		await snap("road_swarm")
	else:
		g.crowd.toggle()
		place(Vector3(-.85,0,72.))
		g.view_panel.apply([10.,40.,45.,21.,0.,4.])
		await ticks(24)
		var center=Vector3(0,0,64.)
		check("intact",absf(probe(center))<.002,probe(center))
		await snap("road_before")
		await tap(KEY_U)
		await ticks(89)
		check("corner",road.events==1 and road.last_blocks==4,[road.events,road.last_blocks,road.last_ms])
		var first=road.height_at(center)
		check("depth",first<-.24 and first>-.36,[first,probe(center)])
		var err=0.
		var node_err=0.
		var edge_err=0.
		for j in range(-17,18):
			for i in range(-17,18):
				var p=center+Vector3(i*.125,0,j*.125)
				var e=absf(probe(p)-road.height_at(p))
				node_err=maxf(node_err,e)
				if i==0 or j==0:edge_err=maxf(edge_err,e)
				p+=Vector3(.046,0,.067)
				err=maxf(err,absf(probe(p)-road.height_at(p)))
		check("node and seam",node_err<.002,[node_err,edge_err])
		check("triangles",err<.003,err)
		await snap("road_single")
		await tap(KEY_U)
		await ticks(90)
		check("cumulative",road.height_at(center)<first-.1 and absf(probe(center)+.54)<.003,[probe(center),road.last_ms])
		await snap("road_double")
		var peak=0.
		var low=0.
		var min_speed=100.
		var roll=0.
		var diff=0.
		key(KEY_W)
		for i in 285:
			await physics_frame
			if absf(g.tank.position.z-64.)<3.:
				peak=maxf(peak,g.inertia.spring.y)
				low=minf(low,g.inertia.spring.y)
				min_speed=minf(min_speed,g.measured)
				roll=maxf(roll,absf(g.inertia.spring.z))
				diff=maxf(diff,absf(g.stance.left[5]-g.stance.right[5]))
		key(KEY_W,false)
		check("cross",g.tank.position.z<60. and min_speed>.3 and roll>.002 and diff>.25,[g.tank.position,peak,low,min_speed,roll,diff])
		# Broad depression exercises negative suspension travel and return to level.
		for x in [-1.38,1.38]:
			for z in [45.,47.,49.]:road.dent(Vector3(x,0,z))
		place(Vector3(0,0,47.))
		await ticks(72)
		check("negative",g.inertia.spring.y<-.04,[g.inertia.spring,g.stance.attitude])
		place(Vector3(0,0,72.))
		await ticks(60)
		check("recovered",absf(g.inertia.spring.y)<.005,g.inertia.spring)
		check("edge protected",not road.dent(Vector3(19,0,19)))
		var patch=Vector3(-3.,0,68.)
		var h=g.flights.trace(g,patch+Vector3.UP,Vector3.DOWN,2.)
		check("ground event",not h.wall.is_empty() and absf(h.point.y)<.01,h.point)
		var previous=road.events
		g._detonate(h)
		await ticks(5)
		check("live impact",road.events==previous+1 and probe(patch)<-.24,probe(patch))
		var tilted=false
		for coach in g.coaches:
			if coach.heavy:continue
			var q=coach.p
			var tyre=q.origin+Basis(Vector3.UP,q.yaw)*Vector3(q.width*.78,0.,q.length*.65)
			if absf(tyre.x)>8. or absf(tyre.z)<10. or not road.dent(tyre):continue
			await ticks(30)
			tilted=coach.road_pose.y<-.01 and absf(coach.road_pose.z)>.01
			print("CAR ",coach.road_pose)
			break
		check("tyre response",tilted)
		await tap(KEY_R)
		await ticks(10)
		g=current_scene
		check("reset",not g.roadbed.active and absf(probe(center))<.002)
	current_scene.queue_free()
	await process_frame
	OS.delay_msec(280)
	await process_frame
	print("DONE failures=",failures)
	quit(failures)
