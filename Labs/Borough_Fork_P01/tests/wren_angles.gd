extends "res://tests/damage_check.gd"
func run():
	set_meta("recorded_keys",{})
	for n in [31,36,41]:
		await boot(n)
		var c=g.coaches[0]
		var p=c.p
		check("Wren "+str(n),p.node.has_meta("wren") and p.node.has_node("Wren_Glass"))
		var init=p.origin
		var glass=-1
		var deck=-1
		var facing=""
		var overlap=0
		var top=0.
		var speed_min=10.
		var first=-1
		var travelled=0.
		var slowest=100.
		var prev=Vector3(0.,0.,28.)
		place(Vector3(0,0,28),0.,8.)
		key(KEY_W)
		for i in 270:
			await ticks(1)
			var dist=g.tank.position.distance_to(prev)
			prev=g.tank.position
			travelled+=dist
			if p.hit or c.events:
				slowest=minf(slowest,dist*216.)
				if first<0:
					first=i
					facing=p.profile.approach
				if p.profile.windscreen_broken and glass<0: glass=i
				if p.profile.depth[-1]>.2 and deck<0: deck=i
				speed_min=minf(speed_min,g.speed)
				if c.events and not g._clear(g.tank,g.hull_col,g.tank.transform): overlap+=1
			top=maxf(top,g.tank_mesh.position.y)
			if g.tank.position.z<3: break
		key(KEY_W,false)
		var ride=n in [30,31,32,33,36]
		check("profile "+str(n),first>0 and overlap==0 and (g.crush_count==1 and c.events==0 and top>.45 and p.profile.peak>.9 and g.tank.position.z<5. if ride else g.crush_count==0 and c.events==1 and c.slides>.5 and top<.1))
		if n==31: check("bonnet glass rear",first<glass and glass<deck,[first,glass,deck])
		print("MOVE ",n," ",travelled," ",slowest)
		print("VEH ",n," ",[p.mass_kg,facing,glass,deck,c.events,first,top,p.profile.peak,p.profile.windscreen_broken,c.slides,p.profile.pushed,g.tank.position.z,overlap,speed_min,c.launch_speed])
	current_scene.queue_free()
	await process_frame
	OS.delay_msec(370)
	await process_frame
	print("DONE failures=",failures)
	quit(failures)