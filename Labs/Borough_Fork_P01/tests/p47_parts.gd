extends "res://tests/p42_fleet.gd"
func run():
	set_meta("recorded_keys",{})
	change_scene_to_file("res://fork.tscn")
	await scene_changed
	g=current_scene
	g.mouse_active=false
	await ticks(35)
	var types={}
	for c in g.coaches:
		var kind=c.p.node.get_meta("crush_type")
		if c.p.profile.fleet and not types.has(kind):types[kind]=c
		if c.p.origin.distance_to(g.point(0.,7.))<15.:place_car(c,84.+c.p.actor_id*12.,55.,0.)
	var cam=Camera3D.new()
	g.add_child(cam)
	cam.fov=33.
	cam.current=true
	for name in ["suv","van","truck","bus"]:
		var c=types[name]
		var p=c.p
		var f=p.profile
		var m=f.panel_motion
		var d=c.detail
		place_car(c,0.,7.,90.)
		m.rolls=Vector2(.04,.05)
		m.seed_value=.12
		var center=p.origin+Vector3.UP*f.half.y
		var view=Vector3(-1.64,.68,1.64)
		if name=="truck":view=Vector3(-1.13,.71,2.24)
		if name=="bus":view=Vector3(1.93,.46,.73)
		cam.global_position=center+p.node.basis*view*p.length*1.27
		cam.look_at(center)
		cam.reset_physics_interpolation()
		await ticks(16)
		var body=p.node.get_node("Shell")
		check(name+" parked",body.has_meta("fleet_damage_finish"))
		if not headless:
			await snap("p47_"+name+"_whole")
			var parked={}
			for piece in f.parts:
				if piece.has_meta("fleet_damage_finish"):
					parked[piece]=piece.material_override
					piece.material_override=piece.get_meta("fleet_damage_finish")
			await ticks(6)
			await snap("p47_"+name+"_full")
			for piece in parked:piece.material_override=parked[piece]
		if name=="bus":
			var site=Vector3(1.235,1.63,2.435)
			d.glass_events.append(site)
			await ticks(4)
			check("single window",d.broken(site) and not d.broken(Vector3(-1.235,1.63,2.435)) and not d.broken(Vector3(1.235,3.5,2.435)),d.windows)
			check("a seat",d.seats.y!=0 and d.seats.x==0 and d.seats.w==0,d.seats)
			var neighbor=Vector3(1.235,3.5,1.026)
			d.glass_events.append(neighbor)
			await ticks(12)
			check("upper separate",d.broken(neighbor) and d.seats.w!=0,d.seats)
			if not headless:await snap("p47_bus_panes")
			f.dent(Vector3(1.2,1.4,-2.4),Vector3.LEFT,.77)
			await ticks(45)
			check("bus impact",d.windows.x>0 and d.windows.y>0,d.windows)
		elif name=="truck":
			m.tail=true
			m.active=true
			await ticks(42)
			check("load",d.cargo.size()==9 and d.emitted==0)
			if not headless:await snap("p47_loaded")
			c.events+=1
			c.impact_speed=5.
			await ticks(32)
			check("spill",d.emitted>1 and d.emitted<=9,d.emitted)
			if not headless:await snap("p47_spill")
			await ticks(140)
			var pool=g.get_node("FleetDebris")
			check("bounded",pool.live.size()<=20,pool.live.size())
			var landed=0
			for b in pool.get_children():
				if b is RigidBody3D and b.mass<10. and b.position.y>.08 and b.position.y<.65:landed+=1
			check("settle",landed>=3,landed)
		else:
			m.impact(1.,0.,6.6)
			await ticks(60)
			check(name+" open",d.prev[0]>.5,d.prev)
			var frame=p.node.global_transform*d.pose(d.door_parts[0],d.prev[0])
			var wall=g._static(frame.origin,Vector3(.29,1.4,.32),g.HARD)
			wall.force_update_transform()
			await ticks(4)
			check(name+" hinge hit",d.contacts>0 and d.shed==0,d.contacts)
			wall.queue_free()
			await ticks(55)
			c.events+=1
			c.impact_speed=6.2
			await ticks(7)
			check(name+" detached",(d.shed&1)!=0,d.shed)
			if not headless:await snap("p47_"+name+"_door")
			# One deeply loaded corner with an intact opposite axle.
			for i in [0,2,4]:f.depth[i]=.90
			f.peak=.90
			f._refresh()
			await ticks(54)
		check(name+" damage",not body.has_meta("fleet_damage_finish"))
		if not headless:await snap("p47_"+name+"_detail")
		place_car(c,84.+c.p.actor_id*12.,55.,0.)
	current_scene.queue_free()
	for j in 7:
		if headless:OS.delay_msec(32)
		await process_frame
	print("DONE failures=",failures)
	quit(failures)
