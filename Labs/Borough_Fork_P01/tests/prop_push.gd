extends "res://tests/long_road.gd"

func reset_group():
	g.crowd.alive.fill(false)
	g.crowd.harm.hp.fill(100.)
	g.flights.flying.clear()
	if g.wave==null:
		g.wave=preload("res://scripts/horde.gd").new()
		g.add_child(g.wave)
		g.wave.setup(g.crowd,g.tank.position)
	g.wave.down.fill(2.)
	g.wave.remaining=0
	for i in g.wave.capacity:g.wave.people.set_instance_transform(i,Transform3D(Basis.IDENTITY,Vector3.DOWN*30.))
	g.wave.harm.hp.fill(100.)
	g.supply.enabled=false

func pair(at:Vector3,spacing:float=.46):
	actor(0,at+Vector3.LEFT*spacing)
	g.wave.pos[0]=at+Vector3.RIGHT*spacing
	g.wave.down[0]=0.
	g.wave.remaining=1
	g.wave.speed[0]=Vector3.ZERO

func lane(n:int):
	set_meta("lab_course",n)
	await boot(false)
	reset_group()

func run():
	set_meta("recorded_keys",{})
	if not headless:RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(),true)
	for n in [40,41,42,43,44]:
		await lane(n)
		var c=g.coaches[0]
		var p=c.p
		var d=g.crowd.dividers
		var model=p.node.get_meta("crush_type")
		place(p.origin+Vector3.BACK*(p.width+3.53),0.,7.)
		pair(p.origin+Vector3.FORWARD*(p.width+.71))
		key(KEY_W)
		var gap=0.
		for tick in 38:
			await physics_frame
			if d.falls>=2:
				gap=g.tank.position.z-maxf(g.crowd.pos[0].z,g.wave.pos[0].z)
				break
		key(KEY_W,false)
		check("push "+str(model),gap>3.1 and not g.crowd.alive[0] and g.wave.remaining==0 and g.crowd.harm.hp[0]==0. and g.wave.harm.hp[0]==0. and d.falls==2 and g.flights.flying.size()==2,[p.mass_kg,c.slides,gap,d.by_kind])
	await lane(0)
	g.set_physics_process(false)
	var div=g.crowd.dividers
	var v=g.coaches[0].p
	v.origin=Vector3(0,0,52)
	v.yaw=0.
	v.node.position=v.origin
	v.node.rotation.y=0.
	div.prepare(g.concrete.blocks)
	var p=v.origin+Vector3.FORWARD*(v.length+.24)
	actor(0,p)
	p=div.resolve(p,g.crowd,0,g.flights)
	check("parked",g.crowd.alive[0] and div.falls==0,p)
	v.origin.z-=.016
	div.prepare(g.concrete.blocks)
	var p2=div.resolve(p,g.crowd,0,g.flights)
	check("slow",g.crowd.alive[0] and p2.z<p.z,[p,p2])
	g._hard(Vector3(p2.x,1.,p2.z-.373),Vector3(4,2,.2))
	for j in 4:
		v.origin.z-=.016
		div.prepare(g.concrete.blocks)
		p2=div.resolve(p2,g.crowd,0,g.flights)
		if not g.crowd.alive[0]:break
	check("pin",not g.crowd.alive[0] and div.pinned==1,[p2,div.pinned,div.by_kind])
	for id in ["Crowd_barrier","Lantern","London_plane","Signals","Refuse","Cone"]:
		var list=g.props.filter(func(a):return a.get("catalog")==id and not a.hit)
		check("find "+id,not list.is_empty())
		if list.is_empty():continue
		var prop=list.front()
		reset_group()
		var start=div.falls
		prop.origin=Vector3(-3.,0,72.)
		prop.node.position=prop.origin
		prop.node.rotation.y=0.
		prop.yaw=0.
		div.prepare(g.concrete.blocks)
		g.life.prop(g,prop,prop.max_hp,Vector3.FORWARD,9.)
		var long=id in ["Lantern","Signals","London_plane"]
		var pos=prop.origin+Vector3.FORWARD*(2.35 if long else prop.length+.28)
		actor(0,pos)
		for tick in 112:
			g._step_props(1./60.)
			div.prepare(g.concrete.blocks,g.active_props,g.falling_trees)
			pos=div.resolve(pos,g.crowd,0,g.flights)
			if not g.crowd.alive[0]:break
		print("PROP ",[id,prop.mass_kg,prop.push,div.falls-start,pos])
		if long or id=="Crowd_barrier":check("drop "+id,div.falls-start==1,div.by_kind)
		if id=="Cone":check("light litter",div.falls==start)
		prop.node.hide()
	g.set_physics_process(true)
	await course(KEY_J,true)
	g.diagnostic=false
	check("demo",g.vehicle_lane==4 and g.crowd.counts().x==24,g.crowd.counts())
	await snap("prop_bus_start")
	key(KEY_W)
	var hit=-1
	for tick in 315:
		await physics_frame
		if g.crowd.dividers.falls>0 and hit<0:
			hit=tick
			print("FIRST ",[tick,g.crowd.dividers.falls,g.flights.pressed,g.flights.tossed,g.tank.position])
		if hit>=0 and tick==hit+11:await snap("prop_bus_hit")
		if hit>=0 and tick==hit+32:break
	key(KEY_W,false)
	check("live demo",hit>=0 and g.crowd.dividers.falls>4,[hit,g.crowd.dividers.by_kind,g.crowd.counts()])
	await snap("prop_bus_after")
	current_scene.queue_free()
	await process_frame
	OS.delay_msec(260)
	await process_frame
	print("DONE failures=",failures)
	quit(failures)
