extends "res://tests/run.gd"

func load_lane(code):
	set_meta("lab_course",code)
	change_scene_to_file("res://main.tscn")
	await scene_changed
	g=current_scene
	g.mouse_active=false
	g.crowd.toggle()
	await ticks(6)

func run():
	set_meta("recorded_keys",{})
	set_meta("breakthrough",false)
	var distances=[]
	for k in ["front","side","reverse","edge","slow","wall","offcentre"]:
		await load_lane(18)
		var c=g.coaches[0]
		var start=c.p.origin
		var at=Vector3(0,0,29)
		var yaw=0.
		var v=10.
		if k=="side":
			at=Vector3(8,0,15)
			yaw=PI/2
		if k=="reverse":
			at=Vector3(0,0,1)
			v=-4.
		if k=="edge": at.x=2.85
		if k=="offcentre": at.x=1.45
		if k=="slow": v=2.
		if k=="wall": g._hard(Vector3(0,1.5,8.5),Vector3(8,3,.5))
		place(at,yaw,v)
		check(k+" initial",g._clear(g.tank,g.hull_col,g.tank.transform))
		var dir=KEY_S if v<0 else KEY_W
		var overlap=0
		var mismatch=0.
		var max_y=0.
		var peak=0.
		var tail=0.
		var impact_tick=0
		var stable=0
		key(dir)
		for i in 520:
			await physics_frame
			if c.events==0: continue
			if impact_tick==0: impact_tick=i
			peak=maxf(peak,c.velocity)
			if not g._clear(g.tank,g.hull_col,g.tank.transform):
				overlap+=1
				if overlap<=3:
					var gap=-INF
					for axis in [g.tank.basis.x,g.tank.basis.z,c.p.solid.basis.x,c.p.solid.basis.z]:
						var span=c.p.width*absf(axis.dot(c.p.solid.basis.x))+c.p.length*absf(axis.dot(c.p.solid.basis.z))+1.825*absf(axis.dot(g.tank.basis.x))+2.975*absf(axis.dot(g.tank.basis.z))
						gap=maxf(gap,absf((g.tank.position-c.p.origin).dot(axis))-span)
					print("CONTACT ",k," ",i," gap ",gap," speed ",g.measured," v ",c.velocity)
			mismatch=maxf(mismatch,Vector2(c.p.origin.x-c.p.solid.position.x,c.p.origin.z-c.p.solid.position.z).length())
			max_y=maxf(max_y,absf(g.tank.position.y))
			if c.velocity==0. and g.measured<.001: stable+=1
			else: stable=0
			if stable>=60: break
		var pos=g.tank.position
		key(dir,false)
		print("STOP ",k," ",pos," bus ",c.p.origin," shift ",c.slides," turn ",rad_to_deg(c.p.yaw)," peak ",peak," face ",g.stop_normal," kicks ",g.inertia.impact_count," event ",c.events)
		check(k+" remains solid",g.crush_count==0 and g.wrecks.is_empty() and c.events==1 and stable>=60 and max_y<.001 and mismatch<.001 and overlap==0,[stable,max_y,mismatch,overlap])
		check(k+" damage",c.p.profile.peak>.01 and not c.p.profile.all_flat and c.slides>.01,[c.p.profile.peak,c.slides])
		distances.append(c.slides)
		if k=="wall": check("pinned",c.blocked and c.slides<=.951,[c.blocked,c.slides])
		if k=="offcentre": check("yaw response",absf(c.p.yaw)>.003,c.p.yaw)
		if k=="front":
			key(KEY_A)
			await ticks(50)
			key(KEY_A,false)
			check("pivot",absf(g.tank.rotation.y)<.01,g.tank.rotation.y)
		var away=KEY_W if dir==KEY_S else KEY_S
		key(away)
		await ticks(100)
		key(away,false)
		check(k+" disengage",g.tank.position.distance_to(pos)>.56,[pos,g.tank.position,g.stop_normal])
	check("slower travels less",distances[4]<distances[0] and distances[5]<distances[0],distances)
	await load_lane(0)
	for item in g.props:
		if item.node.get_meta("crush_type","")=="van":
			place(item.origin+item.node.basis.z*(item.length+5.5),item.yaw,8.)
			key(KEY_W)
			await ticks(65)
			key(KEY_W,false)
			check("van rear pushes",item.solid.has_meta("dented") and g.coaches[item.actor_id].slides>.5 and g.wrecks.is_empty() and g._clear(g.tank,g.hull_col,g.tank.transform),[g.tank.position,item.origin])
	await load_lane(18)
	await tap(KEY_F6)
	await ticks(375)
	g=current_scene
	check("F6 after bus",g.bench_hit==30 and g.bench_min>.99 and not g.bench,[g.bench_hit,g.bench_min])
	current_scene.queue_free()
	await process_frame
	OS.delay_msec(350)
	await process_frame
	print("DONE failures=",failures)
	quit(failures)
