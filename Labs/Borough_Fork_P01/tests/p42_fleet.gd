extends "res://tests/p14_clock.gd"

func place_car(c,x,z,deg):
	var p=c.p
	p.origin=g.point(x,z)
	p.yaw=deg_to_rad(g.APPROACH+deg)
	p.node.transform=Transform3D(Basis(Vector3.UP,p.yaw),p.origin)
	c.body.transform=Transform3D(p.node.basis,p.origin+Vector3.UP*p.profile.form.dy)
	c.body.force_update_transform()
	p.node.reset_physics_interpolation()

func run():
	var args=OS.get_cmdline_user_args()
	var kind=args[0]
	var mode=args[1]
	var tag="p42_"+kind+"_"+mode
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(),true)
	set_meta("recorded_keys",{})
	change_scene_to_file("res://fork.tscn")
	await scene_changed
	g=current_scene
	g.mouse_active=false
	await ticks(45)
	print("RUN ",RenderingServer.get_video_adapter_name()," ",OS.get_processor_name()," ",root.size," camera ",g.view_panel.values," scale ",root.scaling_3d_scale)
	var actors=g.coaches
	var car
	var target
	var count={}
	var overlaps=0
	for c in actors:
		var name=c.p.node.get_meta("crush_type")
		count[name]=count.get(name,0)+1
		if name in ["suv","van","truck","bus"]:check("RT41 "+name,c.p.profile.fleet and c.p.profile.parts.size()>=4)
		if name==kind and not car:car=c
		elif c.p.profile.wren:target=c
		for j in c.p.actor_id:
			var p=c.p
			var q=actors[j].p
			var separate=false
			for axis in [p.node.basis.x,p.node.basis.z,q.node.basis.x,q.node.basis.z]:
				var gap=absf((q.origin-p.origin).dot(axis))
				for obj in [p,q]:
					gap-=obj.width*absf(axis.dot(obj.node.basis.x))+obj.length*absf(axis.dot(obj.node.basis.z))
				if gap>.02:separate=true
			if not separate:
				print("PAIR ",c.p.actor_id," ",j," ",p.origin,q.origin)
				overlaps+=1
	check("spacing",overlaps==0 and actors.size()==18 and not count.has("cab"),count)
	check("idle",g.tyre_scrub.written==0)
	var front=mode in ["front","folded","rear"]
	var duo=mode in ["pin","chain"]
	if mode!="street":
		for c in actors:
			if c!=car and (not duo or c!=target) and c.p.origin.distance_to(g.point(0.,7.))<15.:
				place_car(c,84.+c.p.actor_id*12.,55.,0.)
		place_car(car,0.,7.,(0. if mode=="rear" else 180.) if front else 90.)
		if mode=="folded":car.p.profile.scar(Vector3(0.,0.,-car.p.length),.69,false)
		if duo:place_car(target,0.,3.9,90.)
		if mode=="pin":
			var wall=g._static(g.point(0.,3.9-target.p.width-.52)+Vector3.UP*1.5,Vector3(10.,3.,1.),g.HARD)
			wall.rotation.y=deg_to_rad(g.APPROACH)
			wall.set_meta("blockout",true)
			wall.force_update_transform()
		if mode=="gentle":
			g.tank.position=g.point(0.,7.+g.hull_col.shape.size.z*.5+car.p.width+.043)
			g.tank.reset_physics_interpolation()
	await ticks(48)
	if not headless:await snap(tag+"_start")
	var first=-1
	var start=g.tank.position
	var penetration=0
	var frozen=-1
	var onset=-1.
	var pre=0.
	begin(tag)
	key(KEY_W)
	for i in 510:
		await ticks(1)
		if car.events>0 or car.p.hit:
			if first<0:
				first=i
				onset=car.impact_speed
				print("FIRST ",i," v ",onset," angle ",car.p.profile.approach," ride ",car.p.rule.climb)
				if mode=="gentle":
					key(KEY_W,false)
					key(KEY_SPACE)
			var t=i-first
			if t==25:pre=car.pinned_depth
			if t==99:
				if not headless:await snap(tag+"_push")
				if mode in ["side","chain"]:key(KEY_W,false)
			if t==146 and mode in ["side","pin","chain"]:
				key(KEY_W,false)
				key(KEY_SPACE)
			if t>=235:break
		if not g._clear(g.tank,g.hull_col,g.tank.transform):penetration+=1
		if mode=="street" and i==320:break
	finish()
	key(KEY_W,false)
	key(KEY_SPACE)
	await ticks(65)
	frozen=g.tyre_scrub.written
	await ticks(36)
	var m=car.p.profile.panel_motion
	print("RESULT ",kind," ",mode," move ",start.distance_to(g.tank.position)," slide ",car.slides," flank ",m.flank," peak ",car.p.profile.peak," pin ",car.pinned_depth," marks ",frozen," by wheel ",g.tyre_scrub.wheels," overlap ",penetration," secondary ",target.slides," secondary peak ",target.p.profile.peak)
	check("stationary",frozen==g.tyre_scrub.written)
	check("hull clear",penetration==0)
	if mode!="street":check("contact",first>=0)
	if mode=="side":check("push + dent + rubber",car.slides>.15 and m.flank.length()>.02 and g.tyre_scrub.wheels[0]>0 and g.tyre_scrub.wheels[3]>0)
	if mode=="gentle":check("light touch",m.flank.length()<.01 and car.p.profile.peak<.001 and car.slides>0.)
	if mode=="pin":check("pinned",car.pinned_depth>pre+.2 and target.p.profile.peak>.04)
	if mode=="chain":check("chain",target.slides>.3 and car.pinned_depth<.1)
	if front:
		if kind=="saloon" or mode=="folded" or (kind in ["suv","van"] and mode=="front"):check("roll",car.p.profile.peak>.4 and car.p.hit)
		else:check("no climb",not car.p.hit and car.events>0)
	if not headless:await snap(tag+"_end")
	if mode=="side" and frozen>0:
		var site=g.tyre_scrub.centers[0]
		if g.roadbed.dent(site):
			check("remove floating rubber",g.tyre_scrub.centers[0].y< -90.)
	if headless:await ticks(90)
	current_scene.queue_free()
	await process_frame
	await process_frame
	print("DONE failures=",failures)
	quit(failures)
