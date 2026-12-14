extends "res://tests/damage_check.gd"

func average(samples):
	return samples.reduce(func(s,x):return s+x,0.)/maxi(samples.size(),1)

func run():
	set_meta("recorded_keys",{})
	await boot(4)
	var b=g.concrete.blocks[0]
	var col=g.concrete.blocks[1]
	var base=b.node.position
	var goal=g._predict()
	check("low cover",goal.wall and goal.wall.collider==b.body,goal.point)
	g.pending_fire=true
	await ticks(6)
	var pool=g.concrete.pieces.pool
	var parts=pool.filter(func(q):return q.visible)
	print("Burst ",parts.size()," events ",g.detonations)
	check("burst",parts.size()==24 and g.detonations==1 and b.broken and b.body.collision_layer==0)
	var highest=0.
	var deepest=INF
	var worst_frame=0
	var dist=[]
	var mmin=INF
	var mmax=0.
	var light=[]
	var heavy=[]
	var early_l=[]
	var early_h=[]
	var dirs={}
	var active=0
	var floor_errors=0
	var stats=FileAccess.open(out+"concrete_trace.csv",FileAccess.WRITE)
	stats.store_line("frame,min_y,max_y,awake,mean_distance")
	if not headless:
		RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(),true)
		begin("concrete_stress")
	for i in 270:
		await ticks(1)
		var low=INF
		var high=0.
		var moving=0
		var rad=0.
		for p in parts:
			var y=p.bottom(p.transform)
			if y<deepest:
				deepest=y
				worst_frame=i
			if y<-.012: floor_errors+=1
			var delta=p.position-p.born
			delta.y=0.
			rad+=delta.length()
			low=minf(low,y)
			high=maxf(high,p.position.y)
			highest=maxf(highest,p.position.y)
			if not p.sleeping: moving+=1
			if i==2:
				mmin=minf(mmin,p.mass)
				mmax=maxf(mmax,p.mass)
				if p.mass<4.: early_l.append(p.linear_velocity.length())
				if p.mass>12.: early_h.append(p.linear_velocity.length())
			if i==269:
				dist.append(delta.length())
				if p.mass<4.: light.append(delta.length())
				if p.mass>12.: heavy.append(delta.length())
				dirs[Vector2i(signi(int(delta.x*100)),signi(int(delta.z*100)))]=true
		stats.store_line("%d,%f,%f,%d,%f"%[i,low,high,moving,rad/24.])
		active=moving
		if i==10 or i==47 or i==248:
			if not headless: recording=false
			await snap("burst_"+str(i))
			if not headless:
				last=Time.get_ticks_usec()
				recording=true
	finish()
	stats.close()
	print("Min y ",deepest," frame ",worst_frame," peak ",highest," awake ",active," clips ",floor_errors)
	print("Mass range ",mmin," ",mmax," samples ",light.size()," ",heavy.size())
	print("Means speed ",average(early_l)," ",average(early_h)," distance ",average(light)," ",average(heavy))
	check("mass",light.size()>=4 and heavy.size()>=4 and average(early_l)>average(early_h) and average(light)>average(heavy))
	check("spread",dirs.size()>=4 and highest>1.25,[dirs.size(),highest])
	check("surface",deepest>=-.012,deepest)
	check("settle",active<=2,active)
	check("nonblocking",parts.all(func(q):return (q.collision_layer & g.tank.collision_mask)==0 and q.continuous_cd))
	check("intact fixed",col.hp==3 and not col.broken)
	await boot(4)
	b=g.concrete.blocks[0]
	var start=b.node.position
	place(Vector3(2.48,0,30),0.,4.)
	key(KEY_W)
	var floor_min=10.
	var yaw_peak=0.
	var peak=0.
	for i in 180:
		if i==56:
			key(KEY_W,false)
			key(KEY_SPACE)
		await ticks(1)
		for q in b.body.feet: floor_min=minf(floor_min,(b.body.transform*q).y)
		yaw_peak=maxf(yaw_peak,absf(b.node.rotation.y))
		peak=maxf(peak,b.vel.length())
	key(KEY_W,false)
	key(KEY_SPACE,false)
	print("Slide ",b.node.position," yaw ",yaw_peak," peak ",peak," floor ",floor_min)
	check("slide",not b.broken and b.node.position.distance_to(start)>.1 and yaw_peak>.02 and b.vel.length()<.01 and floor_min>-.001)
	await snap("slide")
	await boot(4)
	b=g.concrete.blocks[0]
	place(Vector3(0,0,30),0.,10.)
	key(KEY_W)
	await ticks(41)
	key(KEY_W,false)
	check("heavy crush",b.broken and g.tank.position.z<25.,g.tank.position)
	await snap("ram")
	await boot(0)
	var div=g.life.street_items.filter(func(p):return p.catalog=="Temporary_barrier")[0]
	g.life.area(g,{"point":div.origin+Vector3.UP*.72,"dir":Vector3.FORWARD})
	await ticks(6)
	check("road divider fragments",div.hit and not div.node.visible and g.concrete.pieces.generation>0,g.concrete.pieces.generation)
	current_scene.queue_free()
	await process_frame
	OS.delay_msec(350)
	await process_frame
	print("DONE failures=",failures)
	quit(failures)
